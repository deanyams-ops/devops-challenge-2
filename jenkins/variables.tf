variable "allowed_ip" {
  description = "Public IP allowed to access Jenkins"
  type        = string
  default     = "73.134.55.208/32"
}

variable "instance_type" {
  description = "Jenkins EC2 instance type"
  type        = string
  default     = "t3.medium"
}
