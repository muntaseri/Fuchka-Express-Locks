#!/usr/bin/env bash
# Mission 1: scan the whole repository history for secrets and write a report.
# Usage: scripts/secret-scan.sh [--json|--sarif] [report-path]
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPORT_DIR="${REPO_ROOT}/reports"
FORMAT="${1:---json}"
OUT="${2:-${REPORT_DIR}/gitleaks-report.json}"
mkdir -p "${REPORT_DIR}"

if ! command -v gitleaks >/dev/null 2>&1; then
  echo "gitleaks is not installed. Install it first: brew install gitleaks" >&2
  exit 2
fi

cd "${REPO_ROOT}"

# Scan the entire git history (all refs), not just the working tree.
if [[ "${FORMAT}" == "--sarif" ]]; then
  OUT="${2:-${REPORT_DIR}/gitleaks-report.sarif}"
  gitleaks detect \
    --source . \
    --config .gitleaks.toml \
    --report-format sarif \
    --report-path "${OUT}" \
    --redact \
    --no-banner \
    --exit-code 0
else
  gitleaks detect \
    --source . \
    --config .gitleaks.toml \
    --report-format json \
    --report-path "${OUT}" \
    --redact \
    --no-banner \
    --exit-code 0
fi

VIOLATIONS=$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "${OUT}" 2>/dev/null || echo 0)
echo "Secret scan complete: ${VIOLATIONS} finding(s) written to ${OUT}"

if [[ "${VIOLATIONS}" -gt 0 ]]; then
  echo "FAIL: secrets detected. Rotate them and remove them from history before merging."
  exit 1
fi
echo "PASS: no secrets detected."
