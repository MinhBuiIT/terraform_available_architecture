data "aws_availability_zones" "this" {
  provider = aws.primary
  state    = "available"
  filter {
    name   = "zone-type"
    values = ["availability-zone"]
  }
}

locals {
  AZs = slice(data.aws_availability_zones.this.names, 0, 2)
}

module "vpc" {
  source          = "./modules/vpc"
  available_zones = local.AZs
  tag             = local.common_tags
  cidr_vpc        = var.vpc
  region          = var.region
  name_prefix     = local.name_prefix
  public_subnets  = var.public_subnets
  private_subnets = var.private_subnets

}

module "lb" {
  source         = "./modules/lb"
  vpc_id         = module.vpc.vpc_id
  public_subnets = module.vpc.public_subnet_ids
  name_prefix    = local.name_prefix
  tag            = local.common_tags
  environment    = var.environment
}



module "asg" {
  source               = "./modules/asg"
  tag                  = local.common_tags
  vpc_id               = module.vpc.vpc_id
  lb_security_group_id = module.lb.lb_security_group_id.id
  name_prefix          = local.name_prefix
  target_group_arn     = module.lb.lb_target_group.arn
  private_subnet_ids   = module.vpc.private_subnet_ids
}
