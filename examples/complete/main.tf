terraform {
  required_version = ">= 1.5.0"

  required_providers {
    scaleway = {
      source  = "scaleway/scaleway"
      version = ">= 2.81, < 3.0"
    }
  }
}

provider "scaleway" {
  region = "fr-par"
  zone   = "fr-par-1"
}

variable "private_network_id" {
  type        = string
  description = "Composite ID of an existing private network. Create one with mitis-cloud/vpc/scaleway."
  default     = null
}

module "cluster" {
  source = "../../"

  name               = "example"
  kubernetes_version = "1.36"
  type               = "kapsule"
  cni                = "cilium"

  private_network_id = var.private_network_id
  pod_cidr           = "10.32.0.0/14"
  service_cidr       = "10.36.0.0/16"
  service_dns_ip     = "10.36.0.10"

  delete_additional_resources = false
  feature_gates               = ["HPAScaleToZero"]

  auto_upgrade = {
    enable                        = true
    maintenance_window_day        = "sunday"
    maintenance_window_start_hour = 3
  }

  autoscaler = {
    expander                 = "price"
    scale_down_unneeded_time = "10m"
  }

  tags = {
    environment = "example"
  }
}

output "apiserver_url" {
  value = module.cluster.apiserver_url
}
