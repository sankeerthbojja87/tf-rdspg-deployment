env                 = "dev"
db_identifier       = "srb-dev-postgres14"
instance_class      = "db.t4g.micro"
allocated_storage   = 20
multi_az            = false
deletion_protection = false
skip_final_snapshot = true

# Imperative mode: password is supplied from terminal as TF_VAR_db_password.
manage_master_user_password = false

# Temporary bastion for psql connectivity testing.
# Update bastion_allowed_cidr and bastion_key_name before enabling.
enable_bastion       = false
bastion_allowed_cidr = null
bastion_key_name     = null
