variable "name_prefix" {
  type        = string
  description = "prefix project name"
}

variable "public_subnets" {
  type    = list(string)
  default = []
}


variable "tag" {
  type = object({
    Environment = string
    Project     = string
    ManagedBy   = string
  })
}

variable "vpc_id" {
  type = string
}

variable "environment" {
  description = "Environment name (dev, staging, production)"
  type        = string
  default     = "dev"
}
