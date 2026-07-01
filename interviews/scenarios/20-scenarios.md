# 20 Production Interview Scenarios

Format: read the scenario, answer out loud, time yourself to 3 minutes.
A good answer covers: what you saw → what you did → what you changed to prevent recurrence.
These are real questions asked in DevOps/SRE interviews at product companies.

---

## SECTION 1 — Kubernetes incidents

### Scenario 1
"Walk me through a time you debugged a CrashLoopBackOff in production.
What was the root cause and what did you add to prevent it happening again?"

Think about: Exercise 1 from chaos/exercises/all-exercises.md

### Scenario 2
"Your deployment is running but users are getting 502 errors only during releases.
Prod is fine between deploys. How do you diagnose this?"

Think about: Exercise 2 — preStop hooks and rolling deploy mechanics

### Scenario 3
"At 2am your pod eviction alert fires. You see 6 pods evicted across 2 nodes.
Walk me through your exact steps from alert to service restored."

Think about: Exercise 3 — disk pressure, evictions, cleanup + prevention

### Scenario 4
"How do you ensure a Kubernetes rolling update never drops below minimum capacity?
What happens if a new pod fails its readiness probe during a rollout?"

Think about: maxUnavailable: 0, readinessProbe, PodDisruptionBudget, rollback trigger

### Scenario 5
"What is the difference between a liveness probe and a readiness probe?
Give me a scenario where you'd need both, and what happens if each fails."

Think about: liveness restarts the container, readiness removes it from load balancer traffic

---

## SECTION 2 — CI/CD and deployments

### Scenario 6
"A developer pushed directly to main. The pipeline ran, image was built,
deployed to staging and prod without a security scan. How do you prevent this?"

Think about: branch protection rules, required status checks, Trivy as required job

### Scenario 7
"Your GitHub Actions pipeline is pushing to ECR and getting AccessDenied.
It was working yesterday. What are the first 3 things you check?"

Think about: OIDC role, ECR policy, token expiry, recent IAM changes

### Scenario 8
"How do you roll back a bad deployment in Kubernetes? What if the rollback itself
fails? What if the issue is in a ConfigMap, not the image?"

Think about: kubectl rollout undo, rollout history, ConfigMap versioning

### Scenario 9
"Walk me through your CI/CD pipeline design. How do you ensure a broken build
in staging never reaches production?"

Think about: test → scan → build → staging deploy → manual gate → prod deploy

### Scenario 10
"What is a canary deployment and when would you use it over a rolling update?
What metrics would you use to decide whether to proceed or rollback?"

Think about: blast radius, error rate check in AnalysisTemplate, Argo Rollouts

---

## SECTION 3 — Terraform and IaC

### Scenario 11
"You run terraform apply and it fails halfway through. When you try again,
it says the state is locked. What do you do? What should you NOT do?"

Think about: Exercise 4 — verify no active apply, force-unlock, inspect state for drift

### Scenario 12
"A teammate manually changed a security group rule in the AWS console to fix
a production issue. How do you handle this from a Terraform perspective?"

Think about: terraform plan shows drift, decision: apply to reconcile or import, runbook

### Scenario 13
"How do you manage Terraform state across multiple environments (dev, staging, prod)?
What are the risks of a single shared state file?"

Think about: separate state keys per environment, workspace vs directory structure, blast radius

### Scenario 14
"What is IRSA and why would you use it instead of storing AWS credentials
in a Kubernetes secret or on the EC2 node?"

Think about: pod-level IAM via service account annotation, no credentials on disk, rotation-free

---

## SECTION 4 — Monitoring and incidents

### Scenario 15
"Your on-call team has started ignoring alerts because there are too many.
Last week a real incident was missed. How do you fix this?"

Think about: Exercise 6 — P95 baseline thresholds, for: 5m duration, severity tiers, inhibit_rules

### Scenario 16
"You get paged at 3am. Grafana shows order-service error rate at 40%.
User-service and notification-service look fine. Walk me through your
first 5 minutes of debugging."

Think about: Exercise 7 — cascade failure, hypothesis before kubectl describe discipline

### Scenario 17
"What are the four golden signals? Give me a concrete example of each
from a microservices platform."

Think about: latency (p95 response time), traffic (req/s), errors (5xx rate), saturation (CPU/memory %)

### Scenario 18
"What is the difference between a metric, a log, and a trace?
When does each one tell you something the others can't?"

Think about: metric=how bad, log=what happened, trace=where in the system

---

## SECTION 5 — Security and architecture

### Scenario 19
"You discover a developer committed an AWS access key to the GitHub repo
3 months ago. The commit is in history. Walk me through your response."

Think about:
  Immediate: rotate the key NOW (assume compromised)
  Investigate: CloudTrail — what was done with that key in 3 months?
  Remediate: remove key from history (git filter-branch or BFG), force all clones to re-fetch
  Prevent: git-secrets pre-commit hook, GitHub secret scanning, move to OIDC

### Scenario 20
"A new microservice needs to read from an S3 bucket. A developer asks you
to give it the same IAM role as the other services because 'it's easier'.
What do you say and what do you do instead?"

Think about:
  Least privilege — each service gets exactly the permissions it needs, nothing more
  IRSA — create a dedicated service account with an annotation pointing to a role
  that has only s3:GetObject on that specific bucket ARN
  Blast radius — if this service is compromised, the attacker only gets S3 read on one bucket
