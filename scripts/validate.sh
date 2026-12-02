#!/usr/bin/env bash
# Offline validation: every kustomize overlay must build, and every object must match a
# schema (Kubernetes, Flux, Cilium, Gateway API via the datree CRD catalog).
# Also fails on any Bitnami image or chart reference (hard constraint).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

K8S_SCHEMA_VERSION="${K8S_SCHEMA_VERSION:-master}"
CATALOG='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
KC=(kubeconform -strict -summary -kubernetes-version "$K8S_SCHEMA_VERSION"
    -schema-location default -schema-location "$CATALOG"
    -skip CustomResourceDefinition)

fail=0
OVERLAYS=(
  infrastructure/controllers/airlab
  infrastructure/configs/airlab
  apps/airlab/obs apps/airlab/data apps/airlab/apps apps/airlab/ai apps/airlab/health
)
for dir in "${OVERLAYS[@]}"; do
  echo "== $dir"
  if ! out="$(kustomize build "$dir")"; then echo "kustomize build failed: $dir"; fail=1; continue; fi
  if [[ -n "$out" ]]; then
    printf '%s\n' "$out" | "${KC[@]}" - || fail=1
    if printf '%s\n' "$out" | grep -qiE 'bitnami'; then echo "Bitnami reference found in $dir"; fail=1; fi
  else
    echo "(empty overlay)"
  fi
done

echo "== Flux objects"
"${KC[@]}" clusters/airlab/core.yaml clusters/airlab/profiles/*.yaml || fail=1

echo "== Talos patches parse"
for f in talos/patches/*.yaml; do
  python3 -c 'import sys,yaml; list(yaml.safe_load_all(open(sys.argv[1])))' "$f" || { echo "bad yaml: $f"; fail=1; }
done

exit "$fail"
