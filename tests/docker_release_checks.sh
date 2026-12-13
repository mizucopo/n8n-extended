#!/usr/bin/env bash
set -euo pipefail

bash -- scripts/verify-image-inputs.sh "$(cat version)"
shopt -s nullglob
shellcheck -- .github/scripts/*.sh scripts/*.sh tests/*.sh
