resource "aws_cloudwatch_log_group" "keycloak" {
  name              = "/ecs/${var.name}"
  retention_in_days = 14
}

resource "aws_ecs_cluster" "this" {
  name = "${var.name}-cluster"
 
}

resource "aws_security_group" "ecs" {
  name   = "${var.name}-ecs-sg"
  vpc_id = aws_vpc.this.id

  ingress {
    description     = "App traffic from ALB"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }


  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "ecs_self_jgroups_7800" {
  type              = "ingress"
  description       = "Keycloak JGroups/Infinispan cluster 7800"
  from_port         = 7800
  to_port           = 7800
  protocol          = "tcp"

  security_group_id        = aws_security_group.ecs.id
  source_security_group_id = aws_security_group.ecs.id
}

resource "aws_security_group_rule" "ecs_self_jgroups_57800" {
  type              = "ingress"
  description       = "Keycloak JGroups/Infinispan cluster 57800"
  from_port         = 57800
  to_port           = 57800
  protocol          = "tcp"

  security_group_id        = aws_security_group.ecs.id
  source_security_group_id = aws_security_group.ecs.id
}
resource "aws_ssm_parameter" "kc_admin_password" {
  name  = "/${var.name}/admin/password"
  type  = "SecureString"
  value = var.kc_admin_password
  lifecycle { ignore_changes = [value] }
}

data "aws_iam_policy_document" "task_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "task_execution" {
  name               = "${var.name}-task-exec"
  assume_role_policy = data.aws_iam_policy_document.task_assume.json
}

resource "aws_iam_role_policy_attachment" "task_exec_managed" {
  role      = aws_iam_role.task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "task_ssm" {
  name = "${var.name}-ssm-read"
  role = aws_iam_role.task_execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = ["ssm:GetParameters", "ssm:GetParameter"]
      Resource = [
        aws_ssm_parameter.db_password.arn,
        aws_ssm_parameter.kc_admin_password.arn
      ]
    }]
  })
}

resource "aws_ecs_task_definition" "keycloak" {
  family                   = "${var.name}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = aws_iam_role.task_execution.arn

  container_definitions = jsonencode([{
    name      = "keycloak"
    image     = var.keycloak_image
    essential = true

    portMappings = [{ containerPort = 8080, hostPort = 8080, protocol = "tcp" }, { containerPort = 7800 , hostPort = 7800 , protocol = "tcp" }, { containerPort = 57800, hostPort = 57800, protocol = "tcp" } ]

    command = ["start"]


    environment = [
        { name = "KC_DB", value = "postgres" },
        { name = "KC_DB_URL", value = "jdbc:postgresql://keycloak-aurora.cluster-cloo22uuko9t.eu-west-1.rds.amazonaws.com:5432/keycloak" },
        { name = "KC_DB_USERNAME", value = "keycloak" },
        { name = "KC_HOSTNAME", value = "${var.domain_name}" },
        { name = "KC_BOOTSTRAP_ADMIN_USERNAME", value = "${var.kc_bootstrap_admin_username}" },
        { name = "KC_HTTP_ENABLED", value = "true" },

      ]

    secrets = [
      { name = "KC_DB_PASSWORD", valueFrom = aws_ssm_parameter.db_password.arn },
      { name = "KC_BOOTSTRAP_ADMIN_PASSWORD", valueFrom = aws_ssm_parameter.kc_admin_password.arn }
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.keycloak.name
        awslogs-region        = var.aws_region
        awslogs-stream-prefix = "keycloak"
      }
    }

   
  }])

   depends_on = [ aws_rds_cluster_instance.writer, aws_rds_cluster_instance.reader, aws_security_group.ecs ]
}

resource "aws_ecs_service" "keycloak" {
  name            = "${var.name}-svc"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.keycloak.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [for s in aws_subnet.private : s.id]
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.keycloak.arn
    container_name   = "keycloak"
    container_port   = 8080
  }

  depends_on = [aws_lb_listener.https, aws_ecs_task_definition.keycloak] 
}
