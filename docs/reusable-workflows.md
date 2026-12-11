# Reusable workflows

| Workflow                                          | Purpose                                                                                                                                                                                                                                                                                                                                                                                                                                             | Inputs                 | Secrets                                                             | Outputs                        |
| ------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------- | ------------------------------------------------------------------- | ------------------------------ |
| [`build.yaml`](../.github/workflows/build.yaml)   | Builds the calling app's Dockerfile.                                                                                                                                                                                                                                                                                                                                       | —                      | `CONTAINER_REGISTRY`, `REGISTRY_USER`, `REGISTRY_PASSWORD`          | `full_image_name`, `image_tag` |
| [`deploy.yaml`](../.github/workflows/deploy.yaml) | Copies the calling app's `.idp/` manifests into the [`open-idp-apps`](https://github.com/jasondavindev/open-idp-apps) catalog repository (`apps/<app_name>/`). This is what registers the app under `developer-apps` in Argo CD — see [How the GitOps flow works](charts.md#how-the-gitops-flow-works). | `image_tag` (required) | `pat_write_token` — a PAT with `contents: write` on `open-idp-apps` | —                              |

`<app_name>` is derived from the calling repository's name, and `deploy.yaml` requires `.idp/values.yaml` to already exist in that repo, plus a
matching `apps/<app_name>/` folder and `developer-apps.applications` entry already present in
`open-idp-apps` / [`00-core/argo/values.yaml`](../00-core/argo/values.yaml).

Typical caller, in an application repository:

```yaml
jobs:
  build:
    uses: jasondavindev/open-idp/.github/workflows/build.yaml@main
    secrets:
      CONTAINER_REGISTRY: ${{ secrets.CONTAINER_REGISTRY }}
      REGISTRY_USER: ${{ secrets.REGISTRY_USER }}
      REGISTRY_PASSWORD: ${{ secrets.REGISTRY_PASSWORD }}

  deploy:
    needs: build
    uses: jasondavindev/open-idp/.github/workflows/deploy.yaml@main
    with:
      image_tag: ${{ needs.build.outputs.image_tag }}
    secrets:
      pat_write_token: ${{ secrets.OPEN_IDP_APPS_TOKEN }}
```
