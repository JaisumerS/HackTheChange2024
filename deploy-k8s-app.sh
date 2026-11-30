#!/bin/bash
set -euo pipefail

IMAGE="${IMAGE:-docjaisumers/web-project:v1}"
DEPLOYMENT="empowernest-web"
SERVICE="empowernest-web"
SECRET="empowernest-env"
PUBLIC_HOST="${PUBLIC_HOST:-}"
NODEPORT=31691

# STEP 1: Verify cluster connectivity
kubectl cluster-info
kubectl get nodes
kubectl get secret "$SECRET" >/dev/null

# STEP 2: Create or update Deployment using the Docker Hub image
if kubectl get deployment "$DEPLOYMENT" >/dev/null 2>&1; then
  # The container's name is web-project; it is not the Deployment name.
  kubectl set image "deployment/$DEPLOYMENT" "web-project=$IMAGE"
else
  kubectl create deployment "$DEPLOYMENT" --image="$IMAGE" --port=80
fi
kubectl patch deployment "$DEPLOYMENT" --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/imagePullPolicy","value":"Always"}]'

# STEP 3: Expose Deployment as NodePort service, container port 80
if ! kubectl get service "$SERVICE" >/dev/null 2>&1; then
  kubectl expose deployment "$DEPLOYMENT" --type=NodePort --port=80 --target-port=80
fi
# Make the NodePort predictable for the EC2 security-group rule.
kubectl patch service "$SERVICE" --type=merge \
  -p "{\"spec\":{\"ports\":[{\"port\":80,\"targetPort\":80,\"protocol\":\"TCP\",\"nodePort\":$NODEPORT}]}}"

# Private environment variables come from the Kubernetes Secret, not the image.
kubectl set env "deployment/$DEPLOYMENT" --from="secret/$SECRET"
if [[ -n "$PUBLIC_HOST" ]]; then
  kubectl set env "deployment/$DEPLOYMENT" \
    "NEXTAUTH_URL=http://${PUBLIC_HOST}:${NODEPORT}"
fi

# STEP 4: Scale to 3 replicas
kubectl scale deployment "$DEPLOYMENT" --replicas=3
kubectl rollout restart "deployment/$DEPLOYMENT"
kubectl rollout status "deployment/$DEPLOYMENT" --timeout=300s

# STEP 5: Show Pod, Deployment and Service status
echo '=== Kubernetes verification ==='
kubectl get pods -l "app=$DEPLOYMENT" -o wide
kubectl get deployments "$DEPLOYMENT"
kubectl get services "$SERVICE"
if [[ -n "$PUBLIC_HOST" ]]; then
  echo "Demo URL: http://${PUBLIC_HOST}:${NODEPORT}"
fi
