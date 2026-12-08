#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE_TAG:?Set IMAGE_TAG to the built image tag}"
cluster="${KIND_CLUSTER:-nt548-lab02}"
kubectl_cmd=(kubectl --context "kind-$cluster")
namespace=nt548-lab02
work_dir=$(mktemp -d)
forward_pid=

cleanup() {
  if [[ -n "$forward_pid" ]]; then
    kill "$forward_pid" 2>/dev/null || true
    wait "$forward_pid" 2>/dev/null || true
  fi
  rm -rf -- "$work_dir"
}
trap cleanup EXIT

kind load docker-image "nt548-products:$IMAGE_TAG" "nt548-orders:$IMAGE_TAG" --name "$cluster"
cp -R k8s/. "$work_dir/"
cat >> "$work_dir/kustomization.yaml" <<EOF
images:
  - name: nt548-products
    newTag: "$IMAGE_TAG"
  - name: nt548-orders
    newTag: "$IMAGE_TAG"
EOF

"${kubectl_cmd[@]}" apply -k "$work_dir"
"${kubectl_cmd[@]}" -n "$namespace" rollout status deployment/products --timeout=180s
"${kubectl_cmd[@]}" -n "$namespace" rollout status deployment/orders --timeout=180s
"${kubectl_cmd[@]}" -n "$namespace" get deployments,pods,svc
"${kubectl_cmd[@]}" -n "$namespace" port-forward --address 127.0.0.1 svc/orders :8081 >"$work_dir/port-forward.log" 2>&1 &
forward_pid=$!

for attempt in {1..30}; do
  local_port=$(sed -n 's/^Forwarding from 127\.0\.0\.1:\([0-9]*\) -> .*$/\1/p' "$work_dir/port-forward.log")
  if [[ -n "$local_port" ]]; then
    python3 scripts/smoke.py "http://127.0.0.1:$local_port"
    exit 0
  fi
  if ! kill -0 "$forward_pid" 2>/dev/null; then
    break
  fi
  sleep 1
done

cat "$work_dir/port-forward.log" >&2
exit 1
