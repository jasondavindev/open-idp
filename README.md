# Open IdP

Infrastructure for production-like workloads on Kubernetes, managed through a **GitOps flow** with Argo CD.

Git is the single source of truth: everything that runs in the cluster is declared here as a Helm chart. Argo CD is the only component installed by hand — from there on, it reconciles the rest of the platform from this repository.

![Deployment flow: GitHub Actions builds the image and updates the open-idp-apps catalog, Argo CD syncs it into one namespace per app, Traefik routes external traffic to them](docs/architecture.svg)

## Repository layout

| Path                                   | Purpose                                                                                                                                 |
| -------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| [`00-core/`](00-core/)                 | Bootstrap layer, installed manually. It holds Argo CD and the App of Apps declaration.                                                  |
| [`01-applications/`](01-applications/) | One folder per workload, each a Helm chart. Argo CD syncs these automatically.                                                          |
| [`charts/`](charts/)                   | Local reusable charts. See [Charts](docs/charts.md).                                                                                    |
| [`00-local/`](00-local/)               | Everything that lives outside the cluster: the [KinD cluster declaration](00-local/kind/cluster.yaml) and the host nginx reverse proxy. |
| [`Makefile`](Makefile)                 | Wraps cluster creation, chart dependencies, the Argo CD install and the host proxy into `make bootstrap`.                               |

More documentation: [GitOps flow](docs/gitops.md), [Charts](docs/charts.md), and [Reusable workflows](docs/reusable-workflows.md).

## Platform components

| Component      | Chart                             | Managed by              | Purpose                                                                          |
| -------------- | --------------------------------- | ----------------------- | -------------------------------------------------------------------------------- |
| Cluster        | — (`00-local/kind`)               | `make cluster`          | KinD v1.37.0, one control-plane + one worker                                     |
| Argo CD        | `argo-cd` 10.7.1                  | Manual (`00-core/argo`) | GitOps controller and UI                                                         |
| Traefik        | `traefik` 41.4.0                  | Argo CD                 | Ingress controller (CRD + Gateway API providers)                                 |
| ClickHouse     | `clickhouse` 0.3.13               | Argo CD                 | Storage for Gigapipe                                                             |
| Gigapipe       | `gigapipe` 0.3.0 (image v5.6.4)   | Argo CD                 | Stack for logs, metrics and traces                                               |
| OpenTelemetry  | `opentelemetry-collector` 0.184.3 | Argo CD                 | Observability framework for generating, collecting, and exporting telemetry data |
| Prometheus CRs | `kube-prometheus-stack` 94.6.0    | Argo CD                 | Provides monitoring CRDs                                                         |
| Grafana        | `grafana` 13.0.1                  | Argo CD                 | Dashboards and alert rule evaluation                                             |
| Grafana Operator | `grafana-operator` 5.26.0      | Argo CD                 | Syncs Grafana custom resources to the Grafana API                                |
| Retina         | `retina` v1.3.6                   | Argo CD                 | Network Observability                                                            |
| Sealed-secrets | `sealed-secrets` 2.22.0           | Argo CD                 | Manager for sealed secrets                                                       |

The Grafana umbrella chart installs Grafana and the Grafana Operator in the same namespace. The Operator connects to the Helm-managed Grafana instance using the existing `grafana-admin` Secret. Grafana provisions `Prometheus` and `Loki` with fixed UIDs (`prometheus` and `loki`). The example `GrafanaAlertRuleGroup` uses `prometheus` to evaluate the Retina packet drop rate every minute and alerts if it stays above 10 packets per second for five minutes. File-provisioned data sources are pruned when removed from `values.yaml`. Plugin auto-updates are disabled because the bundled plugin directory is read-only. Notification contact points are not configured by this example.

## Bootstrap

### Requirements

- Docker 20.10+
- kind 0.33+
- kubectl 1.30+
- helm 4.x
- make any
- yq 4.x

### Run

```sh
make bootstrap
```

Starts the platform setup and is safe to re-run. Argo CD syncs the
applications asynchronously:

0. **`preflight`** — verifies the host inotify sysctls.
1. **`cluster`** — `kind create cluster`, skipped if `open-idp` already exists.
2. **`deps`** — Helm dependencies update
3. **`argo-init`** — installs Argo CD _without_ the Applications. This lets its CRDs become available before the Applications are installed.
4. **`argo`** — installs the full bootstrap layer. Argo CD then syncs platform applications.
5. **`proxy`** — starts the host nginx container.

Run `make wait-traefik` separately to wait for the Traefik CRDs and ingress path.

### Local access

Traffic reaches the cluster without any `port-forward`: Traefik's `web` entrypoint is a `NodePort` on a fixed port (`30080`), the KinD node publishes it as `127.0.0.1:8081`, and the host nginx container proxies `k8s.com` to it. The three numbers are coupled — changing one means changing [`00-local/kind/cluster.yaml`](00-local/kind/cluster.yaml), [`01-applications/traefik/values.yaml`](01-applications/traefik/values.yaml) and [`00-local/nginx/nginx.conf`](00-local/nginx/nginx.conf) together.

The only manual step left is DNS:

```sh
# add "127.0.0.1 k8s.com" to /etc/hosts — see 00-local/nginx/hosts.txt
```

The nginx container itself is started by `make proxy` (part of `make bootstrap`).

| URL                      | Service    |
| ------------------------ | ---------- |
| `http://k8s.com/argo`    | Argo CD UI |
| `http://k8s.com/grafana` | Grafana    |
