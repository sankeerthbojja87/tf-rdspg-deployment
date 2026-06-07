data "aws_availability_zones" "available" {}

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.50.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "rds-${var.env}-vpc"
    Env  = var.env
  }
}

resource "aws_subnet" "db_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.50.10.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "rds-${var.env}-db-a"
    Env  = var.env
  }
}

resource "aws_subnet" "db_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.50.20.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "rds-${var.env}-db-b"
    Env  = var.env
  }
}

resource "aws_subnet" "public_a" {
  count = var.enable_bastion ? 1 : 0

  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.50.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "rds-${var.env}-public-a"
    Env  = var.env
  }
}

resource "aws_internet_gateway" "main" {
  count = var.enable_bastion ? 1 : 0

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "rds-${var.env}-igw"
    Env  = var.env
  }
}

resource "aws_route_table" "public" {
  count = var.enable_bastion ? 1 : 0

  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main[0].id
  }

  tags = {
    Name = "rds-${var.env}-public-rt"
    Env  = var.env
  }
}

resource "aws_route_table_association" "public_a" {
  count = var.enable_bastion ? 1 : 0

  subnet_id      = aws_subnet.public_a[0].id
  route_table_id = aws_route_table.public[0].id
}

resource "aws_db_subnet_group" "postgres" {
  name       = "rds-${var.env}-postgres-subnet-group"
  subnet_ids = [aws_subnet.db_a.id, aws_subnet.db_b.id]

  tags = {
    Name = "rds-${var.env}-postgres-subnet-group"
    Env  = var.env
  }
}

resource "aws_security_group" "postgres" {
  name        = "rds-${var.env}-postgres-sg"
  description = "PostgreSQL access for ${var.env}"
  vpc_id      = aws_vpc.main.id

  # Cost-safe and secure default: no inbound access.
  # Later, add app/bastion security group access when you create an app host.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "rds-${var.env}-postgres-sg"
    Env  = var.env
  }
}

resource "aws_security_group" "bastion" {
  count = var.enable_bastion ? 1 : 0

  name        = "rds-${var.env}-bastion-sg"
  description = "Temporary SSH access for ${var.env} bastion"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.bastion_allowed_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    precondition {
      condition     = var.bastion_allowed_cidr != null && var.bastion_key_name != null
      error_message = "bastion_allowed_cidr and bastion_key_name are required when enable_bastion is true."
    }
  }

  tags = {
    Name = "rds-${var.env}-bastion-sg"
    Env  = var.env
  }
}

resource "aws_security_group_rule" "postgres_from_bastion" {
  count = var.enable_bastion ? 1 : 0

  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.postgres.id
  source_security_group_id = aws_security_group.bastion[0].id
  description              = "Allow PostgreSQL from temporary bastion"
}

resource "aws_db_parameter_group" "postgres14" {
  name   = "rds-${var.env}-postgres14-params"
  family = "postgres14"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }

  tags = {
    Name = "rds-${var.env}-postgres14-params"
    Env  = var.env
  }
}

resource "aws_db_instance" "postgres_imperative" {
  count = var.manage_master_user_password ? 0 : 1

  identifier = var.db_identifier

  engine         = "postgres"
  engine_version = "14"
  instance_class = var.instance_class

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password
  port     = 5432

  allocated_storage = var.allocated_storage
  storage_type      = "gp2"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.postgres.name
  vpc_security_group_ids = [aws_security_group.postgres.id]
  parameter_group_name   = aws_db_parameter_group.postgres14.name

  publicly_accessible = false
  multi_az            = var.multi_az

  backup_retention_period = 1
  backup_window           = "07:00-08:00"
  maintenance_window      = "sun:08:00-sun:09:00"

  auto_minor_version_upgrade = true

  deletion_protection = var.deletion_protection
  skip_final_snapshot = var.skip_final_snapshot

  lifecycle {
    precondition {
      condition     = var.manage_master_user_password || var.db_password != null
      error_message = "db_password must be provided when manage_master_user_password is false."
    }
  }

  tags = {
    Name = var.db_identifier
    Env  = var.env
  }
}

resource "aws_db_instance" "postgres_managed" {
  count = var.manage_master_user_password ? 1 : 0

  identifier = var.db_identifier

  engine         = "postgres"
  engine_version = "14"
  instance_class = var.instance_class

  db_name  = var.db_name
  username = var.db_username
  port     = 5432

  manage_master_user_password = true

  allocated_storage = var.allocated_storage
  storage_type      = "gp2"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.postgres.name
  vpc_security_group_ids = [aws_security_group.postgres.id]
  parameter_group_name   = aws_db_parameter_group.postgres14.name

  publicly_accessible = false
  multi_az            = var.multi_az

  backup_retention_period = 1
  backup_window           = "07:00-08:00"
  maintenance_window      = "sun:08:00-sun:09:00"

  auto_minor_version_upgrade = true

  deletion_protection = var.deletion_protection
  skip_final_snapshot = var.skip_final_snapshot

  tags = {
    Name = var.db_identifier
    Env  = var.env
  }
}

resource "aws_instance" "bastion" {
  count = var.enable_bastion ? 1 : 0

  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = "t3.micro"
  key_name                    = var.bastion_key_name
  subnet_id                   = aws_subnet.public_a[0].id
  vpc_security_group_ids      = [aws_security_group.bastion[0].id]
  associate_public_ip_address = true

  tags = {
    Name = "rds-${var.env}-bastion"
    Env  = var.env
  }
}
