# ADR 0006: Health data encryption at rest on the laptop

Status: Accepted conditionally: requires FileVault ON (checked in Phase 0 discovery).

## Context
The brief asks for real health data on an encrypted local PV. Talos-in-Docker has no block
devices, so Talos volume encryption (LUKS) is unavailable on the laptop.

## Decision
- Laptop: encryption at rest = macOS FileVault (covers the Colima VM disk image).
  If FileVault is off, Phase 7 does not start.
- Backups of the health database go to S3-compatible storage encrypted client-side.
- Synthetic sample data only in git; `workloads/quantified-self/data/real/` is gitignored
  (a dedicated pre-commit guard is added in Phase 7).
- Bare metal: Talos volume encryption (TPM or static key) for the health volume.

## Consequences
- Weaker isolation than a dedicated encrypted volume: anything that can read the VM disk while
  the Mac is unlocked can read the data. Acceptable for a single-user laptop; documented for
  portfolio readers rather than hidden.
