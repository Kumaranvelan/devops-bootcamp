# Cheatsheet — Commands You'll Use Every Day

## kubectl
kubectl get pods -n foodapp -o wide
kubectl get pods -n foodapp -w                                    # watch live
kubectl logs -f deploy/order-service -n foodapp                   # follow logs
kubectl logs <pod> -n foodapp --previous                          # crashed container
kubectl describe pod <pod> -n foodapp                             # full detail + events
kubectl get events -n foodapp --sort-by=.lastTimestamp | tail -30
kubectl exec -it deploy/user-service -n foodapp -- sh             # shell into pod
kubectl rollout undo deployment/order-service -n foodapp          # rollback
kubectl rollout status deployment/order-service -n foodapp        # wait for rollout
kubectl rollout history deployment/order-service -n foodapp
kubectl top pods -n foodapp
kubectl top nodes
kubectl get hpa -n foodapp
kubectl auth can-i get pods -n foodapp --as=system:serviceaccount:foodapp:foodapp-sa

## Terraform
terraform init
terraform plan
terraform apply
terraform destroy
terraform state list
terraform state show <resource>
bash chaos/scripts/tf-force-unlock.sh infra/terraform/aws

## Docker / ECR
docker compose up --build
docker build -t test:latest services/user
trivy image test:latest --severity HIGH,CRITICAL
aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin <ECR>

## Helm
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace
helm upgrade kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring

## Port forwards
kubectl port-forward svc/kube-prometheus-stack-grafana 3000:80 -n monitoring
kubectl port-forward svc/prometheus-operated 9090:9090 -n monitoring
kubectl port-forward svc/argocd-server 8080:443 -n argocd

## Chaos scripts
bash chaos/scripts/debug-incident.sh foodapp order-service
bash chaos/scripts/disk-cleanup.sh
bash chaos/scripts/ecr-cleanup.sh
bash chaos/scripts/tf-force-unlock.sh infra/terraform/aws
