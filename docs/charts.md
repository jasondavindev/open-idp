## Charts

Reusable charts kept in this repository. The shared Argo CD sync-wave convention
they all follow is documented in [`charts/README.md`](../charts/README.md).

| Chart                                                 | Purpose                                                                                                                                                                                                                                                                        |
| ----------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| [`argocd-app-of-apps`](../charts/argocd-app-of-apps/) | Renders an [app of apps application](https://argo-cd.readthedocs.io/en/latest/operator-manual/cluster-bootstrapping/#app-of-apps-pattern-alternative), used in `00-core/argo/values.yaml` at `developer-tools` and `internal-tools`. The entry point of the whole GitOps flow. |
| [`web`](../charts/web/)                               | Generic HTTP workload: `Deployment`, `ClusterIP` `Service`, Traefik `IngressRoute`, `ServiceAccount`, plus optional `HorizontalPodAutoscaler` and `PodDisruptionBudget`.                                                                                                       |

### Publishing

[`.github/workflows/charts.yaml`](../.github/workflows/charts.yaml) runs on every push to `main`
that touches `charts/**`. It packages and publishes both `web` and `argocd-app-of-apps`
as OCI charts.
