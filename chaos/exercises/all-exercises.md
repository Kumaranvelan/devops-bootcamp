# Chaos Exercises — Break It, Fix It, Harden It

Each exercise follows the same format:
  BREAK — exact command to cause the failure
  SYMPTOMS — what you will see
  TIMER — fix it within this time (strict)
  DIAGNOSE — commands to find the cause
  FIX — how to resolve it
  HARDEN — what you add so it never happens silently again

---

## Exercise 1 — CrashLoopBackOff from missing ConfigMap
Phase: 3 (Kubernetes)
Gap it closes: debugging K8s pod failures fast

BREAK:
  kubectl delete configmap order-service-config -n foodapp
  kubectl rollout restart deployment/order-service -n foodapp

SYMPTOMS:
  kubectl get pods -n foodapp → order-service pods show CrashLoopBackOff
  Users get 503 on /orders

TIMER: Fix and restore service in under 5 minutes

DIAGNOSE:
  kubectl get events -n foodapp --sort-by=.lastTimestamp | tail -20
  kubectl logs <pod-name> -n foodapp --previous
  kubectl describe pod <pod-name> -n foodapp

FIX:
  kubectl apply -f infra/k8s/base/manifests.yaml   # recreates ConfigMap
  kubectl rollout restart deployment/order-service -n foodapp
  kubectl rollout status deployment/order-service -n foodapp

HARDEN:
  Add this step to your GitHub Actions pipeline before deploy:
    kubectl get configmap order-service-config -n foodapp || {
      echo "ConfigMap missing — aborting deploy"
      exit 1
    }

---

## Exercise 2 — 502s during rolling deploy (no preStop hook)
Phase: 3 (Kubernetes)
Gap it closes: zero-downtime deploy mechanics

BREAK:
  # Remove preStop hook from order-service deployment
  kubectl patch deployment order-service -n foodapp --type=json \
    -p='[{"op":"remove","path":"/spec/template/spec/containers/0/lifecycle"}]'

  # Run load test in one terminal:
  kubectl run load --image=busybox -n foodapp --restart=Never -it --rm \
    -- sh -c "while true; do wget -qO- http://order-service/health 2>&1; sleep 0.1; done"

  # Trigger rolling deploy in another terminal:
  kubectl rollout restart deployment/order-service -n foodapp

SYMPTOMS:
  Load test terminal shows "Connection refused" errors during rollout = 502s

TIMER: 8 minutes to diagnose, fix, verify zero errors on next deploy

DIAGNOSE:
  The load balancer routes to a pod that received SIGTERM before it finished draining.
  kubectl describe pod <terminating-pod> -n foodapp → no preStop hook in spec

FIX:
  kubectl apply -f infra/k8s/base/manifests.yaml   # restores preStop hook
  kubectl rollout restart deployment/order-service -n foodapp
  Watch load test terminal — zero errors this time

HARDEN:
  Every deployment in this project now has:
    lifecycle:
      preStop:
        exec:
          command: ["/bin/sh","-c","sleep 10"]
    terminationGracePeriodSeconds: 30

---

## Exercise 3 — Node disk pressure causing pod evictions
Phase: 3 (Kubernetes)
Gap it closes: the most silent killer in K8s clusters

BREAK (on an EKS node — SSH in):
  # Get a node IP
  NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
  # Fill 8GB of disk
  kubectl debug node/$NODE --image=alpine -it -- chroot /host sh -c \
    "dd if=/dev/zero of=/tmp/chaos-fill bs=1M count=8000"

SYMPTOMS:
  kubectl get pods -n foodapp → pods show Evicted
  kubectl describe node $NODE → DiskPressure: True

TIMER: Stop evictions and restore all pods in 10 minutes

DIAGNOSE:
  kubectl get events -n foodapp --sort-by=.lastTimestamp | grep -i evict
  kubectl describe node $NODE | grep -A10 Conditions
  df -h on node (via kubectl debug)

