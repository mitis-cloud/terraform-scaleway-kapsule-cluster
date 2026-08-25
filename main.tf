locals {
  enabled = var.create

  tags = [for k, v in var.tags : "${k}=${v}"]

  auto_upgrade_enabled = coalesce(var.auto_upgrade.enable, true)

  version_is_minor = can(regex("^\\d+\\.\\d+$", var.kubernetes_version))
  version_is_patch = can(regex("^\\d+\\.\\d+\\.\\d+$", var.kubernetes_version))
}

resource "scaleway_k8s_cluster" "this" {
  count = local.enabled ? 1 : 0

  name        = var.name
  description = var.description
  type        = var.type
  version     = var.kubernetes_version
  cni         = var.cni
  region      = var.region
  project_id  = var.project_id

  private_network_id = var.private_network_id
  pod_cidr           = var.pod_cidr
  service_cidr       = var.service_cidr
  service_dns_ip     = var.service_dns_ip

  delete_additional_resources = var.delete_additional_resources
  admission_plugins           = var.admission_plugins
  feature_gates               = var.feature_gates
  apiserver_cert_sans         = var.apiserver_cert_sans
  upgrade_pools               = var.upgrade_pools

  tags = local.tags

  auto_upgrade {
    enable                        = local.auto_upgrade_enabled
    maintenance_window_day        = coalesce(var.auto_upgrade.maintenance_window_day, "sunday")
    maintenance_window_start_hour = coalesce(var.auto_upgrade.maintenance_window_start_hour, 3)
  }

  autoscaler_config {
    disable_scale_down               = var.autoscaler.disable_scale_down
    scale_down_delay_after_add       = var.autoscaler.scale_down_delay_after_add
    scale_down_unneeded_time         = var.autoscaler.scale_down_unneeded_time
    scale_down_utilization_threshold = var.autoscaler.scale_down_utilization_threshold
    estimator                        = var.autoscaler.estimator
    expander                         = var.autoscaler.expander
    expendable_pods_priority_cutoff  = var.autoscaler.expendable_pods_priority_cutoff
    balance_similar_node_groups      = var.autoscaler.balance_similar_node_groups
    ignore_daemonsets_utilization    = var.autoscaler.ignore_daemonsets_utilization
    max_graceful_termination_sec     = var.autoscaler.max_graceful_termination_sec
    skip_nodes_with_local_storage    = var.autoscaler.skip_nodes_with_local_storage
  }

  dynamic "open_id_connect_config" {
    for_each = var.open_id_connect == null ? [] : [var.open_id_connect]
    content {
      issuer_url      = open_id_connect_config.value.issuer_url
      client_id       = open_id_connect_config.value.client_id
      username_claim  = open_id_connect_config.value.username_claim
      username_prefix = open_id_connect_config.value.username_prefix
      groups_claim    = open_id_connect_config.value.groups_claim
      groups_prefix   = open_id_connect_config.value.groups_prefix
      required_claim  = open_id_connect_config.value.required_claim
    }
  }

  dynamic "timeouts" {
    for_each = length([for v in values(var.timeouts) : v if v != null]) > 0 ? [var.timeouts] : []
    content {
      create = timeouts.value.create
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }

  lifecycle {
    precondition {
      condition     = local.auto_upgrade_enabled ? local.version_is_minor : local.version_is_patch
      error_message = "With auto_upgrade enabled, kubernetes_version must be minor-only (e.g. \"1.36\") because auto-upgrade owns the patch level. With auto_upgrade disabled it must be a full patch version (e.g. \"1.36.4\")."
    }

    precondition {
      condition     = var.service_dns_ip == null || var.service_cidr == null ? true : cidrhost(var.service_cidr, 0) != null && can(cidrnetmask(var.service_cidr))
      error_message = "service_cidr must be a valid CIDR when service_dns_ip is set."
    }
  }
}
