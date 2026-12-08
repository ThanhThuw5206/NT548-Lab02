#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE_TAG:?Set IMAGE_TAG to the Git commit or a local tag}"
docker compose -f services/compose.yaml build
