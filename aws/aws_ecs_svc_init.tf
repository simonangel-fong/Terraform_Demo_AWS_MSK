# aws_ecs_svc_init.tf

# #################################
# Variable
# #################################
locals {
  topic_init_run_command = <<EOF

aws ecs run-task
  --cluster ${aws_ecs_cluster.ecs_cluster.name}
  --launch-type FARGATE 
  --task-definition ${aws_ecs_task_definition.topic_init.family} 
  --network-configuration "awsvpcConfiguration={subnets=[${join(",", [for s in aws_subnet.public : s.id])}],securityGroups=[${aws_security_group.producer.id}],assignPublicIp=ENABLED}"

EOF
}


# #################################
# IAM: Task Execution Role
# #################################
# assume role
resource "aws_iam_role" "init_msk_execution_role" {
  name               = "${var.project}-${var.env}-execution-role-init-msk"
  assume_role_policy = data.aws_iam_policy_document.assume_role_ecs.json
}

# policy attachment: exec role
resource "aws_iam_role_policy_attachment" "init_msk_exec_role" {
  role       = aws_iam_role.init_msk_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# #################################
# IAM: Task Role
# #################################
resource "aws_iam_role" "init_msk_task_role" {
  name               = "${var.project}-${var.env}-task-role-init-msk"
  assume_role_policy = data.aws_iam_policy_document.assume_role_ecs.json
}

# policy attachment: producer with msk
data "aws_iam_policy_document" "init_msk" {

  # cluster
  statement {
    sid    = "ClusterConnectDescribe"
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

  # Manage topic
  statement {
    sid    = "CreateTopic"
    effect = "Allow"
    actions = [
      "kafka-cluster:CreateTopic",
      "kafka-cluster:DescribeTopic",
      "kafka-cluster:DescribeTopicDynamicConfiguration",
      "kafka-cluster:AlterTopic",
      "kafka-cluster:AlterTopicDynamicConfiguration",
      "kafka-cluster:WriteData",
    ]
    resources = [
      "arn:aws:kafka:${var.aws_region}:${data.aws_caller_identity.current.account_id}:topic/${aws_msk_cluster.kafka.cluster_name}/${aws_msk_cluster.kafka.cluster_uuid}/telemetry"
    ]
  }
}

resource "aws_iam_policy" "init_msk" {
  name   = "${var.project}-${var.env}-topic-init-msk"
  policy = data.aws_iam_policy_document.init_msk.json
}

resource "aws_iam_role_policy_attachment" "init_msk_task_role" {
  role       = aws_iam_role.init_msk_task_role.name
  policy_arn = aws_iam_policy.init_msk.arn
}

# #################################
# ECS: Task Definition
# #################################
resource "aws_ecs_task_definition" "topic_init" {
  family                   = "${var.project}-${var.env}-topic-init"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512

  execution_role_arn = aws_iam_role.init_msk_execution_role.arn
  task_role_arn      = aws_iam_role.init_msk_task_role.arn

  container_definitions = jsonencode([
    {
      name      = "topic-init"
      image     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.project}:init"
      essential = true

      environment = [
        { name = "BOOTSTRAP_SERVERS", value = aws_msk_cluster.kafka.bootstrap_brokers_sasl_iam },
        { name = "TOPIC_NAME", value = "telemetry" },
        { name = "PARTITIONS", value = "3" },
        { name = "REPLICATION_FACTOR", value = "3" }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/task/${var.project}-${var.env}-task-init"
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "ecs"
        }
      }
    }
  ])
}

# #################################
# CloudWatch: log group
# #################################
resource "aws_cloudwatch_log_group" "init_msk" {
  name              = "/ecs/task/${var.project}-${var.env}-task-init"
  retention_in_days = 7
  kms_key_id        = aws_kms_key.cloudwatch_log.arn
}

output "run_init_msk" {
  description = "Run this command ONCE to create Kafka topics"
  value       = <<EOF

aws ecs run-task
  --cluster ${aws_ecs_cluster.ecs_cluster.name}
  --launch-type FARGATE 
  --task-definition ${aws_ecs_task_definition.topic_init.family} 
  --network-configuration "awsvpcConfiguration={subnets=[${join(",", [for s in aws_subnet.public : s.id])}],securityGroups=[${aws_security_group.producer.id}],assignPublicIp=ENABLED}"

EOF
}
