# Terraform Demo: AWS MSK

Kafka

```sh
cd aws

terraform init --backend-config=backend.config

terraform fmt && terraform validate

terraform apply -auto-approve
```

```sh
cd app/kafka
docker compose down -v && docker compose up -d --build



# login
aws ecr get-login-password --region ca-central-1 | docker login --username AWS --password-stdin 099139718958.dkr.ecr.ca-central-1.amazonaws.com
# Login Succeeded

# Create repo
aws ecr create-repository --repository-name tf-demo-msk --region ca-central-1


# Push
docker build -t producer app/kafka/producer
# tag
docker tag producer 099139718958.dkr.ecr.ca-central-1.amazonaws.com/tf-demo-msk:producer
# push to docker
docker push 099139718958.dkr.ecr.ca-central-1.amazonaws.com/tf-demo-msk:producer



# Push
docker build -t init app/kafka/init
# tag
docker tag init 099139718958.dkr.ecr.ca-central-1.amazonaws.com/tf-demo-msk:init
# push to docker
docker push 099139718958.dkr.ecr.ca-central-1.amazonaws.com/tf-demo-msk:init






# Push
docker build -t consumer app/kafka/consumer
# tag
docker tag consumer 099139718958.dkr.ecr.ca-central-1.amazonaws.com/tf-demo-msk:consumer
# push to docker
docker push 099139718958.dkr.ecr.ca-central-1.amazonaws.com/tf-demo-msk:consumer
```
