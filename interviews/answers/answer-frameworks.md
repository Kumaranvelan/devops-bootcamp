# Interview Answer Frameworks

Don't memorise scripts. Memorise the thinking pattern.
Every answer you give should sound like you lived it — because you did, in this project.

---

## The STAR-OPS framework (for incident questions)

Situation  — what was the system state when it went wrong
Trigger    — what caused the failure (the actual root cause, not the symptom)
Action     — exactly what you did, in order, to diagnose and fix
Result     — how long it took, what was restored, what the user impact was
Hardening  — what you added so it can never happen silently again

Example for CrashLoopBackOff:
  S: Order service in production started restarting every 30 seconds after a deploy
  T: A ConfigMap was updated but the new env var name didn't match what the code expected
  A: kubectl logs --previous showed "Cannot read env DB_HOST", checked ConfigMap, found
     the variable was renamed to DATABASE_HOST in the last Terraform apply.
     Fixed the ConfigMap, restarted — pods came up clean in 2 minutes
  R: Service down ~6 minutes. No data loss. Caught before peak traffic
  H: Added a pre-deploy ConfigMap validation step in CI that verifies all required
     env vars are present before the deploy job runs

---

## The "why not the easy way" framework (for architecture questions)

Interviewers often ask why you chose something over an alternative.
Pattern: acknowledge the simpler option, explain the specific risk it creates, show you
chose the harder option because the risk was real, not theoretical.

Example — IRSA vs credentials in a secret:
  "We could store AWS credentials as a K8s secret and mount them into the pod.
   That works. The problem is secrets in K8s are base64-encoded, not encrypted at rest
   by default, any pod that can read secrets in that namespace gets the credentials,
   and rotation means updating the secret and restarting all pods.
   With IRSA, the credentials never exist — the pod gets a short-lived token from AWS STS,
   rotation is automatic, and the permissions are scoped to that specific service account.
   It's more setup but the blast radius of a compromised pod is much smaller."

---

## The "I don't know but here's how I'd find out" framework

For questions where you genuinely don't know the answer.
Never bluff. Interviewers respect intellectual honesty more than a wrong confident answer.

Pattern:
  "I haven't dealt with that specific scenario, but my approach would be:
   1. [what I'd look at first]
   2. [what tool/command I'd use]
   3. [how I'd know when I'd found the answer]
   Then I'd document what I found so the team has a runbook for next time."

---

## The "what I've actually done" anchor

Every answer should be anchored to something you did in this project.
If you built it, broke it, and fixed it — you own it. Say that.

Examples:
  "In my project I set up..."
  "When I was doing the chaos exercise for disk pressure I..."
  "I actually hit this exact issue with Terraform state locking when..."
  "I read the Cloudflare postmortem and applied the lesson by adding..."

This is what separates you from candidates who only read documentation.

---

## Salary / seniority framing

When asked what level you're applying for or what salary you expect:
  Don't anchor low by apologising for "only" 2 years experience.
  Frame around what you can own:
  "I'm looking for a role where I can own infrastructure end-to-end —
   not just execute tickets. I've built a full production-grade platform
   covering EKS, Terraform, CI/CD, monitoring, and security, and I'm
   comfortable being on-call and taking production ownership from day one."

---

## Red flags to avoid in interviews

- "I mostly followed tutorials" → say "I built X and when it broke I debugged it by..."
- "I know the concept but haven't done it" → do the chaos exercise first, then say you have
- "We used to do it differently at my old job" → focus on what YOU did, not the team
- Vague answers: "I would check the logs" → specific: "I'd run kubectl logs --previous
  to see what the container output was before the crash, then kubectl describe to
  check the Events section for scheduling or image pull issues"
- Saying you fixed it without saying what you added to prevent recurrence
  Every incident answer must end with the hardening step
