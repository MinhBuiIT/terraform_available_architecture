variable "cidr_vpc" {
  type        = string
  description = "Cidr VPC"
}

variable "region" {
  type        = string
  description = "Region VPC"
}

variable "tag" {
  type = object({
    Environment = string
    Project     = string
    ManagedBy   = string
  })
}

variable "name_prefix" {
  type        = string
  description = "prefix project name"
}

variable "public_subnets" {
  type    = list(string)
  default = []
}

variable "private_subnets" {
  type    = list(string)
  default = []
}

variable "available_zones" {
  type    = list(string)
  default = []
}
