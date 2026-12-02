# ADR 0003: Profiles free RAM by removing Flux Kustomizations, not suspending them

Status: Accepted. Deviates from the brief's "suspend/resume" wording on purpose.

## Context
Profiles (core, obs, data, apps, ai, health) exist to fit the lab into laptop RAM.
`flux suspend` only stops reconciliation: every pod keeps running, so suspending frees nothing.

## Decision
- `core` is always on (listed in `clusters/airlab/kustomization.yaml`).
- Other profiles are Flux Kustomizations in `clusters/airlab/profiles/`, deliberately NOT listed
  in the root, so Flux never recreates them on its own.
- `make up-<p>`: apply the profile Kustomization, un-hibernate its CNPG clusters, reconcile.
- `make down-<p>`: hibernate its CNPG clusters (`cnpg.io/hibernation=on`: pods go, PVCs stay),
  then delete the profile Kustomization; `prune: true` garbage-collects everything it created.
- Stateful objects (CNPG `Cluster`, standalone PVCs, Garage data) must carry
  `kustomize.toolkit.fluxcd.io/prune: disabled` and the `airlab.dev/profile=<p>` label.
  CI will enforce this from Phase 3.

## Consequences
- Profile activation is imperative (Makefile), profile content is declarative (git). Acceptable for
  a single-operator lab; on bare metal all profiles can simply be listed in the root.
- `make status` shows which profiles are live (`flux get kustomizations`).
- Forgetting the prune-disabled annotation on a database = data loss on `down`. Hence the CI check.
