cd terraform/envs/dev

echo "cheking nodes..."
aws eks update-kubeconfig \
  --region eu-west-1 \
  --name cloud-design-eks

kubectl get nodes

