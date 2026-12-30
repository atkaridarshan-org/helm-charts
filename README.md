# helm-charts

Helm charts maintained by `platform-team` for every project in `atkaridarshan-org`, published to GHCR as OCI artifacts. Projects do not write their own Kubernetes manifests: each service is one release of a shared chart, configured with a small values file in `platform-gitops`.

| Chart | Purpose | Registry |
|---|---|---|
| [service](charts/service) | One stateless HTTP service: Deployment, or Rollout for canary releases, Service, ServiceAccount, optional HTTPRoute, HPA and PodDisruptionBudget | `oci://ghcr.io/atkaridarshan-org/charts/service` |

## Using a chart

```bash
helm install bookstore-backend oci://ghcr.io/atkaridarshan-org/charts/service --version 1.4.1 -f values.yaml
```

In the cluster, Argo CD deploys it from this repo at a release tag (`service-1.4.1`), which `platform-gitops` pins per environment. Kargo moves a new release to dev and then staging by itself, and opens a pull request for prod. See [the service chart README](charts/service/README.md) for its values.

## Canary releases

With `canary.enabled`, a new version of a service first runs on one pod and has to pass a check. This is what happens with 4 replicas:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/canary-check-dark.svg">
  <img src="docs/images/canary-check-light.svg" alt="The new version replaces one of four pods and gets about a quarter of the requests. Argo Rollouts reads that pod's request logs from Loki and checks them three times, a minute apart: 95% without server errors and 95% within 500 ms. No data counts as failed. If all checks pass, the other pods follow one at a time. If one fails, the new pod is removed and the old version stays." width="100%">
</picture>

How to turn it on, and what the cluster needs for it, is in the [service chart README](charts/service/README.md#canary-releases).

## How releases work

A chart's version lives in its `Chart.yaml`. Merging a change to `main` with a new version publishes it and creates the release and its tag, for example `service-1.4.1`. Nobody creates tags by hand. What each version changed is under [Releases](https://github.com/atkaridarshan-org/helm-charts/releases) and is made from the titles of the merged pull requests. To undo an upgrade, first turn off `autoPromotionEnabled` for that environment in `platform/delivery/` in `platform-gitops`, or Kargo moves it forward again. Then set `chartRelease` back to the earlier version.

| Event | What CI does (`.github/workflows/charts.yml`) |
|---|---|
| Pull request | Runs `scripts/test.sh` (lint, render with every `ci/*.yaml`, Kubernetes schema validation, negative cases), then fails if a changed chart still has a version that is already published |
| Push to `main` | Packages and pushes every chart whose version is not yet in GHCR, then creates its GitHub Release and tag |

Published versions are never overwritten, so `service 1.0.0` means the same thing forever and environments can pin it safely. Versions follow semver from the consumer's point of view:

- patch: a fix with no change to values or rendered behaviour that users rely on
- minor: a new optional value; existing values files keep working
- major: a value is renamed or removed, or defaults change behaviour

Why charts are versioned and pinned this way: [ADR 0001](docs/adr/0001-one-generic-service-chart.md).

## Working on a chart

```bash
scripts/test.sh                       # needs helm and kubeconform
helm template x charts/service -f charts/service/ci/full-values.yaml
```

Add a `ci/*.yaml` file for any new feature so CI renders and validates it, and a `reject` case in `scripts/test.sh` for any new guardrail.
