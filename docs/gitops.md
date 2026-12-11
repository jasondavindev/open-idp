## How the GitOps flow works

```mermaid
sequenceDiagram
    actor Developer
    participant AppRepo as Application repo
    participant CI as Application CI
    participant Build as build.yaml
    participant Registry as Container registry
    participant Deploy as deploy.yaml
    participant Catalog as open-idp-apps
    participant Config as open-idp
    participant Argo as Argo CD
    participant Cluster as Kubernetes

    Note over Developer,AppRepo: Initial application setup
    Developer->>AppRepo: 1. Create application code
    Developer->>AppRepo: 2. Create Dockerfile
    Developer->>AppRepo: 3. Create .idp/ manifests, including values.yaml
    Developer->>AppRepo: 4. Configure CI to call build.yaml, then deploy.yaml
    Developer->>Catalog: 5. Publish initial apps/app-name manifests
    Developer->>Config: Register app in developer-apps.applications

    Note over Developer,AppRepo: A later application change
    Developer->>AppRepo: 6. Commit and push the change
    AppRepo->>CI: Trigger workflow on push
    CI->>Build: Call reusable build workflow
    Build->>Registry: Build and push image tagged with commit SHA
    Build-->>CI: Return image_tag
    CI->>Deploy: Call reusable deploy workflow with image_tag
    Deploy->>AppRepo: Read .idp/ manifests
    Deploy->>Catalog: Recursively copy .idp/* into apps/app-name
    Deploy->>Catalog: Set image tag in values.yaml
    opt values.yaml changed
        Deploy->>Catalog: Stage, commit, and push values.yaml
        Argo->>Catalog: Detect new catalog commit
        Argo->>Cluster: Sync application manifests to its namespace
        Cluster->>Registry: Pull the new image
    end
```

1. `00-core/argo` is installed manually with Helm. It bundles the upstream `argo-cd` chart plus two instances of the local `argocd-app-of-apps` chart: `internal-tools` for platform components and `developer-apps` for developer applications.
2. `internal-tools` renders, for each entry in its `applications` map, an `AppProject` and an `Application` pointing at `01-applications/<name>` in this repository — the platform components listed in the [root README](../README.md#platform-components).
3. `developer-apps` does the same, but pointing at `apps/<name>` in the [`open-idp-apps`](https://github.com/jasondavindev/open-idp-apps) catalog repository. The application must be registered in [`00-core/argo/values.yaml`](../00-core/argo/values.yaml); the [`deploy.yaml`](../.github/workflows/deploy.yaml) reusable workflow updates its catalog folder (see [Reusable workflows](reusable-workflows.md)).
4. Argo CD syncs each application (auto-sync with prune and self-heal), creating its namespace on the fly.

Adding a platform workload means add a new folder in `01-applications/` plus one line in [`00-core/argo/values.yaml`](../00-core/argo/values.yaml).

To onboard a developer application, publish its initial `apps/<name>/` folder in `open-idp-apps`, add it to `.developer-apps.applications` in `00-core/argo/values.yaml`, and configure its repository to call the build and deploy reusable workflows. No `kubectl apply` is needed.

Application-specific parameters are documented in the [chart README](../charts/argocd-app-of-apps/README.md).
