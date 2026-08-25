variable "create" {
  type        = bool
  description = "Whether to create any resources."
  default     = true
}

variable "name" {
  type        = string
  description = "Cluster name."
}

variable "kubernetes_version" {
  type        = string
  description = <<-EOT
    Kubernetes version.

    Deliberately has no default. Every stale Scaleway module in the wild pins a
    default that has since gone end-of-life, and silently inheriting a dead version
    is worse than being asked.

    When `auto_upgrade.enable` is true this MUST be minor-only, e.g. `"1.36"`; the
    API rejects a patch pin with `only minor version x.y can be used with auto
    upgrade enabled`, because auto-upgrade owns the patch level. With auto-upgrade
    disabled a full `"1.36.4"` is required instead. The module enforces both
    directions at plan time.
  EOT
}

variable "description" {
  type        = string
  description = "Cluster description."
  default     = null
}

variable "type" {
  type        = string
  description = <<-EOT
    Control plane offer.

    `kapsule` is free but caps etcd at 55 MB and carries no SLA. Dedicated tiers
    raise that to 200 MB and add an HA API server, audit logs and a 99.5% SLA, but
    carry a 30-day commitment, and the Organization quota permits only one dedicated
    control plane until identity validation is completed.

    Prefix with `multicloud` for Kosmos clusters, which accept external nodes but
    cannot use Private Networks.
  EOT
  default     = "kapsule"
}

variable "cni" {
  type        = string
  description = "CNI plugin. Cilium is Scaleway's default."
  default     = "cilium"

  validation {
    condition     = contains(["cilium", "cilium_native", "calico", "kilo", "none"], var.cni)
    error_message = "cni must be one of: cilium, cilium_native, calico, kilo, none. Note that weave and flannel still appear in some tooling enums but are no longer offered by any supported Kubernetes version."
  }
}

variable "region" {
  type        = string
  description = "Scaleway region. Defaults to the provider's region when null."
  default     = null
}

variable "project_id" {
  type        = string
  description = "Scaleway Project ID. Defaults to the provider's project when null."
  default     = null
}

variable "private_network_id" {
  type        = string
  description = <<-EOT
    Private network to attach the cluster to. Scaleway creates one automatically when
    null, assigning it a /22.

    IMMUTABLE: changing it replaces the entire cluster.
  EOT
  default     = null
}

variable "pod_cidr" {
  type        = string
  description = "CIDR for pod addresses. Must not overlap the private network or the service CIDR. IMMUTABLE."
  default     = null

  validation {
    condition     = var.pod_cidr == null ? true : can(cidrhost(var.pod_cidr, 0))
    error_message = "pod_cidr must be a valid IPv4 CIDR."
  }
}

variable "service_cidr" {
  type        = string
  description = "CIDR for ClusterIP services. Must not overlap the private network or the pod CIDR. IMMUTABLE."
  default     = null

  validation {
    condition     = var.service_cidr == null ? true : can(cidrhost(var.service_cidr, 0))
    error_message = "service_cidr must be a valid IPv4 CIDR."
  }
}

variable "service_dns_ip" {
  type        = string
  description = "Address of the cluster DNS service. Must sit inside `service_cidr`. IMMUTABLE."
  default     = null
}

variable "delete_additional_resources" {
  type        = bool
  description = <<-EOT
    On cluster deletion, also delete resources the cluster created out-of-band:
    Load Balancers, and the Block Storage volumes backing PersistentVolumes.

    Defaults to false so a destroy cannot silently take persistent data with it. The
    cost of false is orphaned resources that must be cleaned up by hand.
  EOT
  default     = false
}

variable "auto_upgrade" {
  type = object({
    enable                        = optional(bool, true)
    maintenance_window_day        = optional(string, "sunday")
    maintenance_window_start_hour = optional(number, 3)
  })
  description = "Patch-level auto-upgrade window. Does not cross minor versions; the minor must still be bumped deliberately."
  default     = {}

  validation {
    condition = contains(
      ["any", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"],
      coalesce(var.auto_upgrade.maintenance_window_day, "sunday")
    )
    error_message = "maintenance_window_day must be `any` or a lowercase weekday name."
  }

  validation {
    condition     = coalesce(var.auto_upgrade.maintenance_window_start_hour, 3) >= 0 && coalesce(var.auto_upgrade.maintenance_window_start_hour, 3) <= 23
    error_message = "maintenance_window_start_hour must be between 0 and 23."
  }
}

variable "autoscaler" {
  type = object({
    disable_scale_down               = optional(bool)
    scale_down_delay_after_add       = optional(string)
    scale_down_unneeded_time         = optional(string)
    scale_down_utilization_threshold = optional(number)
    estimator                        = optional(string)
    expander                         = optional(string)
    expendable_pods_priority_cutoff  = optional(number)
    balance_similar_node_groups      = optional(bool)
    ignore_daemonsets_utilization    = optional(bool)
    max_graceful_termination_sec     = optional(number)
    skip_nodes_with_local_storage    = optional(bool)
  })
  description = <<-EOT
    Cluster autoscaler tuning. Any field left null keeps Scaleway's default.

    `expander` accepts `random`, `most_pods`, `least_waste`, `priority` or `price`.
    `price` makes scale-up prefer the cheapest node group that fits the pending pods,
    which matters on Scaleway because there is no spot market to lean on.
  EOT
  default     = {}

  validation {
    condition = var.autoscaler.expander == null ? true : contains(
      ["random", "most_pods", "least_waste", "priority", "price"], var.autoscaler.expander
    )
    error_message = "autoscaler.expander must be one of: random, most_pods, least_waste, priority, price."
  }
}

variable "open_id_connect" {
  type = object({
    issuer_url      = string
    client_id       = string
    username_claim  = optional(string)
    username_prefix = optional(string)
    groups_claim    = optional(list(string))
    groups_prefix   = optional(string)
    required_claim  = optional(list(string))
  })
  description = "Configure the API server to trust an external OIDC provider for user authentication. Unrelated to authenticating against the Scaleway API, which has no OIDC support."
  default     = null
}

variable "admission_plugins" {
  type        = list(string)
  description = "Additional Kubernetes admission plugins to enable."
  default     = []
}

variable "feature_gates" {
  type        = list(string)
  description = "Kubernetes feature gates to enable, for example `HPAScaleToZero`."
  default     = []
}

variable "apiserver_cert_sans" {
  type        = list(string)
  description = "Additional Subject Alternative Names on the API server certificate."
  default     = []
}

variable "upgrade_pools" {
  type        = bool
  description = "Upgrade node pools alongside the control plane when the cluster version changes."
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the cluster. Rendered as `key=value` strings, since Scaleway tags are a list rather than a map."
  default     = {}
}

variable "timeouts" {
  type = object({
    create = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  description = "Custom operation timeouts. Cluster creation typically takes around three minutes."
  default     = {}
}
