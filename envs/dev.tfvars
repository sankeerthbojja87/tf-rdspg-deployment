env                 = "dev"
db_identifier       = "srb-dev-postgres14"
instance_class      = "db.t4g.micro"
allocated_storage   = 20
multi_az            = false
deletion_protection = false
skip_final_snapshot = true

# Declarative mode: AWS generates the DB master password and stores it in Secrets Manager.
manage_master_user_password = true
