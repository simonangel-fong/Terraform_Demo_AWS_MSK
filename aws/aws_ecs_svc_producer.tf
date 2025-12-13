# aws_ecs_svc_producer.tf

# #################################
# Variable
# #################################
locals {
  svc_producer_log_group_name = "/ecs/task/${var.project}-${var.env}-producer"
  debug                       = var.env == "prod" ? false : true
  ecr_producer                = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.project}:producer"
}

# #################################
# CloudWatch: log group
# #################################
resource "aws_cloudwatch_log_group" "log_group_producer" {
  name              = local.svc_producer_log_group_name
  retention_in_days = 7
  kms_key_id        = aws_kms_key.cloudwatch_log.arn

  tags = {
    Name = "${var.project}-${var.env}-log-group-producer"
  }
}


# #################################
# IAM: ECS Task Execution Role
# #################################
# assume role
resource "aws_iam_role" "ecs_task_execution_role_producer" {
  name               = "${var.project}-${var.env}-task-execution-role-producer"
  assume_role_policy = data.aws_iam_policy_document.assume_role_ecs.json

  tags = {
    Project = var.project
    Role    = "ecs-task-execution-role-producer"
  }
}

# policy attachment: exec role
resource "aws_iam_role_policy_attachment" "ecs_task_execution_role_policy_producer" {
  role       = aws_iam_role.ecs_task_execution_role_producer.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# #################################
# IAM: ECS Task Role
# #################################
resource "aws_iam_role" "ecs_task_role_producer" {
  name               = "${var.project}-${var.env}-task-role-producer"
  assume_role_policy = data.aws_iam_policy_document.assume_role_ecs.json
}

# #################################
# IAM: ECS with MSK
# #################################
data "aws_iam_policy_document" "producer_msk" {
  statement {
    sid    = "KafkaClusterConnectAndDescribe"
    effect = "Allow"
    actions = [
      "kafka-cluster:Connect",
      "kafka-cluster:DescribeCluster",
      "kafka-cluster:DescribeClusterDynamicConfiguration",
    ]
    resources = [
      "arn:aws:kafka:${var.aws_region}:${data.aws_caller_identity.current.account_id}:cluster/${aws_msk_cluster.kafka.cluster_name}/*"
    ]
  }
  # Topic permissions (produce)
  statement {
    sid    = "KafkaTopicAccess"
    effect = "Allow"
    actions = [
      "kafka-cluster:DescribeTopic",
      "kafka-cluster:DescribeTopicDynamicConfiguration",
      "kafka-cluster:WriteData",
    ]
    resources = [
      "arn:aws:kafka:${var.aws_region}:${data.aws_caller_identity.current.account_id}:topic/${aws_msk_cluster.kafka.cluster_name}/*/telemetry"
    ]
  }
}

resource "aws_iam_policy" "producer_msk" {
  name   = "${var.project}-${var.env}-producer-msk"
  policy = data.aws_iam_policy_document.producer_msk.json
}

resource "aws_iam_role_policy_attachment" "producer_msk" {
  role       = aws_iam_role.ecs_task_role_producer.name
  policy_arn = aws_iam_policy.producer_msk.arn
}


# ##############################
# Security Group
# ##############################
resource "aws_security_group" "producer" {
  name        = "${var.project}-${var.env}-sg-producer"
  description = "App security group"
  vpc_id      = aws_vpc.main.id

  # Egress to vpc only
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project}-${var.env}-sg-producer"
  }
}

# #################################
# ECS: Task Definition
# #################################
resource "aws_ecs_task_definition" "ecs_task_producer" {
  family                   = "${var.project}-${var.env}-task-producer"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024
  execution_role_arn       = aws_iam_role.ecs_task_execution_role_producer.arn
  task_role_arn            = aws_iam_role.ecs_task_role_producer.arn

  # method: json file
  # container_definitions = file("./container/producer.json")

  # method: template file
  container_definitions = templatefile("${path.module}/container/producer.tftpl", {
    image           = local.ecr_producer
    cpu             = 512
    memory          = 1024
    awslogs_group   = local.svc_producer_log_group_name
    region          = var.aws_region
    project         = var.project
    env             = var.env
    debug           = local.debug
    kafka_bootstrap = aws_msk_cluster.kafka.bootstrap_brokers_sasl_iam
  })

  tags = {
    Name = "${var.project}-${var.env}-task-producer"
  }
}

# #################################
# ECS: Service
# #################################
resource "aws_ecs_service" "ecs_svc_producer" {
  name    = "${var.project}-${var.env}-service-producer"
  cluster = aws_ecs_cluster.ecs_cluster.id

  # task
  task_definition  = aws_ecs_task_definition.ecs_task_producer.arn
  desired_count    = 1
  launch_type      = "FARGATE"
  platform_version = "LATEST"

  # network
  network_configuration {
    security_groups  = [aws_security_group.producer.id]
    subnets          = [for subnet in aws_subnet.public : subnet.id]
    assign_public_ip = true
  }


  tags = {
    Name = "${var.project}-${var.env}-service-producer"
  }

  depends_on = [
    aws_cloudwatch_log_group.log_group_producer,
  ]
}


resource "aws_security_group_rule" "producer_to_msk" {
  type                     = "ingress"
  security_group_id        = aws_security_group.kafka.id
  from_port                = 9098
  to_port                  = 9098
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.producer.id
  description              = "Allow ECS producer to reach MSK SASL/IAM"
}