FIX:
  bash chaos/scripts/disk-cleanup.sh
  # Delete the big file:
  kubectl debug node/$NODE --image=alpine -it -- chroot /host sh -c "rm /tmp/chaos-fill"
  # Evicted pods auto-reschedule — watch them come back:
  kubectl get pods -n foodapp -w

HARDEN:
  1. Set CloudWatch alarm on node disk at 75% (fires BEFORE eviction at ~85%)
  2. Add nightly cleanup CronJob (see chaos/scripts/disk-cleanup.sh)
  3. Set ECR lifecycle policy to keep only last 10 images per repo

---

## Exercise 4 — Terraform state lock deadlock
Phase: 4 (Terraform)
Gap it closes: the most panic-inducing infra blocker in teams

BREAK:
  cd infra/terraform/aws
  # Start apply and kill it mid-run:
  terraform apply &
  sleep 5 && kill $!

SYMPTOMS:
  terraform plan → Error: Error acquiring the state lock
  No infrastructure changes can be made by anyone

TIMER: Unlock safely in under 10 minutes

DIAGNOSE:
  1. Check DynamoDB for the lock:
     aws dynamodb get-item \
       --table-name terraform-lock \
       --key '{"LockID":{"S":"your-bucket/foodapp/aws/terraform.tfstate"}}' \
       --region ap-south-1
  2. Confirm NO active terraform apply is running (check CI/CD + ask teammates)
  3. Get the LockID from the error message

FIX:
  bash chaos/scripts/tf-force-unlock.sh infra/terraform/aws
  # Enter LockID when prompted
  terraform plan   # verify clean state

HARDEN:
  1. Add Slack alert if terraform apply runs > 15 minutes (likely crashed)
  2. Document this runbook so any teammate can unlock, not just you
  3. Add lifecycle { prevent_destroy = true } to state bucket and DynamoDB table

---

## Exercise 5 — ECR image pull failure (IAM misconfiguration)
Phase: 4 + 6 (Terraform + Security)
Gap it closes: permission errors that block deployments

BREAK:
  # Remove ECR pull permission from EKS node role
  aws iam delete-role-policy \
    --role-name <your-eks-node-role> \
    --policy-name AmazonEC2ContainerRegistryReadOnly

  # Force new pod creation:
  kubectl delete pods -l app=user-service -n foodapp

SYMPTOMS:
  kubectl get pods -n foodapp → ImagePullBackOff
  kubectl describe pod <pod> -n foodapp → Failed to pull image: access denied

TIMER: Diagnose the IAM issue and restore service in 8 minutes

DIAGNOSE:
  kubectl describe pod <pod> -n foodapp   # look for ECR access denied
  aws iam list-role-policies --role-name <node-role>   # see what's attached
  aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=BatchGetImage   # see the denial

FIX:
  aws iam attach-role-policy \
    --role-name <your-eks-node-role> \
    --policy-arn arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly
  kubectl delete pods -l app=user-service -n foodapp   # force re-pull

HARDEN:
  Add IAM policy validation to GitHub Actions pipeline:
    - name: Verify ECR permissions
      run: |
        aws ecr get-authorization-token --region ap-south-1 || {
          echo "ECR auth failed — node role missing permission"
          exit 1
        }

---

## Exercise 6 — Alert fatigue (too many noisy alerts)
Phase: 5 (Observability)
Gap it closes: the slow incident missed because alerts became background noise

BREAK:
  # Lower CPU threshold to 1% in alert-rules.yml:
  sed -i 's/averageUtilization: 80/averageUtilization: 1/' \
    platform/monitoring/prometheus/alert-rules.yml
  # Apply and watch your Slack/email fill up with false alerts
  # Let it run for 30 minutes — feel the noise

SYMPTOMS:
  50+ alerts firing for normal workload
  You start ignoring them
  A real issue (manually caused below) goes unnoticed for 5 minutes

TIMER: Tune alerts so only real incidents fire. Verify with a synthetic real incident.

DIAGNOSE:
  1. Open Grafana — check the P95 baseline for CPU over last 7 days
  2. Identify what threshold would have caught real issues but not noise

