variable "bucket" {
  description = "Globally unique S3 bucket name for Terraform state."
  type        = string

  validation {
    condition     = length(var.bucket) >= 3 && length(var.bucket) <= 63
    error_message = "The S3 bucket name must be between 3 and 63 characters."
  }
}

variable "region" {
  description = "AWS Region where the state bucket is created."
  type        = string
  default     = "ap-south-1"
}
