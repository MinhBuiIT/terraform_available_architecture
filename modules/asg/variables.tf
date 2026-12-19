variable "ami_id" {
  description = "Custom AMI ID for EC2 instances (optional, defaults to latest Ubuntu 22.04 LTS)"
  type        = string
  default     = null
}

variable "tag" {
  description = "Common tags for resources"
  type        = map(string)
  default     = {}
}


variable "vpc_id" {
  type = string
}

variable "lb_security_group_id" {
  type = string
}

variable "name_prefix" {
  type        = string
  description = "prefix project name"
}

variable "max_asg" {
  type    = number
  default = 5
}

variable "min_asg" {
  type    = number
  default = 1
}

variable "desired_asg" {
  type    = number
  default = 2
}

variable "target_group_arn" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}
