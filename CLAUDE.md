# airlab: handoff for Claude Code (local, on the MacBook Air)

Phase 0 research and the Phase 1 scaffold were written by a cloud session on 2026-12-02.
That session could not run macOS commands, so nothing has been executed on this Mac yet.

Current state:
- Repo scaffold is complete for Phase 1 and passes `make validate` (kustomize build + kubeconform).
- Not yet done on hardware: discovery, `make tools`, `make cluster-up`, Flux bootstrap, smoke tests.
- `helm template` for Cilium has NOT been run yet (helm was unreachable from the cloud session);
  `make render` is the first real test of talos/scripts/render-cilium.sh.
- Follow docs/runbooks/phase-1-bootstrap.md step by step. Read docs/adr/ before changing design.

Next action: finish Phase 0 step 1 below, then report and STOP for approval before installing
anything (per the brief's "ask before" rules).

## Working rules (from the brief)
- Treat the owner as a senior architect: direct, challenge weak choices, no fluff. Never use em dashes.
- Ask before: installing software, exposing anything to the network, creating cloud resources,
  pushing, making the repo public. Never post to social media.
- Use a task list. If something fails twice, stop and give options.
- After each phase: verify, write ADRs, update README, draft blog/LinkedIn/X with REAL numbers only, then STOP.

## Phase 0, step 1: host discovery (run this first, read-only)
```bash
sysctl -n machdep.cpu.brand_string hw.memsize hw.ncpu; sw_vers; df -h ~; fdesetup status
ls -d ~/.orbstack ~/.colima ~/.docker 2>&1
for t in brew orb docker colima talosctl kubectl flux helm cilium sops age gh ollama tailscale talhelper kubeconform gitleaks pre-commit; do
  printf '%-12s ' "$t"; command -v "$t" >/dev/null || { echo MISSING; continue; }
  ("$t" --version 2>/dev/null || "$t" version --client 2>/dev/null || "$t" version 2>/dev/null) | head -1
done
lsof -nP -iTCP:11434 -sTCP:LISTEN; ollama list 2>/dev/null; memory_pressure | tail -1
```
Already observed from the cloud session: no ~/.docker, ~/.orbstack, ~/.colima, ~/.kube, ~/.talos
in $HOME (so no container runtime or cluster has run here); ~/.ollama exists.
Confirm with the owner that this Mac is the airlab host.

## Version pins (verified 2026-12-02)
| Component | Pin | Note |
|---|---|---|
| Talos | 1.14.x (docs image v1.14.7) | supports K8s 1.33-1.37; new multi-document config format |
| Kubernetes | 1.36 | Flux 2.10 tests 1.37 and drops 1.34; 1.36 leaves headroom |
| Cilium | 1.20.x | Gateway API v1.6; never below 1.19.5 (HTTPRoute mirror CVE) |
| Flux | 2.10 | check release notes: Provider API v1 deprecated fields removed |
| CloudNativePG | 1.30 | in-tree Barman removed: use Barman Cloud Plugin (sidecar per DB) |
| Forgejo | 15 LTS | supported to 2027-07-15; chart dropped bundled Valkey |
| Garage, VictoriaMetrics, LiteLLM, kagent | pin in their phases | |

## Known breakers and the chosen fix
1. `talosctl cluster create docker` hangs without a CNI (skip-readiness flag only exists for QEMU since 1.12).
   Fix: Cilium + Gateway API CRDs as a Talos inline manifest (`KubeInlineManifestConfig`), then hand
   Cilium over to a Flux HelmRelease. Talos never updates inline manifests. Prove the handoff first.
2. Talos 1.14 config: disable Flannel by deleting `KubeFlannelCNIConfig`; `KubeProxyConfig enabled:false`.
   Use plain talosctl patches in talos/ for the Docker cluster; decide talhelper in Phase 9.
3. Container mode: no `talosctl upgrade/reset`. Talos version bumps = destroy/recreate; Renovate must never
   automerge Talos. No block devices: Talos disk encryption unavailable. Health data at rest on the laptop =
   FileVault (verify `fdesetup status` is On, else stop) + encrypted backups; Talos volume encryption on bare metal.
   Write ADR. Storage: local-path-provisioner behind a fixed StorageClass name both overlays define.
4. macOS networking: Talos/K8s APIs on random host ports, no VIPs. Gateway runs on worker host network with
   ports published on 127.0.0.1 only; remote access via Tailscale only (ask first). Ollama stays bound to
   localhost; cluster reaches it through the runtime's host gateway IP via a fixed Endpoints + Cilium egress
   rule limited to that IP:11434. Verify from a pod in Phase 1.
5. Cilium KPR: kubeProxyReplacement=true, k8sServiceHost=localhost, k8sServicePort=7445,
   cgroup.autoMount.enabled=false, cgroup.hostRoot=/sys/fs/cgroup, Talos capability lists.
   Set forwardKubeDNSToHost=false if bpf.masquerade=true (CoreDNS breakage). Fallback if socket LB misbehaves
   with two node containers on one kernel: socketLB.hostNamespaceOnly=true. Fails twice: document and stop.
6. Runtime licence: OrbStack free only for personal use; Docker Desktop paid at 250+ staff or $10M+ revenue;
   team training may count as commercial. Default: Colima (free). Owner may override to OrbStack.
7. Audit every chart for Bitnami images/subcharts (kubectl hook jobs especially); enforce in CI.
8. Laptop: sleep skips CronJobs (use startingDeadlineSeconds + idempotent catch-up; lab-health reports misses);
   fanless thermal throttling biases llm-evalbench (record thermal state); test barman-cloud against Garage
   (S3 checksum-header compatibility) before trusting backups.

## Defaults chosen (owner said "do it yourself"; revisit only if he objects)
- Runtime: Colima (vz, Rosetta off), sized from the RAM tier below.
- Policy: ValidatingAdmissionPolicy + Kustomize component that stamps default-deny CiliumNetworkPolicy
  into every namespace, instead of Kyverno (saves about 0.5 GB). ADR it.
- Trivy: image scanning in CI; Trivy Operator on a schedule, not continuous.
- Logs: Loki (as briefed). VictoriaLogs noted as an alternative in the ADR.
- Velero: deferred to the bare-metal overlay.
- Each app's CNPG Cluster lives in that app's profile; up-data = operator + plugin + Garage only.

## RAM budget (estimates; replace with kubectl top after Phases 1-2)
| Profile | Est. GB |
|---|---|
| Runtime VM overhead + macOS/browser/IDE | 7-8 |
| core (Talos CP+worker, Cilium+Hubble, Flux, cert-manager, policy, Trivy, Tailscale, CoreDNS) | 4.0-4.5 |
| obs (VictoriaMetrics+vmagent, Grafana, Loki, Alloy, Alertmanager, Gatus) | 1.5-1.8 |
| data (CNPG operator+plugin, Garage) | 0.5 |
| apps (Forgejo+PG+runner idle, Hugo, n8n+PG) | 1.2 idle, +1.5-2 during CI |
| ai in-cluster (LiteLLM, Open WebUI, SearXNG, Phoenix, MCP gateway+servers, kagent, PGs) | 3.0-3.5 |
| Ollama native | 3B about 2.5, 8B about 6, 14B about 10 |
| health (FastAPI+PG) | 0.4 |

Tiers: 8 GB stop. 16 GB core + one profile; AI only with 3B and without kagent/Open WebUI.
24 GB core+obs+data always; apps or ai, not both (8B). 32 GB everything with 8B; 14B only after down-apps.

## Next
1. Run discovery, confirm FileVault and RAM tier, set COLIMA_MEMORY/WORKER_MEMORY in versions.env, report.
2. Get approval for `make tools`.
3. Phase 1 per docs/runbooks/phase-1-bootstrap.md. GitOps repo: github.com/Ashcode11/k8s-homelab
   (currently PUBLIC; owner must confirm public vs private before anything sensitive lands). Ask before pushing.
4. Record measured RAM, what broke and the fix, update ADR 0001/0002 with evidence, then STOP.

## Pins actually used in the scaffold
Talos v1.14.7, Kubernetes 1.36.0, Cilium 1.20.5 (OCI chart), Gateway API v1.6.1 (experimental
channel), Flux v2.10.1, local-path-provisioner v0.0.37. All in versions.env or the kustomizations.

## Unverified assumptions to check first in Phase 1
- `--memory-*` flag value format ("2.5GiB") and repeatable `--config-patch` / comma-separated
  `--exposed-ports` on `talosctl cluster create docker`.
- Talos accepts a v1alpha1 `machine.kubelet.extraMounts` patch alongside 1.14 multi-doc patches.
- Flux helm-controller adopts the inline-installed Cilium objects (Helm ownership metadata).
- Flux kustomize-controller fetches remote URL resources (gateway-api, local-path) in kustomizations.
- Cluster survives `colima stop/start` and laptop sleep.

## Original brief (verbatim, source of truth)

ROLE
You are my platform engineering pair. I am a Cloud/Solution Architect (12 yrs; Azure, AWS, GCP; Azure Solutions Architect Expert). Treat me as senior: be direct, challenge weak choices, no fluff.

GOAL
Build "airlab": a production-style Kubernetes homelab in the style of Mischa van den Burg's KubeCraft homelab (Talos Linux, Cilium, Flux CD, CloudNativePG, self-hosted Git, blog, quantified-self dashboards, AI-assisted automated updates), adapted to run on my MacBook Air (Apple Silicon) today and migrate to bare-metal mini PCs later WITHOUT manifest changes. Differentiate it from his: agentic AI with real guardrails, FinOps, and enterprise cloud architecture patterns. It is my public portfolio and a training sandbox for my team's Forward Deployed Engineer skills.

PHASE 0: DISCOVER (report, then wait for my OK)
- Detect chip, RAM, disk, macOS: `sysctl -n machdep.cpu.brand_string hw.memsize`, `sw_vers`, `df -h ~`.
- Check installed: brew, OrbStack/Docker/Colima, talosctl, kubectl, flux, helm, cilium CLI, sops, age, gh, ollama, tailscale.
- Web-search current versions and known issues for: Talos on Docker on macOS (talosctl cluster create), Cilium on Talos (kube-proxy replacement, Gateway API), Flux, CNPG, Forgejo. Report anything that will break on my setup BEFORE building.
- Propose a RAM budget per profile for my actual RAM. If something won't fit, say so and propose cuts.

HARD CONSTRAINTS
- Cluster: Talos via `talosctl cluster create` (Docker provisioner), 1 control plane + 1 worker, named "airlab". Talos machine configs + patches live in git (talos/), generated with talhelper or plain talosctl patches; secrets encrypted with SOPS + age.
- CNI: Cilium (installed via Talos inline manifest or Helm at bootstrap), kube-proxy replacement if it works under Docker (otherwise document why not), Gateway API, Hubble UI. Default-deny CiliumNetworkPolicies per namespace.
- GitOps: Flux CD bootstrapped against GitHub. Structure: clusters/airlab/, infrastructure/{controllers,configs}/, apps/{base,airlab}/. Kustomize overlays so a future clusters/baremetal/ reuses everything. SOPS decryption via Flux.
- Ollama runs NATIVELY on macOS (Metal GPU), never in-cluster. Cluster reaches it through LiteLLM.
- Profiles via Makefile: up-core, up-obs, up-data, up-apps, up-ai, up-health, down-<profile>, status, nuke. Implement by suspending/resuming Flux Kustomizations. README states RAM per profile.
- Every workload: requests/limits, arm64/multi-arch images, no Bitnami images/charts.
- Postgres: CloudNativePG operator; ONE CNPG cluster per app that needs a DB (forgejo, n8n, research, health, cost, evals). Scheduled backups to S3-compatible storage (Garage in-cluster now; R2 later, ask me).
- Health data: real data NEVER in git. Synthetic sample data in repo; real data in an encrypted local PV. Health agent reports trends and suggestions, never diagnoses.
- Agents: one ServiceAccount each, read-only RBAC by default, Cilium egress allowlist, token budget per run, traces in Arize Phoenix, any write action requires my approval via PR or ntfy/Telegram.
- Ask before: installing software, exposing anything to the network, creating cloud resources, pushing, making the repo public. Never post to social media.

STACK
Platform: Talos, Cilium (+Gateway API, Hubble), Flux, SOPS+age, cert-manager, Kyverno baseline, Trivy Operator, Tailscale operator (no public ports), Velero.
Observability: VictoriaMetrics (or kube-prometheus-stack if RAM allows; justify), Grafana, Loki, Alloy/OTel, Alertmanager, Gatus or Uptime Kuma.
Data: CloudNativePG + pgvector, Garage, Qdrant (only if pgvector proves insufficient; justify).
Apps: Forgejo (mirror to GitHub), Hugo blog built by CI and served in-cluster, n8n, Argo Workflows or Flux-friendly CronJobs (justify choice).
AI: LiteLLM -> native Ollama (+ optional cloud key), MCP gateway in front of Kubernetes (read-only), Prometheus, Grafana, Postgres, GitHub MCP servers; kagent vs LangGraph evaluation with a recommendation; Open WebUI; SearXNG; Phoenix.

WORKLOADS (in order)
1. renovate-ai-reviewer: Renovate on the repo; an agent reads each PR's changelog/release notes, checks for breaking changes against my manifests, comments a risk score + summary; patch-level + low-risk auto-merge via Flux, everything else waits for me.
2. lab-health: weekly report (resource use, failed jobs, cert expiry, Trivy findings, CNPG backup status).
3. aiops-triage: Alertmanager webhook -> agent queries PromQL, Loki, Hubble flows, k8s (read-only) -> RCA hypothesis + proposed fix as a PR.
4. research-digest: nightly; arXiv, HN, RSS, AWS/Azure What's New on topics in a ConfigMap; summarize, embed to pgvector, deliver via ntfy/Telegram.
5. quantified-self: Health Auto Export (Apple Health) JSON -> FastAPI ingest -> CNPG -> Grafana (sleep, HRV, resting HR, steps, workouts, habits); weekly coach agent.
6. cost-watch: daily AWS Cost Explorer + Azure Cost Management (read-only creds I supply) -> Grafana + anomaly alerts.
7. llm-evalbench: weekly run of /evals/prompts.yaml across local models; quality, latency, tok/s to Grafana.
8. blog + lab-narrator: Friday agent drafts a blog post, an X thread and a LinkedIn post from the week's commits, merged PRs and dashboard numbers into content/drafts/YYYY-WW/. Drafts only. Never invent numbers; use [placeholders].

REPO
airlab/: README (Mermaid architecture, profiles/RAM table, quickstart, screenshots), Makefile, talos/, clusters/airlab/, infrastructure/, apps/, workloads/<name>/ (code + Dockerfile), evals/, blog/ (Hugo), docs/adr/, docs/runbooks/, content/drafts/, .github/workflows/ (build to GHCR, kubeconform, kustomize build, trivy, gitleaks), renovate.json, .sops.yaml, .pre-commit-config.yaml. Private until I approve public.

METHOD
Phases: 0 Discover, 1 Talos + Cilium + Flux bootstrap, 2 Observability, 3 Data (CNPG + Garage + backups), 4 Forgejo + blog, 5 AI layer + guardrails, 6 Workloads 1-4, 7 Workloads 5-8, 8 Hardening + docs, 9 (later) bare-metal migration plan: clusters/baremetal/ overlay + Talos configs for mini PCs, proving zero app-manifest changes.
After EACH phase: verify (talosctl health, cilium status, flux get all, kubectl top, smoke tests), write ADRs, update README, draft one blog post + LinkedIn post + X thread with real numbers only, then STOP and summarize: done, RAM used, what broke and how you fixed it, next.
Use a task list. If something fails twice, stop and give me options.

START with Phase 0 now.
