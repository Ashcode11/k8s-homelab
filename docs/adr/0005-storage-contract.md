# ADR 0005: Storage contract for zero app-manifest changes across clusters

Status: Accepted.

## Decision
- Apps and CNPG clusters never set `storageClassName`; they use the cluster default.
- Laptop: local-path-provisioner v0.0.37 is the default class, writing to
  `/var/local-path-provisioner` (bind-mounted rshared into kubelet by `talos/patches/storage.yaml`,
  because `/opt` is read-only on Talos).
- Bare metal: the `clusters/baremetal` overlay defines its own default class (Talos user volumes,
  encrypted), and nothing under `apps/` changes.

## Consequences
- Laptop PVs live inside the Talos node container's `/var`, i.e. inside the Colima VM disk.
  They survive pod restarts; whether they survive `colima stop` is a Phase 1 test (ADR 0001).
