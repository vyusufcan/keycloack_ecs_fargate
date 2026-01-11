# DB password in SSM
resource "aws_ssm_parameter" "db_password" {
  name  = "/${var.name}/db/password"
  type  = "SecureString"
  value = var.db_password
  lifecycle { ignore_changes = [value] }
}

resource "aws_db_subnet_group" "aurora" {
  name       = "${var.name}-aurora-subnets"
  subnet_ids = [for s in aws_subnet.private : s.id]
}

resource "aws_security_group" "aurora" {
  name   = "${var.name}-aurora-sg"
  vpc_id = aws_vpc.this.id

  ingress {
    description     = "Postgres from ECS"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_rds_cluster" "keycloak" {
  cluster_identifier = "${var.name}-aurora"
  engine             = var.engine

  # pick a supported version for your region; adjust if needed
  engine_version = var.engine_version

  database_name   = var.database_name
  master_username = var.master_username
  master_password = aws_ssm_parameter.db_password.value

  db_subnet_group_name   = aws_db_subnet_group.aurora.name
  vpc_security_group_ids = [aws_security_group.aurora.id]

  storage_encrypted        = true
  backup_retention_period  = var.backup_retention_period
  preferred_backup_window  = "03:00-04:00"
  skip_final_snapshot      = true

  serverlessv2_scaling_configuration {
    min_capacity = var.serverlessv2_scaling_configuration.min_capacity
    max_capacity = var.serverlessv2_scaling_configuration.max_capacity
  }
}

# Writer instance (Serverless v2 uses db.serverless)
resource "aws_rds_cluster_instance" "writer" {
  identifier         = "${var.name}-aurora-writer"
  cluster_identifier = aws_rds_cluster.keycloak.id
  engine             = aws_rds_cluster.keycloak.engine
  engine_version     = aws_rds_cluster.keycloak.engine_version
  instance_class     = "db.serverless"
  publicly_accessible = false
}

# Optional reader instance (recommended for HA)
resource "aws_rds_cluster_instance" "reader" {
  identifier         = "${var.name}-aurora-reader"
  cluster_identifier = aws_rds_cluster.keycloak.id
  engine             = aws_rds_cluster.keycloak.engine
  engine_version     = aws_rds_cluster.keycloak.engine_version
  instance_class     = "db.serverless"
  publicly_accessible = false
}
