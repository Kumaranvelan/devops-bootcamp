# Phase Guides — Step by Step

---

## Phase 1 — Containerise + Local Stack (Week 1)

GOAL: All 3 services running via Docker Compose locally. Images pushed to ECR and Artifact Registry.

```bash
# 1. Run locally
docker compose up --build
curl http://localhost:3001/health
curl http://localhost:3002/health
curl http://localhost:3003/health

# 2. Bootstrap state bucket (one-time manual step)
aws s3api create-bucket --bucket YOUR-TFSTATE-BUCKET --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1
aws s3api put-bucket-versioning --bucket YOUR-TFSTATE-BUCKET \
  --versioning-configuration Status=Enabled
aws dynamodb create-table --table-name terraform-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST --region ap-south-1

# 3. Create ECR repos
cd infra/terraform/aws
# Update bucket name in main.tf backend block
# Create terraform.tfvars: github_org = "your-username"
terraform init && terraform apply -target=aws_ecr_repository.services

# 4. Push images manually
AWS_ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
ECR="${AWS_ACCOUNT}.dkr.ecr.ap-south-1.amazonaws.com"
aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin "$ECR"
TAG=$(git rev-parse --short HEAD 2>/dev/null || echo "v1")
for SVC in user order notification; do
  docker build -t "${ECR}/foodapp/${SVC}-service:${TAG}" services/${SVC}
  docker push "${ECR}/foodapp/${SVC}-service:${TAG}"
done
```

Chaos exercise: chaos/exercises/all-exercises.md → Exercise 8 (Trivy scan)
Postmortem to read: none yet — focus on building

---

## Phase 2 — CI/CD Pipeline (Week 2)

GOAL: GitHub Actions pipeline fully working. Broken builds never reach prod.

```bash
# 1. Copy workflow into repo
mkdir -p .github/workflows
cp platform/ci-cd/github-actions.yml .github/workflows/ci-cd.yml

# 2. Set GitHub Secrets (repo → Settings → Secrets):
#    AWS_ACCOUNT_ID   — your 12-digit AWS account ID
#    AWS_ROLE_ARN     — output from terraform: github_actions_role_arn

# 3. Set GitHub Environments (repo → Settings → Environments):
#    staging    — no protection
#    production — add yourself as required reviewer

# 4. Push to trigger pipeline
git add . && git commit -m "ci: add GitHub Actions pipeline"
git push origin main

# 5. Watch it run — it should: test → trivy → build → deploy staging → wait for approval → deploy prod
```

Chaos exercise: Temporarily remove the trivy job, push a vulnerable image, see it reach staging.
Then restore trivy and verify it blocks it.
Postmortem: Knight Capital (postmortems/real-postmortems.md — Postmortem 5)

---

## Phase 3 — Kubernetes on EKS/GKE (Week 3-4)

GOAL: All 3 services running on EKS with HPA, RBAC, probes, preStop hooks, PDB.

```bash
# 1. Provision EKS
cd infra/terraform/aws
terraform apply
aws eks update-kubeconfig --region ap-south-1 --name foodapp-eks
kubectl get nodes

# 2. Install metrics-server (needed for HPA)
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# 3. Install AWS Load Balancer Controller
helm repo add eks https://aws.github.io/eks-charts && helm repo update
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system --set clusterName=foodapp-eks

# 4. Deploy
kubectl apply -k infra/k8s/base/
kubectl get pods -n foodapp -w

# 5. Update image in deployments
IMAGE="${ECR}/foodapp/order-service:${TAG}"
kubectl set image deployment/order-service order-service="$IMAGE" -n foodapp
kubectl rollout status deployment/order-service -n foodapp

# 6. Test HPA
kubectl run load -n foodapp --image=busybox --restart=Never -it --rm \
  -- sh -c "while true; do wget -qO- http://order-service/health; done"
kubectl get hpa -n foodapp -w
```

Chaos exercises: 1 (CrashLoopBackOff), 2 (502s), 3 (disk pressure), 5 (ECR pull fail)
Postmortem: GitHub October 2018 (Postmortem 2)

---

## Phase 4 — Terraform IaC (Week 5-6)

GOAL: Everything managed by Terraform. Remote state. Modules. Terraform in CI.

