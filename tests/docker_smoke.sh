#!/usr/bin/env bash
set -euo pipefail

image="${1:?image required}"
docker run --rm --network none --entrypoint sh -- "$image" -eu -c '
  docker --version
  ffmpeg -version
  n8n --version
'
