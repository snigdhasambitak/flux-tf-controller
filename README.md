# flux-tf-controller

GitOps automation for Terraform with Flux and the [tofu-controller](https://github.com/flux-iac/tofu-controller).

Flux syncs this repository to a cluster. Flux then installs the tofu-controller from its Helm chart, and the tofu-controller plans and applies the Terraform under `terraform/` whenever this repository changes.

This repository goes with the article [Terraform Controller Reconciliation via Gitops](https://snigdhasambit.medium.com/terraform-controller-reconciliation-via-gitops-4e704f11c8a0). The article uses the Weave tf-controller on Flux 0.37. This repository now uses its successor, the tofu-controller, on Flux 2. The flow is the same.

## Layout

| Path | What it holds |
| --- | --- |
| `gke-cluster/playground/flux-system` | Flux components and the sync for this repository |
| `gke-cluster/playground/tofu-controller` | HelmRepository and HelmRelease for the tofu-controller |
| `gke-cluster/playground/terraform-example` | `Terraform` objects that point at the Terraform in this repository |
| `terraform/hello` | A hello world configuration with no cloud resources |
| `terraform/gcs-bucket` | A Google Cloud Storage bucket built from `terraform/modules/gcs-bucket` |

## Prerequisites

* A Kubernetes cluster. The original demo ran on GKE. A local [kind](https://kind.sigs.k8s.io/) cluster is enough for the hello example.
* `kubectl` with cluster admin rights on that cluster.
* The [Flux CLI](https://fluxcd.io/flux/installation/) 2.x.
* A GitHub personal access token with admin rights on your fork of this repository.
* For the bucket example only: a Google Cloud project, and credentials for the runner pods, for example Workload Identity on the `tf-runner` service account.

## Bootstrap

Fork this repository, then run the following with your own GitHub user.

```shell
export GITHUB_TOKEN=<your token>

flux bootstrap github \
  --token-auth \
  --owner=<your github user> \
  --repository=flux-tf-controller \
  --branch=main \
  --path=gke-cluster/playground \
  --personal
```

Flux commits its own manifests to `gke-cluster/playground/flux-system` and then applies everything under `gke-cluster/playground`. That installs the tofu-controller and creates the `Terraform` objects.

Check that everything is ready.

```shell
flux get kustomizations
flux get helmreleases -n flux-system
kubectl -n flux-system get terraform
```

The first reconciliation can fail because the `Terraform` kind does not exist yet. Flux retries, and it succeeds once the HelmRelease has installed the tofu-controller CRDs.

On GKE Autopilot, the tofu-controller needs `usePodSubdomainResolution: true` in the HelmRelease values. See the [tofu-controller getting started guide](https://flux-iac.github.io/tofu-controller/getting_started/).

## The hello example

`terraform-example/hello.yaml` sets `approvePlan: auto`, as in the article. The controller plans and applies on every change and writes the outputs to the `hello-output` secret.

```shell
kubectl -n flux-system get terraform hello
kubectl -n flux-system get secret hello-output \
  -o jsonpath='{.data.terraform_hello}' | base64 -d
```

Change the `subject` default in `terraform/hello/main.tf` and push. The output changes on the next reconciliation.

## Plan review and approval

`terraform-example/gcs-bucket.yaml` leaves `approvePlan` out. That is the manual mode. The controller plans, but it does not apply until you approve that exact plan.

The object ships suspended with a placeholder project. To use it:

1. Set the `project` value in `gcs-bucket.yaml` to your Google Cloud project ID.
2. Remove `suspend: true`, then commit and push.
3. Wait for the plan, then read the plan ID from the object status.

   ```shell
   kubectl -n flux-system get terraform gcs-bucket
   ```

   The message names the plan, for example `plan-main-b8e362c206`.

4. Approve it by setting the plan ID in the manifest, then commit and push.

   ```yaml
   spec:
     approvePlan: plan-main-b8e362c206
   ```

The controller applies only that plan. A new commit produces a new plan with a new ID, so every change needs its own approval. Set `approvePlan: auto` to switch to automatic apply.

The [manual apply guide](https://flux-iac.github.io/tofu-controller/use-tf-controller/plan-and-manually-apply-terraform-resources/) has the details.

## State

The tofu-controller keeps Terraform state in Kubernetes secrets by default. Neither configuration declares a backend.

## Checks

The `validate` workflow runs `terraform fmt -check` and `terraform validate` on each configuration. It also validates the manifests with `kubeconform -strict` against the Flux and tofu-controller schemas.
