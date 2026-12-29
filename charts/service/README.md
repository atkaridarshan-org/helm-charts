# service chart

Deploys one stateless HTTP service the way the platform expects. One release per service: `bookstore-frontend` and `bookstore-backend` are two releases of this chart, each with its own values.

## What it renders

| Object | When | Notes |
|---|---|---|
| Deployment | unless `canary.enabled` | Rolling update with no unavailable pods, old pods keep serving for 20 seconds after they are told to stop, non-root, seccomp `RuntimeDefault`, all capabilities dropped, no service account token mounted |
| Rollout | `canary.enabled`, instead of the Deployment | A new version first gets a quarter of the pods, and continues only if its request logs look healthy |
| Service | always | ClusterIP, port `service.port` to the container's `http` port |
| ServiceAccount | `serviceAccount.create` (default) | Annotate it for IRSA: `eks.amazonaws.com/role-arn` |
| HTTPRoute | `route.enabled` | Attaches to a shared Gateway owned by the platform |
| HorizontalPodAutoscaler | `autoscaling.enabled` | CPU-based; replaces `replicas` |
| PodDisruptionBudget | `podDisruptionBudget.enabled` | Use with 2 or more replicas |

Every object is named after the release (or `nameOverride`) and carries:

- `app.kubernetes.io/name`, `instance`, `version` (the image tag), `managed-by`, and `part-of` when `partOf` is set
- `backstage.io/kubernetes-id: <name>`, which Backstage uses to show the service's pods, so the release name should equal the service's catalog name

## Values

Only `image.repository` and `image.tag` are required. `values.schema.json` rejects unknown keys, the `latest` tag, `runAsNonRoot: false`, a missing memory limit, and an enabled route without a gateway.

| Value | Default | Meaning |
|---|---|---|
| `image.repository` | required | e.g. `<registry>/<platform>/bookstore-backend` |
| `image.tag` | required | e.g. `1.2.3` or `main-3f2c1ab`; never `latest` |
| `image.pullPolicy` | `IfNotPresent` | |
| `imagePullSecrets` | `[]` | Names of registry credential Secrets in the release namespace, needed for private images |
| `nameOverride` | release name | Name of every object |
| `partOf` | empty | Project name, e.g. `bookstore` |
| `replicas` | `1` | Ignored when autoscaling is on |
| `canary.enabled` | `false` | Needs Argo Rollouts and the checks in `platform-gitops`; see [Canary releases](#canary-releases) |
| `canary.testTrafficUrl` | empty | Public `https` address of a read-only page, requested during the check where users are few |
| `containerPort` | `8080` | Port the app listens on, exposed as `http` |
| `service.port` | `80` | Port other pods and the route use |
| `env` | `{}` | `NAME: value` pairs |
| `envFrom` | `[]` | Whole ConfigMaps or Secrets, e.g. a Secret with credentials |
| `resources` | 50m / 64Mi requests, 128Mi memory limit | Requests for CPU and memory and a memory limit are required |
| `livenessProbe` | `GET /healthz` on `http` | Should not depend on databases |
| `readinessProbe` | `GET /healthz` on `http` | May check dependencies |
| `podSecurityContext` | `runAsNonRoot: true`, seccomp `RuntimeDefault` | `runAsNonRoot` must stay true |
| `securityContext` | no privilege escalation, drop all capabilities | |
| `serviceAccount.create` | `true` | |
| `serviceAccount.annotations` | `{}` | |
| `serviceAccount.automountToken` | `false` | Only for services that call the Kubernetes API; IRSA does not need it |
| `podAnnotations` | `{}` | |
| `route.enabled` | `false` | A service with a route must answer `GET /healthz` with 200, whatever its probes use: the load balancer checks that path |
| `route.gateway.name`, `route.gateway.namespace` | empty | Required when the route is on |
| `route.hostnames` | `[]` | Empty means any host on the Gateway |
| `route.pathPrefix` | `/` | |
| `autoscaling.enabled` | `false` | |
| `autoscaling.minReplicas`, `maxReplicas` | `2`, `5` | |
| `autoscaling.targetCPUUtilizationPercentage` | `70` | |
| `podDisruptionBudget.enabled` | `false` | |
| `podDisruptionBudget.maxUnavailable` | `1` | |

## Example: bookstore-backend

```yaml
partOf: bookstore
image:
  repository: 123456789012.dkr.ecr.eu-west-1.amazonaws.com/platform/bookstore-backend
  tag: 1.2.3
containerPort: 8000
service:
  port: 8000
envFrom:
  - secretRef:
      name: bookstore-backend-db   # holds mongoDBURL
route:
  enabled: true
  gateway:
    name: platform-gateway
    namespace: gateway
  pathPrefix: /api
```

## Canary releases

```yaml
replicas: 4
canary:
  enabled: true
  testTrafficUrl: https://bookstore.example.com/api/books
```

A new version first replaces one of the 4 pods. The checks `release-health` and `test-traffic` then look at its requests for a few minutes. If they pass, it replaces the other pods; if not, the old version comes back by itself. The checks are `ClusterAnalysisTemplate`s owned by the platform, so the cluster must have them, and the service must log its requests in the org's [format](https://github.com/atkaridarshan-org/.github/blob/main/docs/logging.md).

The first pod's share is one divided by `replicas`, and half with a single replica. Turning the canary on or off for a running service replaces its Deployment with a Rollout, or the other way round. With plain Helm that causes a short outage. In `platform-gitops`, Argo CD removes the old one only once the new one is healthy.

## Not covered

Stateful workloads (databases) are out of scope: they need storage, backups and their own upgrade procedure, and are deployed separately.
