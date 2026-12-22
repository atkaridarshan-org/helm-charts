# Helm charts

Every service is one release of the shared `service` chart, configured with a small values file in `platform-gitops`. Projects do not write their own Kubernetes manifests. Owned by `platform-team`.

The chart's options are in the [chart README](https://github.com/atkaridarshan-org/helm-charts/tree/main/charts/service#readme), and how to release a new version is in the [repo README](https://github.com/atkaridarshan-org/helm-charts#readme).
