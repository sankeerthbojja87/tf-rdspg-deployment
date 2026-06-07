env                 = "prod"
db_identifier       = "srb-prod-postgres14"
instance_class      = "db.t4g.micro"
allocated_storage   = 20
multi_az            = false
deletion_protection = true
skip_final_snapshot = false

# Production-style declarative mode.
manage_master_user_password = true
