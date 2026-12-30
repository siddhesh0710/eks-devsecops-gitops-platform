variable "aws_region" {
  description = "AWS Region for the dev environment."
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Short lowercase resource prefix."
  type        = string
  default     = "eks-devsecops"
}

variable "cluster_version" {
  description = "EKS Kubernetes version; check regional availability before apply."
  type        = string
  default     = "1.37"
}

variable "vpc_cidr" {
  type    = string
  default = "10.40.0.0/16"
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.40.0.0/20", "10.40.16.0/20"]
}

variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.40.128.0/20", "10.40.144.0/20"]
}

variable "public_access_cidrs" {
  description = "Restrict EKS public API access to your public IP/CIDR, normally a /32."
  type        = list(string)
  validation {
    condition     = length(var.public_access_cidrs) > 0 && !contains(var.public_access_cidrs, "0.0.0.0/0")
    error_message = "Set at least one restricted CIDR; do not expose the EKS API to 0.0.0.0/0."
  }
}

variable "node_instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "node_min_size" {
  type    = number
  default = 1
}

variable "node_max_size" {
  type    = number
  default = 2
}

variable "node_disk_size" {
  type    = number
  default = 30
}
