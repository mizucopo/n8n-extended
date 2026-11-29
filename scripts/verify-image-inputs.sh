#!/usr/bin/env bash
set -euo pipefail

version="${1:?upstream version required}"
grep -Fxq "ARG N8N_VERSION=$version" Dockerfile
alpine_image="$(sed -n 's/^ARG ALPINE_IMAGE_VERSION=//p' Dockerfile)"
alpine_repository="$(sed -n 's/^ARG ALPINE_REPOSITORY_VERSION=//p' Dockerfile)"
case "$alpine_image" in
  "$alpine_repository".*) ;;
  *) echo "Alpine image patch must match its repository branch." >&2; exit 1 ;;
esac
grep -Fxq "FROM alpine:\${ALPINE_IMAGE_VERSION} AS tools" Dockerfile
