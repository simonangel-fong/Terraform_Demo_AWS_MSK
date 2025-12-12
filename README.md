# Terraform_Demo_AWS_MSK
Kafka

```sh
cd aws

terraform init --backend-config=backend.config

terraform fmt && terraform validate

terraform apply -auto-approve
```