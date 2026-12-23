#!/usr/bin/env bash
# Lints and renders every chart with each of its ci/*.yaml value files, validates the output
# against the Kubernetes schemas, and checks that the service chart rejects bad values.
# Needs: helm, kubeconform. Usage: scripts/test.sh
set -euo pipefail
cd "$(dirname "$0")/../charts"
K8S_VERSION="${K8S_VERSION:-1.35.0}"
failed=0

for chart in */; do
  chart="${chart%/}"
  for values in "$chart"/ci/*.yaml; do
    echo "== $chart with $values"
    helm lint "$chart" -f "$values" --strict --quiet
    # HTTPRoute has no built-in schema in kubeconform, so CRDs are skipped rather than failing
    helm template "test-$chart" "$chart" -f "$values" \
      | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version "$K8S_VERSION" -
  done
done

# The service chart must refuse unsafe or malformed values before anything reaches a cluster.
reject() {
  local desc="$1"; shift
  if helm template t service "$@" >/dev/null 2>&1; then
    echo "FAIL: service chart accepted: $desc"; failed=1
  else
    echo "ok: service chart rejects: $desc"
  fi
}
min=(-f service/ci/minimal-values.yaml)
reject "missing image"
reject "image tag latest" --set image.repository=r --set image.tag=latest
reject "runAsNonRoot false" "${min[@]}" --set podSecurityContext.runAsNonRoot=false
reject "unknown top-level key" "${min[@]}" --set replica=2
reject "route without a gateway" "${min[@]}" --set route.enabled=true
reject "test traffic to something that is not an https address" "${min[@]}" --set canary.testTrafficUrl=bookstore
reject "no memory limit" "${min[@]}" --set resources.limits=null

exit "$failed"
