# Open IdP

Infrastructure for production-like workloads on Kubernetes, managed through a **GitOps flow** with Argo CD.

## Repository layout

| Path                                   | Purpose                                                                                                                                 |
| -------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| [`00-local/`](00-local/)               | Everything that lives outside the cluster: the [KinD cluster declaration](00-local/kind/cluster.yaml) and the host nginx reverse proxy. |
| [`00-core/`](00-core/)                 | Bootstrap layer, installed manually. It holds Argo CD and the App of Apps declaration.                                                  |
| [`01-applications/`](01-applications/) | One folder per workload, each a Helm chart. Argo CD syncs these automatically.                                                          |
| [`charts/`](charts/)                   | Local reusable charts. See [Charts](docs/charts.md).                                                                                    |
| [`Makefile`](Makefile)                 | Wraps cluster creation, chart dependencies, the Argo CD install and the host proxy into `make bootstrap`.                               |

More documentation: [GitOps flow](docs/gitops.md), [Charts](docs/charts.md), and [Reusable workflows](docs/reusable-workflows.md).

## Deployment workflow

Git is the single source of truth: everything that runs in the cluster is declared here as a Helm chart. Argo CD is the only component installed by hand — from there on, it reconciles the rest of the platform from this repository.

![Deployment flow: GitHub Actions builds the image and updates the open-idp-apps catalog, Argo CD syncs it into one namespace per app, Traefik routes external traffic to them](docs/architecture.svg)

## Observability

![Observability flow: OTel agents collect telemetry from each node and ServiceMonitor targets, Gigapipe stores it in ClickHouse, and Thanos Ruler sends PrometheusRule alerts through Alertmanager to grafana-alerts-ui](docs/observability.svg)

## Bootstrap

### Requirements

- Docker 20.10+
- kind 0.33+

### Run

```sh
make bootstrap
```

Starts the platform setup and is safe to re-run. Argo CD syncs the
applications asynchronously.

Run `make wait-traefik` separately to wait for the Traefik CRDs and ingress path.

### Local access

Traffic reaches the cluster without any `port-forward`: Traefik's `web` entrypoint is a `NodePort` on a fixed port (`30080`), the KinD node publishes it as `127.0.0.1:8081`, and the host nginx container proxies `k8s.com` to it. The three numbers are coupled — changing one means changing [`00-local/kind/cluster.yaml`](00-local/kind/cluster.yaml), [`01-applications/traefik/values.yaml`](01-applications/traefik/values.yaml) and [`00-local/nginx/nginx.conf`](00-local/nginx/nginx.conf) together.

The only manual step left is DNS:

```sh
# add "127.0.0.1 k8s.com" to /etc/hosts — see 00-local/nginx/hosts.txt
```

The nginx container itself is started by `make proxy` (part of `make bootstrap`).

Access http://k8s.com/argo to list installed applications.
