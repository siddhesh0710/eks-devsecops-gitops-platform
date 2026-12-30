variable "name" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "availability_zones" {
  type = list(string)
  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "At least two Availability Zones are required for the EKS cluster."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets; one per availability zone."
  type        = list(string)
  validation {
    condition     = length(var.public_subnet_cidrs) == length(var.availability_zones)
    error_message = "Provide exactly one public subnet CIDR for each Availability Zone."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets; one per availability zone."
  type        = list(string)
  validation {
    condition     = length(var.private_subnet_cidrs) == length(var.availability_zones)
    error_message = "Provide exactly one private subnet CIDR for each Availability Zone."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_nat_gateway" {
  description = "Create one NAT Gateway for private worker-node outbound access."
  type        = bool
  default     = true
}
