# airlab

A production-style Kubernetes homelab that runs on a MacBook Air today and moves to
bare-metal mini PCs later without app-manifest changes. Talos Linux, Cilium, Flux CD,
CloudNativePG, self-hosted Git, and agentic AI with real guardrails, FinOps and enterprise
cloud architecture patterns.

> Status: Phase 1 scaffold (Talos + Cilium + Flux). Not yet run on hardware. Numbers in this
> README are estimates until replaced by measured `kubectl top` output.

## Architecture (Phase 1)

```mermaid
flowchart LR
  subgraph mac["MacBook Air (macOS)"]
    ollama["Ollama (native, Metal)\nlocalhost:11434"]
    browser["Browser\n*.airlab.localhost:8080"]
    subgraph colima["Colima VM"]
      subgraph talos["Talos cluster 'airlab'"]
        cp["control plane\nCilium agent + Gateway (host network :8080)"]
        w["worker\nworkloads"]
      end
    end
  end
  gh["GitHub\nAshcode11/k8s-homelab"] -->|Flux pulls| talos
  browser -->|127.0.0.1:8080| cp
  w -. "LiteLLM (Phase 5)\nCilium egress allowlist" .-> ollama
```

## Profiles and RAM (estimates)

| Profile | Contents | Est. RAM |
|---|---|---|
| core (always on) | Talos CP + worker, Cilium + Hubble, Flux, local-path, policies | 4.0-4.5 GB |
| obs | VictoriaMetrics, Grafana, Loki, Alloy, Alertmanager, Gatus | 1.5-1.8 GB |
| data | CNPG operator + Barman plugin, Garage | 0.5 GB |
| apps | Forgejo + Postgres + runner, Hugo blog, n8n + Postgres | 1.2 GB idle |
| ai | LiteLLM, Open WebUI, SearXNG, Phoenix, MCP gateway, agents | 3.0-3.5 GB + Ollama model |
| health | quantified-self API + Postgres | 0.4 GB |

`make up-<profile>` / `make down-<profile>`. Down removes the profile's workloads and
hibernates its databases; data survives (docs/adr/0003).

## Quickstart (macOS, Apple Silicon)

```bash
make tools          # Homebrew toolchain
make validate       # offline: kustomize build + kubeconform
make runtime-up     # Colima VM
make cluster-up     # Talos + Cilium (inline bootstrap)
make sops-key       # age key -> flux-system/sops-age
make flux-bootstrap # Flux against github.com/Ashcode11/k8s-homelab
make smoke status
```

Full procedure: [docs/runbooks/phase-1-bootstrap.md](docs/runbooks/phase-1-bootstrap.md).

## Layout

```
talos/                 Talos patches + Cilium render script (configs are generated, not stored)
clusters/airlab/       Flux entrypoint: core always on, profiles/ toggled by make
infrastructure/        controllers/ and configs/, each with base/ + airlab/ overlays
apps/                  base/ + airlab/<profile>/
components/            reusable Kustomize components (default-deny, allow-kube-apiserver)
docs/adr/              decisions, including what does NOT work on a laptop and why
```

## Decisions worth reading
- [0001 Talos in Docker on macOS](docs/adr/0001-talos-in-docker-on-macos.md): what you give up
- [0002 Cilium bootstrap and Flux handover](docs/adr/0002-cilium-bootstrap-and-flux-handover.md)
- [0003 Profiles free RAM, suspend does not](docs/adr/0003-profiles-free-ram-not-just-suspend.md)
- [0004 Admission policy without Kyverno](docs/adr/0004-admission-policy-without-kyverno.md)
- [0005 Storage contract](docs/adr/0005-storage-contract.md)
- [0006 Health data at rest](docs/adr/0006-health-data-at-rest.md)
