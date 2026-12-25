# One PostgreSQL per cell = data blast radius of one cell.
resource "aws_db_subnet_group" "orders" {
  name       = "orders-db-${var.cell_name}"
  subnet_ids = module.vpc.private_subnets
}

resource "aws_security_group" "db" {
  name        = "orders-db-${var.cell_name}"
  description = "PostgreSQL from EKS only"
  vpc_id      = module.vpc.vpc_id
}

# Auto Mode nodes (and therefore pods) use the EKS-created cluster primary SG.
resource "aws_vpc_security_group_ingress_rule" "db_from_eks" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = module.eks.cluster_primary_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "postgres from EKS cluster SG"
}

resource "aws_db_instance" "orders" {
  identifier     = "orders-db-${var.cell_name}"
  engine         = "postgres"
  engine_version = "16" # major only: RDS picks the latest 16.x minor
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name = "orders"
  # LAB SHORTCUT: the app connects as the master user. Prod: a dedicated
  # least-privilege DB user (or IAM DB auth) for orders-api.
  username = "postgres"

  # Default: RDS generates the password and stores/rotates it in Secrets
  # Manager. O2 "replica" mode switches to a Terraform-owned secret (below).
  manage_master_user_password = var.db_self_managed_password ? null : true
  password                    = var.db_self_managed_password ? random_password.db[0].result : null

  db_subnet_group_name   = aws_db_subnet_group.orders.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = false # lab; prod = Aurora Global / Multi-AZ

  backup_retention_period = 7 # also required for the O2 cross-region replica

  # Lab teardown settings.
  skip_final_snapshot = true
  deletion_protection = false
  apply_immediately   = true
}

# --- Self-managed password (only when db_self_managed_password = true) ------
resource "random_password" "db" {
  count   = var.db_self_managed_password ? 1 : 0
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "db" {
  count                   = var.db_self_managed_password ? 1 : 0
  name                    = "shopfast-lab/orders-db-${var.cell_name}"
  recovery_window_in_days = 0 # lab: allow immediate re-create
}

# Same shape the app expects from the RDS-managed secret: {"username","password"}.
resource "aws_secretsmanager_secret_version" "db" {
  count     = var.db_self_managed_password ? 1 : 0
  secret_id = aws_secretsmanager_secret.db[0].id
  secret_string = jsonencode({
    username = "postgres"
    password = random_password.db[0].result
  })
}

locals {
  db_secret_arn = (var.db_self_managed_password
    ? aws_secretsmanager_secret.db[0].arn
  : aws_db_instance.orders.master_user_secret[0].secret_arn)
}
