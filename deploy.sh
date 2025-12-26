#!/bin/bash
# deploy.sh - Deployment script with configurable parameters

set -e

# Parse parameters
while [[ $# -gt 0 ]]; do
    case $1 in
        --environment)
        ENVIRONMENT="$2"
        shift 2
        ;;
        --port)
        APP_PORT="$2"
        shift 2
        ;;
        --mount-path)
        MOUNT_PATH="$2"
        shift 2
        ;;
        --image)
        IMAGE="$2"
        shift 2
        ;;
        --cpu-target)
        CPU_TARGET="$2"
        shift 2
        ;;
        *)
        shift
        ;;
    esac
done

# Defaults
ENVIRONMENT=${ENVIRONMENT:-dev}
APP_PORT=${APP_PORT:-8080}
MOUNT_PATH=${MOUNT_PATH:-/app/data}
CPU_TARGET=${CPU_TARGET:-50}
NAMESPACE="technical-test"

echo "=========================================="
echo "DEPLOYMENT PARAMETERS"
echo "=========================================="
echo "Environment: $ENVIRONMENT"
echo "Port: $APP_PORT"
echo "Mount Path: $MOUNT_PATH"
echo "Image: $IMAGE"
echo "CPU Target: ${CPU_TARGET}%"
echo "Namespace: $NAMESPACE"
echo "=========================================="

# Create Kubernetes manifests directory
mkdir -p ../kubernetes/generated

# Generate deployment.yaml
cat > ../kubernetes/generated/deployment.yaml << DEPLOYMENTEOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: technical-test-app
  namespace: ${NAMESPACE}
  labels:
    app: technical-test-app
    environment: ${ENVIRONMENT}
spec:
  replicas: 2
  selector:
    matchLabels:
      app: technical-test-app
  template:
    metadata:
      labels:
        app: technical-test-app
        environment: ${ENVIRONMENT}
    spec:
      containers:
      - name: microservice
        image: ${IMAGE}
        ports:
        - containerPort: ${APP_PORT}
        env:
        - name: ENVIRONMENT
          value: "${ENVIRONMENT}"
        - name: APP_PORT
          value: "${APP_PORT}"
        resources:
          requests:
            cpu: "200m"
            memory: "256Mi"
          limits:
            cpu: "1000m"
            memory: "512Mi"
        volumeMounts:
        - name: app-data
          mountPath: ${MOUNT_PATH}
        livenessProbe:
          httpGet:
            path: /health
            port: ${APP_PORT}
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /health
            port: ${APP_PORT}
          initialDelaySeconds: 5
          periodSeconds: 5
      volumes:
      - name: app-data
        emptyDir: {}
DEPLOYMENTEOF

# Generate service.yaml
cat > ../kubernetes/generated/service.yaml << SERVICEEOF
apiVersion: v1
kind: Service
metadata:
  name: technical-test-service
  namespace: ${NAMESPACE}
spec:
  selector:
    app: technical-test-app
  ports:
  - port: 80
    targetPort: ${APP_PORT}
    protocol: TCP
  type: LoadBalancer
SERVICEEOF

# Generate hpa.yaml
cat > ../kubernetes/generated/hpa.yaml << HPAEOF
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: technical-test-hpa
  namespace: ${NAMESPACE}
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: technical-test-app
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: ${CPU_TARGET}
HPAEOF

# Apply manifests
echo "Applying Kubernetes manifests..."
kubectl apply -f ../kubernetes/generated/deployment.yaml
kubectl apply -f ../kubernetes/generated/service.yaml
kubectl apply -f ../kubernetes/generated/hpa.yaml

echo "Waiting for deployment to be ready..."
kubectl rollout status deployment/technical-test-app -n ${NAMESPACE} --timeout=300s

# Get service URL
SERVICE_URL=$(kubectl get svc technical-test-service -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "pending")

echo "=========================================="
echo "DEPLOYMENT COMPLETE!"
echo "=========================================="
echo "Service URL: http://${SERVICE_URL}"
echo "Health check: http://${SERVICE_URL}/health"
echo ""
echo "Check HPA:"
echo "  kubectl get hpa technical-test-hpa -n ${NAMESPACE}"
echo ""
echo "Check pods:"
echo "  kubectl get pods -n ${NAMESPACE}"
echo "=========================================="
