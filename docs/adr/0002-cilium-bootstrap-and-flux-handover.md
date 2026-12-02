# ADR 0002: Cilium bootstrap via Talos inline manifest, then Flux handover

Status: Accepted, handover unproven until Phase 1 runs.

## Context
With Flannel and kube-proxy disabled, nodes stay NotReady until a CNI runs. Since Talos 1.12
the Docker provisioner has no flag to skip the readiness wait, so `cluster create` hangs if the
CNI is installed afterwards. Talos creates inline-manifest objects but never updates or deletes them.

## Decision
1. `talos/scripts/render-cilium.sh` renders Gateway API CRDs (v1.6.1, experimental channel) and
   Cilium 1.20.5 (`helm template`) into two `KubeInlineManifestConfig` documents applied to the
   control plane only.
2. Cilium is templated from the same values files the Flux HelmRelease consumes
   (`infrastructure/controllers/{base,airlab}/cilium/values.yaml`), so bootstrap and steady state
   cannot drift.
3. Every rendered object carries Helm ownership metadata (`meta.helm.sh/release-name=cilium`,
   `release-namespace=kube-system`, `app.kubernetes.io/managed-by=Helm`) so the HelmRelease adopts
   them instead of failing on existing resources.
4. Values: kube-proxy replacement via KubePrism (`localhost:7445`), Talos cgroup and capability
   settings, Gateway API on, Hubble relay + UI on, `bpf.masquerade` left off (avoids the documented
   CoreDNS breakage with Talos host DNS forwarding).
5. Laptop overlay: `gatewayAPI.hostNetwork.enabled=true`, listeners on 8080/8443 (no
   NET_BIND_SERVICE), published on 127.0.0.1 by talosctl.

## Fallbacks (in order; stop after two failures)
- Socket LB misbehaving with two node containers on one kernel: `socketLB.hostNamespaceOnly=true`.
- Kube-proxy replacement unusable in Docker: re-enable kube-proxy (`KubeProxyConfig enabled: true`,
  `kubeProxyReplacement=false`), document the evidence here.
- Helm adoption fails: delete the HelmRelease's conflicting objects in a maintenance window, or
  keep Cilium Talos-managed and upgrade with `talosctl upgrade-k8s`.

## Verification
`cilium status`, `make smoke` (connectivity test + Hubble UI through the Gateway),
`flux get helmreleases -n kube-system` shows cilium Ready with revision 1.
