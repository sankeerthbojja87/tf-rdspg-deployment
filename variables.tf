variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "env" {
  type = string
}

variable "db_identifier" {
  type = string
}

variable "db_name" {
  type    = string
  default = "appdb"
}

variable "db_username" {
  type    = string
  default = "app_user"
}

variable "db_password" {
  type      = string
  sensitive = true
  default   = null
}

variable "manage_master_user_password" {
  type        = bool
  description = "When true, AWS generates and stores the master password in Secrets Manager. When false, pass db_password imperatively."
  default     = true
}

variable "instance_class" {
  type = string
}

variable "allocated_storage" {
  type = number
}

variable "multi_az" {
  type = bool
}

variable "deletion_protection" {
  type = bool
}

variable "skip_final_snapshot" {
  type = bool
}

variable "enable_bastion" {
  type        = bool
  description = "Create a temporary public EC2 bastion for connecting to the private RDS instance."
  default     = false
}

variable "bastion_allowed_cidr" {
  type        = string
  description = "Your public IP CIDR allowed to SSH to the bastion, for example 1.2.3.4/32."
  default     = null
}

variable "bastion_key_name" {
  type        = string
  description = "Existing EC2 key pair name for SSH access to the bastion."
  default     = null
}
