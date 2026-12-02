# ADR 0001: Talos in Docker on macOS (Colima) for the laptop phase

Status: Accepted (2026-12-02). Revisit at Phase 9 (bare metal).

## Context
airlab must run on a MacBook Air today and move to bare-metal mini PCs later with no
app-manifest changes. Talos offers a Docker provisioner (`talosctl cluster create docker`).

## Decision
- Talos 1.14.x, 1 control plane + 1 worker, cluster name `airlab`, created by `make cluster-up`.
- Container runtime: Colima (vz). Free for any use, which matters because the lab doubles as
  team training. OrbStack (paid for commercial use) and Docker Desktop (paid at 250+ staff or
  $10M+ revenue) are drop-in alternatives if licensed.
- Talos config lives in git as patches (`talos/patches/`), not full machine configs: the Docker
  provisioner generates configs and PKI itself, so there is nothing secret to store for the laptop.
  talhelper + SOPS-encrypted secrets arrive with bare metal.

## Consequences (accepted limitations)
- No `talosctl upgrade` / `reset` in container mode. A Talos bump = destroy + recreate. Renovate
  never automerges Talos.
- No block devices, so no Talos volume encryption. Encryption at rest on the laptop is FileVault
  (see ADR 0006).
- No VIPs and no routable LoadBalancer IPs from macOS. Talos/Kubernetes APIs map to random host
  ports; the Gateway listens on node host network and is published on 127.0.0.1 only (ADR 0002).
- `--exposed-ports` binds 0.0.0.0 unless `--host-ip` is set. The Makefile pins 127.0.0.1.
- Must verify in Phase 1: does the cluster survive `colima stop/start` and a laptop reboot?
  If not, all in-cluster state is ephemeral and backups to Garage/R2 become mandatory before
  any real data (health) lands.
