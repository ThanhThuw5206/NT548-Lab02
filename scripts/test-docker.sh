#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE_TAG:?Set IMAGE_TAG to the built image tag}"
export ORDERS_HOST_PORT=0
compose=(docker compose --project-name "nt548-smoke-${BUILD_NUMBER:-local}-$$" -f services/compose.yaml)
cleanup() {
  "${compose[@]}" down --timeout 5
}
trap cleanup EXIT

"${compose[@]}" up --detach --wait --wait-timeout 90 --no-build
"${compose[@]}" exec -T orders python - http://127.0.0.1:8081 < scripts/smoke.py
