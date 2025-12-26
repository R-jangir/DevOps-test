#!/bin/bash
# complete-setup.sh - Complete technical test solution

set -e

echo "=========================================="
echo "AWS TECHNICAL TEST - COMPLETE SETUP"
echo "=========================================="

# Configuration
AWS_REGION="us-east-1"
CLUSTER_NAME="test-cluster"
ECR_REPO="test-repo"
EMAIL="rjangir347@gmail.com"

# Step 1: Setup EKS Cluster
echo "Step 1: Creating EKS cluster..."
eksctl create cluster \
  --name $CLUSTER_NAME \
  --region $AWS_REGION \
  --nodegroup-name workers \
  --node-type t3.medium \
  --nodes 3 \
  --managed

# Step 2: Setup ECR Repository
echo "Step 2: Creating ECR repository..."
aws ecr create-repository --repository-name $ECR_REPO --region $AWS_REGION || true

# Step 3: Setup CloudWatch Alarms
echo "Step 3: Setting up CloudWatch alarms..."
TOPIC_ARN=$(aws sns create-topic --name ServiceDownAlerts --region $AWS_REGION --query 'TopicArn' --output text)
aws sns subscribe --topic-arn $TOPIC_ARN --protocol email --notification-endpoint $EMAIL --region $AWS_REGION

# Step 4: Deploy Load Generator
echo "Step 4: Deploying system load generator..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl apply -f load-generator.yaml
kubectl apply -f hpa.yaml

# Step 5: Setup Jenkins
echo "Step 5: Setting up Jenkins..."
# Run Jenkins setup script from earlier
chmod +x setup-jenkins.sh
./setup-jenkins.sh

echo "=========================================="
echo "SETUP COMPLETE!"
echo "=========================================="
echo "1. Jenkins URL: http://<PUBLIC_IP>:8080"
echo "2. EKS Cluster: $CLUSTER_NAME"
echo "3. Check email for SNS subscription"
echo "4. Test HPA: kubectl get hpa -w"
echo "=========================================="