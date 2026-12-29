# Mission 1: Secret Vault evidence

## Results

- The initial redacted Gitleaks scan reported one credential finding. The exposed GitHub token was revoked, and the AWS key was disabled/rotated. No credential values are included in this report.
- The flagged commit was local-only. Its local `main` reference was reset to the clean `origin/main` before rescanning.
- The final Gitleaks scan checked four commits and reported zero findings. See [reports/gitleaks-report.json](reports/gitleaks-report.json).
- The pre-commit Gitleaks hook blocked a commit containing a synthetic database-password canary. See [screenshots/git-leak.jpg](screenshots/git-leak.jpg).
- Rotation details are recorded in [secret_rotated.md](secret_rotated.md), without secret values.

## Evidence

- Initial redacted scan: [reports/gitleaks-initial-redacted.json](reports/gitleaks-initial-redacted.json)
- Final clean scan: [reports/gitleaks-report.json](reports/gitleaks-report.json)
- Pre-commit block: [screenshots/git-leak.jpg](screenshots/git-leak.jpg)
- Rotation record: [secret_rotated.md](secret_rotated.md)
