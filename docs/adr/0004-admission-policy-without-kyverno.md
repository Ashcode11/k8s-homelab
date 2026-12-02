# ADR 0004: Built-in admission policy + Kustomize components instead of Kyverno

Status: Proposed default. Owner may overrule.

## Context
The brief lists "Kyverno baseline". On a 16-32 GB laptop Kyverno's controllers cost roughly
0.5 GB. Its best argument here is generate rules (auto-create default-deny policies per namespace).

## Decision
- Default-deny networking is a Kustomize Component (`components/default-deny`: deny all
  ingress/egress, allow DNS to CoreDNS) plus opt-in components such as `allow-kube-apiserver`.
  Every app namespace includes it; validation makes a namespace without it fail review.
- Admission rules (no `:latest`, requests/limits present, no Bitnami images, no privileged pods
  outside allowed namespaces) use Kubernetes ValidatingAdmissionPolicy (GA since 1.30, CEL,
  no extra pods). Added in Phase 8 hardening; `scripts/validate.sh` already blocks Bitnami.
- Pod Security Admission stays at Talos' default `baseline`; namespaces that need hostPath
  (local-path-storage) are labelled `privileged` explicitly.

## Consequences
- Zero runtime cost; policy lives in git like everything else.
- No mutation or generation at admission time. If that is needed later, Kyverno can be added as
  its own profile without changing this layout.
- kube-system is not default-denied in Phase 1 (risk of locking out the CNI); revisit in Phase 8.
