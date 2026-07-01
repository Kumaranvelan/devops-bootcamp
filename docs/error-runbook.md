# Error Runbook — Diagnose and Fix in Under 5 Minutes

---

## CrashLoopBackOff
```bash
kubectl logs <pod> -n foodapp --previous     # what crashed
kubectl describe pod <pod> -n foodapp        # Events section
kubectl get events -n foodapp --sort-by=.lastTimestamp | tail -20
```
Causes: missing env var, app error on startup, OOM at start, wrong CMD
Fix: fix ConfigMap/Secret → kubectl rollout restart deployment/<name> -n foodapp

## ImagePullBackOff
```bash
kubectl describe pod <pod> -n foodapp        # look for "Failed to pull image"
aws ecr get-login-password --region ap-south-1 | docker login ...  # test auth
```
Causes: wrong tag, ECR auth expired, missing pull permission
Fix: check image URI in deployment, re-authenticate, verify IAM role has ecr:GetAuthorizationToken

## OOMKilled
```bash
kubectl describe pod <pod> -n foodapp        # Last State: OOMKilled
kubectl top pods -n foodapp                  # current usage
```
Fix: increase limits.memory in deployment OR fix memory leak in app

## Evicted (disk pressure)
```bash
kubectl get pods -n foodapp | grep Evicted
kubectl describe node <node> | grep -A5 Conditions   # DiskPressure: True
bash chaos/scripts/disk-cleanup.sh
```

## Pending / Unschedulable
```bash
kubectl describe pod <pod> -n foodapp        # Events: "0/2 nodes available: insufficient cpu"
```
Causes: not enough node capacity, taint/toleration mismatch, PVC not bound
Fix: scale node group OR reduce resource requests

## CreateContainerConfigError
```bash
kubectl describe pod <pod> -n foodapp        # "configmap not found" or "secret not found"
kubectl get configmap,secret -n foodapp
```
Fix: create missing ConfigMap or Secret before deploying

## 502 Bad Gateway
Cause: pod terminated mid-request during rolling deploy — missing preStop hook
Fix: add lifecycle.preStop sleep 10 + terminationGracePeriodSeconds: 30

## 503 Service Unavailable
```bash
kubectl get endpoints <service> -n foodapp   # should show pod IPs — if empty, readiness failing
kubectl get pods -n foodapp -l app=<name>
```
Cause: all pods failing readiness probe, or HPA scaled to 0

## 504 Gateway Timeout
Cause: slow DB query, hung external call, no timeout set in app
Fix: add timeouts to all outbound calls, check Grafana p95 latency panel

## 401 Unauthorized
Cause: expired JWT, rotated secret not propagated
Fix: check token expiry, restart pod to pick up new secret

## 403 Forbidden
```bash
# AWS: check CloudTrail for denied action
aws cloudtrail lookup-events --lookup-attributes AttributeKey=ErrorCode,AttributeValue=AccessDenied
# K8s RBAC:
kubectl auth can-i get pods -n foodapp --as=system:serviceaccount:foodapp:foodapp-sa
```

## Terraform State Lock
```bash
bash chaos/scripts/tf-force-unlock.sh infra/terraform/aws
```
NEVER run without confirming no active apply is running

## ECR Access Denied
```bash
aws iam list-role-policies --role-name <node-role>
aws iam list-attached-role-policies --role-name <node-role>
```
Fix: attach AmazonEC2ContainerRegistryReadOnly to node role (or use IRSA)

---

## Quick reference
```bash
# Rollback any deployment
kubectl rollout undo deployment/<name> -n foodapp

# Rollout history
kubectl rollout history deployment/<name> -n foodapp

# All events sorted by time
kubectl get events -n foodapp --sort-by=.lastTimestamp | tail -30

# Run full diagnostic
bash chaos/scripts/debug-incident.sh foodapp <deployment-name>

# Port forward Grafana
kubectl port-forward svc/kube-prometheus-stack-grafana 3000:80 -n monitoring
```
