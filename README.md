# DevOps Bootcamp — Bridge the Gap Project

## What this project is

A single project that gives you hands-on reps across every gap a 2-year DevOps engineer has.
Not a tutorial. Not documentation. A workout.

You build → you break → you fix → you get interviewed on it.

---

## What's inside

```
services/          3 Node.js microservices (user, order, notification)
infra/
  terraform/       AWS + GCP infra — VPC, EKS, GKE, ECR, IAM
  k8s/             Kubernetes manifests — Deployments, HPA, RBAC, Ingress
platform/
  ci-cd/           GitHub Actions + GitLab CI pipelines
  monitoring/      Prometheus, Grafana dashboards, AlertManager rules
  security/        Trivy, Network Policies, External Secrets, ArgoCD
chaos/
  exercises/       8 structured break-it-fix-it scenarios
  scripts/         Chaos injection scripts — run these to break things
postmortems/       5 real incident analyses + what you should learn from each
interviews/
  scenarios/       20 production-based interview scenarios
  answers/         Framework answers — not scripts, thinking patterns
docs/              Phase guides, error runbook, cheatsheet
```

---

## How to approach this

### The mindset
Every phase has 3 parts:
1. BUILD — set it up following the phase guide
2. BREAK — run the chaos script for that phase
3. FIX — diagnose and fix under a self-imposed timer

The timer is not optional. Pressure is the point.

### Phase order

| Phase | Topic | Time | Chaos exercise |
|-------|-------|------|----------------|
| 1 | Containerise + local stack | Week 1 | chaos/exercises/01-container-chaos.md |
| 2 | CI/CD pipelines | Week 2 | chaos/exercises/02-pipeline-chaos.md |
| 3 | Kubernetes on EKS/GKE | Week 3-4 | chaos/exercises/03-k8s-chaos.md |
| 4 | Terraform IaC | Week 5-6 | chaos/exercises/04-terraform-chaos.md |
| 5 | Observability | Week 7-8 | chaos/exercises/05-observability-chaos.md |
| 6 | Security | Week 9-10 | chaos/exercises/06-security-chaos.md |
| 7 | Advanced — GitOps + Canary | Week 11-12 | chaos/exercises/07-advanced-chaos.md |

### After each phase
- Read the postmortem in postmortems/ that matches the phase
- Do the interview scenarios in interviews/scenarios/ for that phase
- Answer them out loud — time yourself to 3 minutes per answer

### The finish line
By week 12 you will have:
- Built and broken a production-grade 3-service platform
- Debugged 8 real failure classes under time pressure
- Read 5 real incident reports and mapped them to your own setup
- Answered 20 production interview questions with real examples from your own work
- A public GitHub repo to show in every interview

---

## Prerequisites
- AWS account + GCP account (free tier covers most of this)
- Docker Desktop running locally
- kubectl, terraform, helm installed
- GitHub account for CI/CD

Start here: docs/phase-guides/01-containerise.md
