
variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "hello-world-eks"
}

variable "region" {
  description = "AWS deployment region"
  type        = string
  default     = "us-east-2"
}

variable "node_instance_type" {
  description = "EC2 instance type for EKS worker nodes"
  type        = string
  default     = "t3.small"
}

variable "min_nodes" {
  description = "Minimum number of worker nodes"
  type        = number
  default     = 1
}

variable "max_nodes" {
  description = "Maximum number of worker nodes"
  type        = number
  default     = 4
}
