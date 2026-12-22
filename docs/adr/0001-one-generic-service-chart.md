# 0001: One generic service chart, released by version bump and pinned per environment

- Status: accepted
- Date: 2026-12-22
- Deciders: platform-team

## Context

The blueprint's `mern-chart` deployed the whole bookstore (frontend, backend and MongoDB) as one release, looping over a `services` map. That shape ties every service to one release cycle, puts a database in the same chart as stateless apps, and cannot be reused by another project. It was also consumed straight from a Git path on `main`, so any merge to the chart changed every environment at once.

## Decision

- One generic `service` chart for stateless HTTP services, one release per service. Projects supply a small values file; they do not fork or copy the chart.
- Security and operability defaults are built in (non-root, seccomp, dropped capabilities, probes, resource requests and a memory limit), and `values.schema.json` refuses values that would remove them or that contain typos.
- Databases are not part of this chart.
- The version in `Chart.yaml` is the release: merging a new version to `main` publishes it to `oci://ghcr.io/atkaridarshan-org/charts` and tags the commit `<chart>-<version>`. A published version is never overwritten, and CI fails a PR that changes a chart without bumping its version.
- Environments pin a release tag, such as `service-1.1.0`, in `platform-gitops`. Argo CD reads the chart from this public repo at that tag, so it needs no registry credentials. Chart upgrades are rolled out like application releases: dev first, then staging, then prod, each a reviewed change.

Options not taken:

- One chart per project or service: duplicated templates drift, and platform fixes must be repeated everywhere.
- Consuming the chart from Git (`targetRevision: main`): no immutable versions, so environments cannot be pinned independently.
- Tag-triggered releases: a second step that is easy to forget; the version in `Chart.yaml` is already the source of truth.

## Consequences

- An application release (image tag) and a chart release (chart version) are independent and promoted separately.
- Breaking changes to values need a major version, and each environment opts in by changing its pin.
- The schema is strict, so adding a value means updating `values.schema.json` in the same PR.
