output "id" {
  description = "Composite ID of the cluster, in `{region}/{uuid}` form. This is what the pool and ACL modules expect."
  value       = one(scaleway_k8s_cluster.this[*].id)
}

output "uuid" {
  description = "Bare UUID of the cluster, for APIs and CLI commands that reject the composite form."
  value       = one([for id in scaleway_k8s_cluster.this[*].id : split("/", id)[1]])
}

output "name" {
  description = "Cluster name."
  value       = one(scaleway_k8s_cluster.this[*].name)
}

output "apiserver_url" {
  description = <<-EOT
    API server endpoint.

    Always public: Scaleway does not support a control plane without a public IP.
    Restrict access with an ACL rather than by network placement.
  EOT
  value       = one(scaleway_k8s_cluster.this[*].apiserver_url)
}

output "kubernetes_version" {
  description = "Kubernetes version currently reported by the cluster, which is the resolved patch level when auto-upgrade is enabled."
  value       = one(scaleway_k8s_cluster.this[*].version)
}

output "wildcard_dns" {
  description = "Scaleway-managed wildcard DNS suffix for the cluster."
  value       = one(scaleway_k8s_cluster.this[*].wildcard_dns)
}

output "status" {
  description = "Cluster status reported by Scaleway."
  value       = one(scaleway_k8s_cluster.this[*].status)
}

output "upgrade_available" {
  description = "Whether Scaleway offers a newer version for this cluster."
  value       = one(scaleway_k8s_cluster.this[*].upgrade_available)
}

output "kubeconfig" {
  description = "Full kubeconfig for the cluster. Sensitive: it carries a cluster-admin credential."
  value       = one(scaleway_k8s_cluster.this[*].kubeconfig)
  sensitive   = true
}

output "kubeconfig_host" {
  description = "API server host from the generated kubeconfig, for wiring the kubernetes or helm providers."
  value       = try(one(scaleway_k8s_cluster.this[*].kubeconfig)[0].host, null)
  sensitive   = true
}

output "kubeconfig_token" {
  description = "Bearer token from the generated kubeconfig."
  value       = try(one(scaleway_k8s_cluster.this[*].kubeconfig)[0].token, null)
  sensitive   = true
}

output "kubeconfig_cluster_ca_certificate" {
  description = "Cluster CA certificate from the generated kubeconfig."
  value       = try(one(scaleway_k8s_cluster.this[*].kubeconfig)[0].cluster_ca_certificate, null)
  sensitive   = true
}
