
kubectl apply -f namespace.yaml

kubectl apply -n cloud-design -f orchestrator-secrets.yaml
kubectl apply -n cloud-design -f bil-db-rds.yaml
kubectl apply -n cloud-design -f inv-db-rds.yaml
kubectl apply -n cloud-design -f billing-queue.yaml
kubectl apply -n cloud-design -f inventory-app.yaml
kubectl apply -n cloud-design -f billing-app.yaml
kubectl apply -n cloud-design -f api-gateway-app.yaml


kubectl get pods -n cloud-design
kubectl get svc  -n cloud-design
kubectl get svc -n cloud-design inventory-db billing-db