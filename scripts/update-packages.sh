#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if (($# == 0)); then
  set -- auto
fi

if [[ "$1" == "auto" ]]; then
  packages=(tabex-bin)
elif [[ "$1" == "all" ]]; then
  packages=(
    foundry-cli-bin
    tabex-bin
  )
else
  packages=("$@")
fi

for package in "${packages[@]}"; do
  case "${package}" in
    foundry-cli-bin)
      if [[ "$1" == "auto" ]]; then
        "${repo_root}/scripts/update-foundry-cli-bin.sh" --optional
      else
        "${repo_root}/scripts/update-foundry-cli-bin.sh"
      fi
      ;;
    tabex-bin)
      if [[ "$1" == "auto" ]]; then
        "${repo_root}/scripts/update-tabex-bin.sh" --optional
      else
        "${repo_root}/scripts/update-tabex-bin.sh"
      fi
      ;;
    *)
      echo "unknown package: ${package}" >&2
      exit 1
      ;;
  esac
done