FIX:
  # Set threshold from actual P95 baseline, add for: duration:
  # NodeCPUHigh: threshold=80, for: 5m
  # Restore in alert-rules.yml, re-apply

  # Test with a real CPU spike:
  kubectl run stress -n foodapp --image=progrium/stress --restart=Never \
    -- stress --cpu 2 --timeout 300s
  # Verify alert fires after 5 minutes sustained load — not on 30-second spike

HARDEN:
  Rule: every alert must have for: 5m (minimum)
  Rule: two severity tiers — warning to Slack, critical to email + repeat: 15m
  Rule: test every new alert with a synthetic load before adding it to production

---

## Exercise 7 — Cascading failure across all 3 services
Phase: 5 (Observability)
Gap it closes: tracing a multi-service failure — the hardest real-world scenario

BREAK:
  # Corrupt the order-service config so it can't reach user-service:
  kubectl patch configmap order-service-config -n foodapp \
    --type merge -p '{"data":{"USER_SERVICE_URL":"http://user-service-typo"}}'
  kubectl rollout restart deployment/order-service -n foodapp

  # Now place an order (will fail):
  kubectl run test -n foodapp --image=curlimages/curl --restart=Never -it --rm \
    -- curl -X POST http://order-service/orders \
       -H 'Content-Type: application/json' \
       -d '{"userId":"u1","items":[{"name":"pizza","price":10,"qty":1}]}'

SYMPTOMS:
  Order endpoint returns 500 or timeout
  user-service looks healthy
  notification-service looks healthy
  Only order-service is failing — but it looks like it's running

TIMER: 10 minutes — diagnose which service is the root cause without kubectl describe first.
       You must form a hypothesis from logs and Grafana before you run describe.

DIAGNOSE (in this order — discipline yourself):
  1. Check Grafana — which service has elevated error rate?
  2. kubectl logs deploy/order-service -n foodapp | tail -30
  3. Look for the connection error to user-service-typo
  4. Now run kubectl describe to confirm

FIX:
  kubectl patch configmap order-service-config -n foodapp \
    --type merge -p '{"data":{"USER_SERVICE_URL":"http://user-service"}}'
  kubectl rollout restart deployment/order-service -n foodapp

HARDEN:
  1. Add a startup connectivity check to order-service — ping USER_SERVICE_URL on boot
  2. Add a Grafana panel showing inter-service error rates
  3. Use structured JSON logs so grep and Loki queries work

---

## Exercise 8 — Security: image with known CVE reaches cluster
Phase: 6 (Security)
Gap it closes: understanding why image scanning is a pipeline gate, not optional

BREAK:
  # Temporarily comment out the trivy job in platform/ci-cd/github-actions.yml
  # Build and push an old vulnerable base image:
  cat > /tmp/VulnerableDockerfile <<EOF
  FROM node:16-alpine3.14
  WORKDIR /app
  COPY services/user/src ./src
  COPY services/user/package.json .
  RUN npm install
  CMD ["node","src/index.js"]
  EOF

  docker build -f /tmp/VulnerableDockerfile -t vuln-test:latest .
  trivy image vuln-test:latest --severity HIGH,CRITICAL

SYMPTOMS:
  Trivy shows HIGH/CRITICAL CVEs in node:16-alpine3.14
  Without the pipeline gate, this image would reach your cluster

TIMER: 5 minutes — add Trivy back as a blocking gate, verify it fails the build

FIX:
  # Restore trivy job in pipeline
  # Update Dockerfile to node:20-alpine3.19
  # Re-scan — clean result
  trivy image node:20-alpine3.19 --severity HIGH,CRITICAL

HARDEN:
  1. Trivy scan is REQUIRED in CI — pipeline fails on HIGH/CRITICAL
  2. Pin base images to exact version (node:20-alpine3.19 not node:20-alpine)
  3. Run trivy locally before pushing: alias scan='trivy image --severity HIGH,CRITICAL'
  4. Set ECR scan-on-push = true (already in Terraform)
