# Real Postmortems — Read One Per Phase

After each phase, read the matching postmortem. Ask yourself:
"Would my setup have caught this? How would I have debugged it?"

---

## Postmortem 1 — AWS S3 us-east-1 Outage (2017)
Read after: Phase 4 (Terraform)
Source: aws.amazon.com/message/41926

WHAT HAPPENED:
An engineer running a debug command against the S3 billing system mistyped the number
of servers to remove. The command took down a larger set of S3 subsystems than intended,
including index subsystems. S3 was unavailable in us-east-1 for ~4 hours.
A huge portion of the internet went down with it.

ROOT CAUSE:
A runbook command had no guard against entering the wrong number.
One typo. Four hours of downtime. No way to quickly restart the removed capacity
because those systems hadn't been fully restarted in years.

WHAT YOU SHOULD TAKE FROM THIS:
1. Runbooks must have dry-run mode. Any script that touches production resources needs:
   --dry-run flag that prints what it WOULD do without doing it
2. Blast radius limits. Commands that affect infra should take a max-count parameter
   and refuse to proceed beyond it without extra confirmation
3. Recovery must be practiced. If you've never actually restored from a backup or
   restarted a critical system, you don't know how long it takes
4. Single-region dependency is a single point of failure. If your app only runs in
   ap-south-1 and that region has an issue, you're down

APPLY TO YOUR PROJECT:
- Add --dry-run to chaos/scripts/disk-cleanup.sh and ecr-cleanup.sh
- Test restoring your EKS cluster from scratch using only Terraform (time it)
- Add prevent_destroy = true to your S3 state bucket in Terraform

---

## Postmortem 2 — GitHub October 21 2018 (24h degraded service)
Read after: Phase 3 (Kubernetes)
Source: github.blog/2018-10-30-oct21-post-incident-analysis

WHAT HAPPENED:
A 43-second network partition between GitHub's US East Coast data centre and its
primary database caused MySQL replication to fall behind. When connectivity was
restored, an automated system attempted to fail back to the original primary — but
the replica was now ahead in some writes. This caused data inconsistency, and GitHub
spent ~24 hours in degraded state resolving it.

ROOT CAUSE:
Automated failback without human verification. The system assumed the original
primary was still "better" after a partition healed — but it wasn't.

WHAT YOU SHOULD TAKE FROM THIS:
1. Automated failover is dangerous without human-in-the-loop for failback
   Failing over can be automated. Failing back should require a human.
2. 43 seconds of network partition caused 24 hours of consequences
   Brief disruptions in distributed systems have disproportionate downstream effects
3. Rollback is not always safe. Sometimes the "rollback" causes more damage.
   Know when to roll forward instead of rolling back.

APPLY TO YOUR PROJECT:
- In your CI pipeline: auto-rollback on failed health check is fine.
  But add a Slack notification BEFORE rolling back so a human knows it happened.
- Practice: kill a pod during a deploy and verify the rollback is safe, not just fast.
- Your ArgoCD selfHeal=true is powerful — also dangerous if it reverts a hotfix you
  applied manually during an incident. Know when to pause sync.

---

## Postmortem 3 — Cloudflare Deploy Took Down 19 Data Centres (2019)
Read after: Phase 2 (CI/CD)
Source: blog.cloudflare.com/details-of-the-cloudflare-outage-on-july-2-2019

WHAT HAPPENED:
A new WAF rule with a poorly written regex caused 100% CPU on every machine
running Cloudflare's WAF globally — simultaneously. The regex had catastrophic
backtracking. Traffic dropped by 80% globally for 27 minutes.

ROOT CAUSE:
A rule was deployed to all data centres at once with no staged rollout.
One bad regex hit all 19 data centres simultaneously.

WHAT YOU SHOULD TAKE FROM THIS:
1. Never deploy to 100% of production at once
   Canary → 5% → 20% → 100% is not just best practice, it's the difference
   between a 5% incident and a 100% incident
2. CPU-based auto-rollback should have fired immediately
   Their monitoring did detect the CPU spike — but the automated rollback
   wasn't fast enough because the rollback itself needed the same compute
3. Test changes in staging under realistic load, not just functional testing
   A regex that works in unit tests can destroy production under real traffic patterns

APPLY TO YOUR PROJECT:
- Phase 7 Argo Rollouts canary is the direct answer to this postmortem
- Add a CPU alert with for: 1m (shorter than usual) specifically for deploy windows
- Your staging environment must have load running when you deploy to it — not idle

---

## Postmortem 4 — Atlassian Deleted 400 Customers for 2 Weeks (2022)
Read after: Phase 4 (Terraform)
Source: atlassian.com/engineering/april-2022-outage-update

WHAT HAPPENED:
Atlassian ran a script to deactivate a legacy app for ~20 sites.
The script was given the wrong list — it ran against ~400 production sites instead,
permanently deleting them. It took up to 14 days to restore some customers.

ROOT CAUSE:
A script ran against the wrong input data with no validation step.
No dry-run. No "are you sure". No blast radius limit.
Restore process was untested and took far longer than expected.

WHAT YOU SHOULD TAKE FROM THIS:
1. Restoration SLA is meaningless if you've never tested it
   Atlassian had backups. Restoration took 14 days because the process
   was never actually run at scale.
2. Scripts that delete things need: dry-run mode, explicit confirmation,
   input validation, blast radius limits, and a second pair of eyes
3. "We have backups" is not a disaster recovery plan
   "We have tested our restore process under realistic conditions" is.

APPLY TO YOUR PROJECT:
- Add dry-run to every chaos script in this project before the real run
- Time a full restore drill: delete your EKS cluster and rebuild from Terraform + ECR
- Write the restore steps in docs/ BEFORE you need them, not during the incident

---

## Postmortem 5 — Knight Capital $440M Loss in 45 Minutes (2012)
Read after: Phase 2 (CI/CD)
Source: SEC Release 34-70694

WHAT HAPPENED:
Knight Capital deployed new trading software to 7 of their 8 production servers.
One server still had old code (a flag was repurposed). The old code triggered
8 million unintended stock trades in 45 minutes, costing $440 million.
The company was effectively destroyed.

ROOT CAUSE:
Partial deployment — not all servers got the new code.
A feature flag was reused without removing the old behaviour.
No automated verification that all servers were on the same version.

WHAT YOU SHOULD TAKE FROM THIS:
1. Deployments must be atomic — all pods on the new version or none
   Kubernetes rolling updates handle this — but only if maxUnavailable=0 and
   you verify rollout status before considering the deploy complete
2. Feature flags that are "no longer used" must be explicitly deleted
   Dead code with special meaning is a time bomb
3. Always verify version consistency across all instances after a deploy
   Add a post-deploy check: all pods running expected image SHA

APPLY TO YOUR PROJECT:
- Add this post-deploy verification step to your GitHub Actions pipeline:
    kubectl get pods -n foodapp -o jsonpath='{.items[*].spec.containers[0].image}'
    # verify all show the same SHA
- Your kubectl rollout status already handles the "wait for all pods" part
- Never reuse environment variable names or feature flag keys
