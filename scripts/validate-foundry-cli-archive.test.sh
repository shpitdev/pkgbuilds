#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
validator="${repo_root}/scripts/validate-foundry-cli-archive.sh"
mkdir -p "${repo_root}/.memory"
test_root="$(mktemp -d "${repo_root}/.memory/validate-foundry-cli-archive.XXXXXX")"
trap 'rm -rf "${test_root}"' EXIT

make_fixture() {
  local root="$1" layout="$2"
  mkdir -p "${root}/bin" "${root}/libexec/cli-ts/1.0.0"
  printf '#!/bin/sh\necho fixture-ts\n' > "${root}/bin/foundry-cli-ts"
  chmod +x "${root}/bin/foundry-cli-ts"
  printf 'TS launcher\n' > "${root}/libexec/cli-ts/1.0.0/launch.cjs"
  printf 'TS payload\n' > "${root}/libexec/cli-ts/1.0.0/main.mjs"
  printf 'Fixture license\n' > "${root}/LICENSE"
  printf '# Foundry CLI fixture\n' > "${root}/README.md"
  members=(LICENSE README.md bin libexec)
  if [[ "${layout}" == with-go-extras ]]; then
    mkdir -p "${root}/libexec/superrepo/1.0.0" "${root}/templates/compute-module-ts"
    printf '#!/bin/sh\necho fixture-go\n' > "${root}/foundry-cli"
    chmod +x "${root}/foundry-cli"
    printf 'SuperRepo payload\n' > "${root}/libexec/superrepo/1.0.0/main.mjs"
    printf '# Templates\n' > "${root}/templates/README.md"
    printf 'Fixture notice\n' > "${root}/NOTICE"
    members+=(foundry-cli templates NOTICE)
  fi
}

expect_rejected() {
  local archive="$1"
  if "${validator}" "${archive}" >/dev/null 2>&1; then
    echo "Expected archive to be rejected: ${archive}" >&2
    exit 1
  fi
}

for layout in ts-only with-go-extras; do
  fixture="${test_root}/${layout}"
  make_fixture "${fixture}" "${layout}"
  tar -C "${fixture}" -czf "${test_root}/good.tar.gz" "${members[@]}"
  "${validator}" "${test_root}/good.tar.gz"

  for required in LICENSE README.md bin/foundry-cli-ts libexec/cli-ts/1.0.0/launch.cjs; do
    tar -C "${fixture}" -czf "${test_root}/missing.tar.gz" \
      --exclude="${required}" "${members[@]}"
    expect_rejected "${test_root}/missing.tar.gz"
  done

  mkdir -p "${fixture}/libexec/cli-ts/2.0.0"
  printf 'Second launcher\n' > "${fixture}/libexec/cli-ts/2.0.0/launch.cjs"
  tar -C "${fixture}" -czf "${test_root}/two-launchers.tar.gz" "${members[@]}"
  expect_rejected "${test_root}/two-launchers.tar.gz"
  rm -r "${fixture}/libexec/cli-ts/2.0.0"

  tar -C "${fixture}" -czf "${test_root}/absolute.tar.gz" \
    --transform='s#^#/absolute/#' "${members[@]}"
  expect_rejected "${test_root}/absolute.tar.gz"

  tar -C "${fixture}" -czf "${test_root}/traversal.tar.gz" \
    --transform='s#^#../#' "${members[@]}"
  expect_rejected "${test_root}/traversal.tar.gz"

  ln -s ../../outside "${fixture}/symlink"
  tar -C "${fixture}" -czf "${test_root}/symlink.tar.gz" "${members[@]}" symlink
  expect_rejected "${test_root}/symlink.tar.gz"

  ln "${fixture}/LICENSE" "${fixture}/hardlink"
  tar -C "${fixture}" -czf "${test_root}/hardlink.tar.gz" "${members[@]}" hardlink
  expect_rejected "${test_root}/hardlink.tar.gz"

  mkfifo "${fixture}/unsafe"
  tar -C "${fixture}" -czf "${test_root}/fifo.tar.gz" "${members[@]}" unsafe
  expect_rejected "${test_root}/fifo.tar.gz"
  echo "Validated archive layout and safety guards: ${layout}"
done
