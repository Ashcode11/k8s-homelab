# Runbook: Phase 1 bootstrap (Talos + Cilium + Flux)

Run on the Mac from `~/Code/airlab`. Steps marked [ASK] need the owner's go-ahead.

## 0. Discovery (read-only)
Run the script in CLAUDE.md. Confirm: RAM tier, FileVault ON, free disk >= 60 GB.
Adjust `COLIMA_MEMORY` / `WORKER_MEMORY` in `versions.env` to the RAM tier:
| Mac RAM | COLIMA_MEMORY | WORKER_MEMORY |
|---|---|---|
| 16 GB | 8 | 5.0GiB |
| 24 GB | 12 | 8.0GiB |
| 32 GB | 18 | 14.0GiB |

## 1. Toolchain [ASK]
`make tools`

## 2. Validate offline
`make validate` (kustomize build + kubeconform; no cluster needed)

## 3. Runtime and cluster
```
make runtime-up
make cluster-up        # renders Cilium inline, creates airlab, waits for talosctl health
kubectl --context admin@airlab get nodes -o wide
cilium --context admin@airlab status --wait
```
Expected: 2 nodes Ready, Cilium OK, KubeProxyReplacement True.
If `cluster-up` hangs at node readiness: `talosctl --context airlab -n 10.5.0.2 logs controller-runtime`
and check the inline manifests applied (`talosctl -n 10.5.0.2 get manifests`).

## 4. Git + GitHub [ASK: creates a PRIVATE repo and pushes]
```
git init -b main && pre-commit install && git add -A && git commit -m "airlab: phase 1 scaffold"
gh repo create airlab --private --source=. --push
```

## 5. SOPS key + Flux
```
make sops-key                      # writes ~/.config/sops/age/airlab.agekey, secret sops-age, patches .sops.yaml
git commit -am "sops: set age recipient" && git push
export GITHUB_USER=<you> GITHUB_TOKEN=$(gh auth token)
make flux-bootstrap                # [ASK] pushes flux-system/
flux --context admin@airlab get all -A
```
Expected: infra-controllers and infra-configs Ready; HelmRelease kube-system/cilium Ready
(adopted, not reinstalled: pod ages should predate the HelmRelease).

## 6. Smoke tests
```
make smoke     # cilium connectivity test + Hubble UI via Gateway on 127.0.0.1:8080
make status    # record RAM numbers for the Phase 1 report
```

## 7. Persistence test (decides ADR 0001 follow-up)
```
colima stop && colima start
kubectl --context admin@airlab get nodes
```
Record whether the cluster comes back. Then sleep/wake the laptop and record again.