```bash
# Full apply — provision all AWS infra from scratch
cd infra/terraform/aws
terraform init
terraform plan    # review every resource
terraform apply

# GCP
cd infra/terraform/gcp
# Update backend bucket in main.tf
terraform init && terraform apply

# Test drift detection
# 1. Manually change a security group in AWS console
# 2. Run terraform plan — see drift detected
# 3. Decide: apply to reconcile, or import the change

# Add terraform plan to PR in GitHub Actions:
# Add job to .github/workflows/ci-cd.yml (see platform/ci-cd/github-actions.yml)
```

Chaos exercise: 4 (state lock deadlock), 6 (drift detection)
Postmortem: AWS S3 us-east-1 (Postmortem 1), Atlassian (Postmortem 4)

---

## Phase 5 — Observability (Week 7-8)

GOAL: Prometheus + Grafana + AlertManager on cluster. Tuned alerts. Zero alert fatigue.

```bash
# 1. Install kube-prometheus-stack
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace

# 2. Access Grafana
kubectl port-forward svc/kube-prometheus-stack-grafana 3000:80 -n monitoring
# Open http://localhost:3000 — admin / prom-operator

# 3. Apply custom alert rules
kubectl create configmap foodapp-alerts \
  --from-file=platform/monitoring/prometheus/alert-rules.yml -n monitoring
kubectl label configmap foodapp-alerts prometheus=kube-prometheus-stack -n monitoring

# 4. Update AlertManager with your Slack + email
# Edit platform/monitoring/alertmanager/alertmanager.yml — fill in CHANGE values
helm upgrade kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring --set alertmanager.config="$(cat platform/monitoring/alertmanager/alertmanager.yml)"

# 5. Test alerts deliberately
kubectl run stress -n foodapp --image=progrium/stress --restart=Never \
  -- stress --cpu 2 --timeout 300s
# Wait 5 minutes — CPU alert should fire in Slack
```

Chaos exercise: 7 (alert fatigue), 8 (cascading failure trace)
Postmortem: Cloudflare (Postmortem 3)

---

## Phase 6 — Security (Week 9-10)

GOAL: Trivy in CI, External Secrets, Network Policies, GuardDuty.

```bash
# 1. Trivy already in pipeline — test locally
brew install aquasecurity/trivy/trivy  # or: apt install trivy
trivy image node:20-alpine3.19 --severity HIGH,CRITICAL

# 2. Install External Secrets Operator
helm repo add external-secrets https://charts.external-secrets.io
helm install external-secrets external-secrets/external-secrets \
  -n external-secrets --create-namespace

# 3. Create secret in AWS Secrets Manager
aws secretsmanager create-secret \
  --name foodapp/app \
  --secret-string '{"db_password":"your-real-password"}' \
  --region ap-south-1

# 4. Apply security manifests
kubectl apply -f platform/security/security-manifests.yaml

# 5. Test network policies
# notification-service should NOT be reachable from user-service:
kubectl exec -it deploy/user-service -n foodapp -- \
  wget -qO- http://notification-service/health --timeout=3 2>&1 || echo "BLOCKED — correct"

# 6. Enable GuardDuty
aws guardduty create-detector --enable --region ap-south-1
```

Chaos exercise: 5 (ECR IAM), 8 (vulnerable image scan)
Postmortem: re-read Atlassian — now think about it from a secrets/access angle

---

## Phase 7 — Advanced: GitOps + Canary (Week 11-12)

GOAL: ArgoCD GitOps, Canary deploys with auto-rollback, project published to GitHub.

```bash
# 1. Install ArgoCD
kubectl create namespace argocd
kubectl apply -n argocd \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl port-forward svc/argocd-server 8080:443 -n argocd

# 2. Update platform/security/security-manifests.yaml — fill your GitHub repo URL
kubectl apply -f platform/security/security-manifests.yaml

# 3. Test GitOps — make a change via Git only, watch ArgoCD sync
# Try doing kubectl edit deployment/order-service — ArgoCD reverts it (selfHeal: true)

# 4. Install Argo Rollouts (canary)
kubectl create namespace argo-rollouts
kubectl apply -n argo-rollouts \
  -f https://github.com/argoproj/argo-rollouts/releases/latest/download/install.yaml

# 5. Publish project
git add . && git commit -m "feat: complete devops bootcamp project"
git push origin main
# Make repo public on GitHub
# Write README with what you built and screenshots of Grafana dashboards
```

Final step: do all 20 interview scenarios out loud. Record yourself. Time each answer.
