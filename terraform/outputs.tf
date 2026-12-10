
output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint"
  value       = module.eks.cluster_endpoint
}

output "cluster_region" {
  description = "AWS region"
  value       = var.region
}

output "worker_node_group" {
  description = "EKS managed worker node group"
  value       = keys(module.eks.eks_managed_node_groups)
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}
