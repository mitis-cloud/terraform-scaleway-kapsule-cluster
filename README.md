<a href="https://mitis.dev/en/open-source/#terraform">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/banner-dark.png">
    <img src="docs/assets/banner-light.png" width="100%" alt="mitis — Kapsule cluster.">
  </picture>
</a>

# terraform-scaleway-kapsule-cluster

Creates a Scaleway Kubernetes Kapsule cluster.

There is no maintained Kapsule module in the Scaleway ecosystem. The most-used one
defaults `kubernetes_version` to a release that went end-of-life years ago, and its CNI
validation rejects valid plugins while accepting ones no supported version offers. This
module exists to be the boring, correct alternative.

Pair it with
[`terraform-scaleway-kapsule-pool`](https://github.com/mitis-cloud/terraform-scaleway-kapsule-pool)
for node pools and
[`terraform-scaleway-kapsule-acl`](https://github.com/mitis-cloud/terraform-scaleway-kapsule-acl)
to restrict the API server.

## Usage

```hcl
module "cluster" {
  source  = "mitis-cloud/kapsule-cluster/scaleway"
  version = "~> 1.0"

  name               = "platform"
  kubernetes_version = "1.36"
  type               = "kapsule-dedicated-4"

  private_network_id = module.vpc.private_network_ids["main"]
  pod_cidr           = "10.32.0.0/14"
  service_cidr       = "10.36.0.0/16"
  service_dns_ip     = "10.36.0.10"

  autoscaler = {
    expander = "price"
  }

  tags = {
    environment = "production"
  }
}
```

## Scaleway behaviour worth knowing

**`auto_upgrade` forces a minor-only version pin.** With auto-upgrade enabled the API
rejects a patch pin:

```
only minor version x.y can be used with auto upgrade enabled
```

Auto-upgrade owns the patch level, so you give it `"1.36"`. With auto-upgrade disabled
you must give a full `"1.36.4"` instead. The module enforces both directions at plan
time rather than letting you discover it at apply.

**`kubernetes_version` has no default, on purpose.** Scaleway supports each minor for 14
months and force-upgrades unsupported clusters within 30 days. A module default is a
liability here, so this one asks.

**The API server is always public.** Scaleway does not support a control plane without a
public IP. Network placement gives you nothing; restrict access with an ACL. Note also
that control-plane reachability depends on a Load Balancer in the region's *primary*
zone — that holds even for HA dedicated control planes, so a primary-zone outage takes
the control plane down regardless of how many zones your nodes span.

**Four settings are immutable.** `private_network_id`, `pod_cidr`, `service_cidr` and
`service_dns_ip` all force replacement of the entire cluster. Get them right on the
first apply.

**`delete_additional_resources` defaults to false.** True lets a cluster deletion also
remove the Load Balancers and Block Storage volumes it created — including the volumes
backing your PersistentVolumes. The default is the safe one; it trades orphaned
resources for not losing data to a `terraform destroy`.

**Free control planes cap etcd at 55 MB.** That is small once Argo CD Applications and
similar custom resources accumulate. Dedicated tiers raise it to 200 MB but carry a
30-day commitment, and the Organization quota permits only one dedicated control plane
until identity validation is completed.

## Examples

- [complete](examples/complete) — private-network cluster with autoscaler tuning.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5.0 |
| scaleway | >= 2.81, < 3.0 |

## Providers

| Name | Version |
|------|---------|
| scaleway | >= 2.81, < 3.0 |

## Resources

| Name | Type |
|------|------|
| [scaleway_k8s_cluster.this](https://registry.terraform.io/providers/scaleway/scaleway/latest/docs/resources/k8s_cluster) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| kubernetes\_version | Kubernetes version.<br/><br/>Deliberately has no default. Every stale Scaleway module in the wild pins a<br/>default that has since gone end-of-life, and silently inheriting a dead version<br/>is worse than being asked.<br/><br/>When `auto_upgrade.enable` is true this MUST be minor-only, e.g. `"1.36"`; the<br/>API rejects a patch pin with `only minor version x.y can be used with auto<br/>upgrade enabled`, because auto-upgrade owns the patch level. With auto-upgrade<br/>disabled a full `"1.36.4"` is required instead. The module enforces both<br/>directions at plan time. | `string` | n/a | yes |
| name | Cluster name. | `string` | n/a | yes |
| admission\_plugins | Additional Kubernetes admission plugins to enable. | `list(string)` | `[]` | no |
| apiserver\_cert\_sans | Additional Subject Alternative Names on the API server certificate. | `list(string)` | `[]` | no |
| auto\_upgrade | Patch-level auto-upgrade window. Does not cross minor versions; the minor must still be bumped deliberately. | <pre>object({<br/>    enable                        = optional(bool, true)<br/>    maintenance_window_day        = optional(string, "sunday")<br/>    maintenance_window_start_hour = optional(number, 3)<br/>  })</pre> | `{}` | no |
| autoscaler | Cluster autoscaler tuning. Any field left null keeps Scaleway's default.<br/><br/>`expander` accepts `random`, `most_pods`, `least_waste`, `priority` or `price`.<br/>`price` makes scale-up prefer the cheapest node group that fits the pending pods,<br/>which matters on Scaleway because there is no spot market to lean on. | <pre>object({<br/>    disable_scale_down               = optional(bool)<br/>    scale_down_delay_after_add       = optional(string)<br/>    scale_down_unneeded_time         = optional(string)<br/>    scale_down_utilization_threshold = optional(number)<br/>    estimator                        = optional(string)<br/>    expander                         = optional(string)<br/>    expendable_pods_priority_cutoff  = optional(number)<br/>    balance_similar_node_groups      = optional(bool)<br/>    ignore_daemonsets_utilization    = optional(bool)<br/>    max_graceful_termination_sec     = optional(number)<br/>    skip_nodes_with_local_storage    = optional(bool)<br/>  })</pre> | `{}` | no |
| cni | CNI plugin. Cilium is Scaleway's default. | `string` | `"cilium"` | no |
| create | Whether to create any resources. | `bool` | `true` | no |
| delete\_additional\_resources | On cluster deletion, also delete resources the cluster created out-of-band:<br/>Load Balancers, and the Block Storage volumes backing PersistentVolumes.<br/><br/>Defaults to false so a destroy cannot silently take persistent data with it. The<br/>cost of false is orphaned resources that must be cleaned up by hand. | `bool` | `false` | no |
| description | Cluster description. | `string` | `null` | no |
| feature\_gates | Kubernetes feature gates to enable, for example `HPAScaleToZero`. | `list(string)` | `[]` | no |
| open\_id\_connect | Configure the API server to trust an external OIDC provider for user authentication. Unrelated to authenticating against the Scaleway API, which has no OIDC support. | <pre>object({<br/>    issuer_url      = string<br/>    client_id       = string<br/>    username_claim  = optional(string)<br/>    username_prefix = optional(string)<br/>    groups_claim    = optional(list(string))<br/>    groups_prefix   = optional(string)<br/>    required_claim  = optional(list(string))<br/>  })</pre> | `null` | no |
| pod\_cidr | CIDR for pod addresses. Must not overlap the private network or the service CIDR. IMMUTABLE. | `string` | `null` | no |
| private\_network\_id | Private network to attach the cluster to. Scaleway creates one automatically when<br/>null, assigning it a /22.<br/><br/>IMMUTABLE: changing it replaces the entire cluster. | `string` | `null` | no |
| project\_id | Scaleway Project ID. Defaults to the provider's project when null. | `string` | `null` | no |
| region | Scaleway region. Defaults to the provider's region when null. | `string` | `null` | no |
| service\_cidr | CIDR for ClusterIP services. Must not overlap the private network or the pod CIDR. IMMUTABLE. | `string` | `null` | no |
| service\_dns\_ip | Address of the cluster DNS service. Must sit inside `service_cidr`. IMMUTABLE. | `string` | `null` | no |
| tags | Tags applied to the cluster. Rendered as `key=value` strings, since Scaleway tags are a list rather than a map. | `map(string)` | `{}` | no |
| timeouts | Custom operation timeouts. Cluster creation typically takes around three minutes. | <pre>object({<br/>    create = optional(string)<br/>    update = optional(string)<br/>    delete = optional(string)<br/>  })</pre> | `{}` | no |
| type | Control plane offer.<br/><br/>`kapsule` is free but caps etcd at 55 MB and carries no SLA. Dedicated tiers<br/>raise that to 200 MB and add an HA API server, audit logs and a 99.5% SLA, but<br/>carry a 30-day commitment, and the Organization quota permits only one dedicated<br/>control plane until identity validation is completed.<br/><br/>Prefix with `multicloud` for Kosmos clusters, which accept external nodes but<br/>cannot use Private Networks. | `string` | `"kapsule"` | no |
| upgrade\_pools | Upgrade node pools alongside the control plane when the cluster version changes. | `bool` | `true` | no |

## Outputs

| Name | Description |
|------|-------------|
| apiserver\_url | API server endpoint.<br/><br/>Always public: Scaleway does not support a control plane without a public IP.<br/>Restrict access with an ACL rather than by network placement. |
| id | Composite ID of the cluster, in `{region}/{uuid}` form. This is what the pool and ACL modules expect. |
| kubeconfig | Full kubeconfig for the cluster. Sensitive: it carries a cluster-admin credential. |
| kubeconfig\_cluster\_ca\_certificate | Cluster CA certificate from the generated kubeconfig. |
| kubeconfig\_host | API server host from the generated kubeconfig, for wiring the kubernetes or helm providers. |
| kubeconfig\_token | Bearer token from the generated kubeconfig. |
| kubernetes\_version | Kubernetes version currently reported by the cluster, which is the resolved patch level when auto-upgrade is enabled. |
| name | Cluster name. |
| status | Cluster status reported by Scaleway. |
| upgrade\_available | Whether Scaleway offers a newer version for this cluster. |
| uuid | Bare UUID of the cluster, for APIs and CLI commands that reject the composite form. |
| wildcard\_dns | Scaleway-managed wildcard DNS suffix for the cluster. |
<!-- END_TF_DOCS -->

## License

Apache 2.0. See [LICENSE](LICENSE).
