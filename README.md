# Fuchka Express Locks

**Fuchka Express** is now cloud-native across the city. This repo is the **hardened, mission‑ready copy** of the project for Module 15 (DevSecOps) — i.e., the four required outcomes:

| # | Mission | Where it lives here | Status |
|---|---|---|---|
| 1 | **No leaked secrets** – scan history and block new secrets; never commit credentials | `.pre-commit-config.yaml`, `app/.env.example` (placeholders only), `scripts/secret-scan.sh` | ✅ clean history scan, rotation recorded, and fake-secret commit blocked |
| 2 | **Kitchen rules written as code** – policies (OPA / Conftest style) over Dockerfile, Compose, Terraform, K8s manifests | `terraform/cluster/`, `terraform/kubernetes/`, `terraform/observability/`, `policies/kitchen.rego` *(starter below)* | ⏳ scaffolding ready |
| 3 | **AI food inspector on every push** – an AI reviewer runs on each push/PR (Copilot / CodeReview bot) | `.github/workflows/code-review.yml` *(template, enabled by setting up Copilot code‑review in repo settings)* | ⏳ scaffolding ready |
| 4 | **Proof that the food tastes right before it leaves the kitchen** – CI test gate: unit tests + compose smoke check + HPA load test must pass before deploy | `ci.yml` (tests on push & PR), `scripts/hpa-load-test.sh`, `Jenkinsfile` (multibranch pipeline) | ✅ baseline in place |

## What was copied from `muntaseri/Fuchka-express-cloudnative`

- `app/` — backend (Node/Postgres), frontend (React/Nginx), docker‑compose, Jenkinsfiles
- `terraform/cluster/`, `terraform/kubernetes/`, `terraform/observability/` — EKS control plane, worker nodes, CloudWatch agent, S3 state buckets
- `scripts/hpa-load-test.sh`, `scripts/evidence/kubectl-get-hpa-watch.txt`
- `.dockerignore`, `.env.example`, `Jenkinsfile`, `Jenkinsfile.remove`
- `.gitignore` (excludes `node_modules/`, `*.key`, `*.pem`, `*.tfvars`, `*.tfstate*`, `*.zip`, `.terraform/`)
- Starter policy set: `policies/kitchen.rego` (Mission 2)

> ⚠️ **Important:** The sibling folder `fuchka-express-devops/` contained previously leaked credentials. All secrets have been rotated; never copy that folder into this repo. This repo starts clean.

## Running the app locally

```sh
export TF_STATE_BUCKET='your-terraform-state-bucket'
export AWS_REGION='us-east-1'

cd app/backend
npm ci
npm test          # unit tests (2 passed)
docker compose up -d   # start frontend:8080, backend:3000, postgres
```

Health checks:
- `http://127.0.0.1:8080/health` → `/api/status` → `/health` (backend)

## CI / Test Gate (mission 4)

The `ci.yml` workflow runs on every push and pull request:

1. **Unit tests** — `npm ci && npm test` inside `app/backend` (fails the build if a test breaks).
2. **Smoke test (the "food tasting")** — brings up the stack with `docker compose up -d`, waits for both `/health` and `/api/status` to respond, then closes the stack.
3. **Load test** — `scripts/hpa-load-test.sh` (5 min at concurrency 50) verifies the app scales during rush periods.

See `Jenkinsfile` for the multibranch pipeline (60‑min timeout, 10 retained builds, branch‑gated Push/Deploy).

## Mission 1: Secret Vault evidence

- Initial redacted scan, which identified the credential that was rotated: [Gitleaks report](reports/gitleaks-initial-redacted.json).
- Final full-history scan after cleanup: [Gitleaks report (0 findings)](reports/gitleaks-report.json).
- Rotation record: [secret_rotated.md](secret_rotated.md). It contains no credential values.
- Run `scripts/secret-scan.sh` to scan repository history. The Gitleaks pre-commit hook is configured in [.pre-commit-config.yaml](.pre-commit-config.yaml).

![Pre-commit Gitleaks blocks a fake secret; the GitHub username is visible.](screenshots/git-leak.jpg)

Terraform's S3 backend requests encryption at rest with `encrypt = true`. State can contain sensitive resource values, so the state bucket must also block public access and restrict access to authorized IAM principals. Keep backend credentials outside the repository.

## Next steps (missions 2–3)

- Add OPA / Conftest policies (`policies/kitchen.rego`) and run them against `terraform/` and `Dockerfile`s.
- Enable GitHub Copilot / Code Review bots for "AI food inspector" on every push/PR.
- Implement the full DORA metrics table once real build/deployment history exists.

---

*Generated for Module 15 – DevSecOps hardening of Fuchka Express.*
