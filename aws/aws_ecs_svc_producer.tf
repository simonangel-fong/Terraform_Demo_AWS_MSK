# aws_ecs_svc_producer.tf

# #################################
# Variable
# #################################
locals {
  svc_producer_log_group_name = "/ecs/task/${var.project}-${var.env}-producer"
  ecr_producer                = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.project}:producer"
}

# #################################
# IAM: Task Execution Role
# #################################
# assume role
resource "aws_iam_role" "producer_execution_role" {
  name               = "${var.project}-${var.env}-execution-role-producer"
  assume_role_policy = data.aws_iam_policy_document.assume_role_ecs.json
}

# policy attachment: exec role
resource "aws_iam_role_policy_attachment" "producer" {
  role       = aws_iam_role.producer_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# #################################
# IAM: Task Role
# #################################
resource "aws_iam_role" "producer_task_role" {
  name               = "${var.project}-${var.env}-task-role-producer"
  assume_role_policy = data.aws_iam_policy_document.assume_role_ecs.json
}

# policy attachment: producer with msk
data "aws_iam_policy_document" "producer_msk" {

  # Cluster
  statement {
    sid    = "KafkaClusterConnectAndDescribe"
    effect = "Allow"
    actions = [
      "kafka-cluster:Connect",
      "kafka-cluster:DescribeCluster",
      "kafka-cluster:DescribeClusterDynamicConfiguration",
    ]
    resources = [
      "arn:aws:kafka:${var.aws_region}:${data.aws_caller_identity.current.account_id}:cluster/${aws_msk_cluster.kafka.cluster_name}/${aws_msk_cluster.kafka.cluster_uuid}"
    ]
  }

  # Write Topic
  statement {
    sid    = "KafkaTopicAccess"
    effect = "Allow"
    actions = [
      "kafka-cluster:DescribeTopic",
      "kafka-cluster:DescribeTopicDynamicConfiguration",
      "kafka-cluster:WriteData",
    ]
    resources = [
      "arn:aws:kafka:${var.aws_region}:${data.aws_caller_identity.current.account_id}:topic/${aws_msk_cluster.kafka.cluster_name}/${aws_msk_cluster.kafka.cluster_uuid}/*"
    ]
  }
}

resource "aws_iam_policy" "producer_msk" {
  name   = "${var.project}-${var.env}-policy-producer-msk"
  policy = data.aws_iam_policy_document.producer_msk.json
}

resource "aws_iam_role_policy_attachment" "producer_msk" {
  role       = aws_iam_role.producer_task_role.name
  policy_arn = aws_iam_policy.producer_msk.arn
}

# ##############################
# Security Group
# ##############################
resource "aws_security_group" "producer" {
  name        = "${var.project}-${var.env}-sg-producer"
  description = "App security group"
  vpc_id      = aws_vpc.main.id

  # Allow all egress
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

resource "aws_security_group_rule" "producer_to_msk" {
  type                     = "ingress"
  security_group_id        = aws_security_group.kafka.id
  from_port                = 9098
  to_port                  = 9098
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.producer.id
  description              = "Allow ECS producer to reach MSK SASL/IAM"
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
# ECS: Task Definition
# #################################
resource "aws_ecs_task_definition" "ecs_task_producer" {
  family                   = "${var.project}-${var.env}-task-producer"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024
  execution_role_arn       = aws_iam_role.producer_execution_role.arn
  task_role_arn            = aws_iam_role.producer_task_role.arn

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
    debug           = var.debug
    kafka_bootstrap = aws_msk_cluster.kafka.bootstrap_brokers_sasl_iam
    # kafka_bootstrap = aws_msk_serverless_cluster.kafka.bootstrap_brokers_sasl_iam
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


