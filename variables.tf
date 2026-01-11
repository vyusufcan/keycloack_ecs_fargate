variable "aws_region" { type = string }


variable "name" {
  type    = string
  default = "keycloak"
}

variable "vpc_cidr" {
  type    = string
  default = "10.40.0.0/16"
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.40.0.0/24", "10.40.1.0/24"]
}

variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.40.10.0/24", "10.40.11.0/24"]
}

variable "acm_certificate_arn" {
  type        = string
  description = "ACM cert in the same region as the ALB"
}

variable "db_password" {
  type = string
}

variable "engine" {
  type    = string
  
}

variable "engine_version" {
  type    = string
  
}

variable "serverlessv2_scaling_configuration" {
  type = object({
    min_capacity = number
    max_capacity = number
  })

}

variable "database_name" {
  type = string
  default = "keycloak"
}

variable "master_username" {
  type = string
}

variable "backup_retention_period" {
  type = number
  default = 7
}

variable "preferred_backup_window" {
  type = string
  default = "03:00-04:00"
}

variable "desired_count" {
  type = number
}

variable "keycloak_image" {
  type = string
}

variable "task_cpu" {
  type = number 
}

variable "task_memory" {
  type = number 
  
}

variable "domain_name" {
  type        = string
  description = "FQDN for Keycloak (must be covered by ACM cert). Example: sso.vyusufcan.cloud"
}

variable "kc_bootstrap_admin_username" {
  type        = string
  description = "Keycloak bootstrap admin username"
  
}

variable "kc_admin_password" {
  type        = string
  description = "Keycloak bootstrap admin password"
  
}
