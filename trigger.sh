#!/usr/bin/env bash
# Trigger workflow Redroid Phone + tunggu selesai + unduh hasil tes.
# Pemakaian: GH_TOKEN=<personal-access-token> ./trigger.sh <owner/repo> <apk_url> [wait_seconds] [live]
#   - Token butuh scope: repo + workflow. Buat di GitHub -> Settings -> Developer settings
#     -> Personal access tokens -> Tokens (classic).
#   - live: true/false — true = sesi tmate (SSH) sesudah tes.
set -euo pipefail

REPO="${1:?isi owner/repo, misal dimaz/redroid-phone}"
APK_URL="${2:?isi URL APK}"
WAIT="${3:-45}"
LIVE="${4:-false}"
: "${GH_TOKEN:?GH_TOKEN belum di-set}"

API="https://api.github.com/repos/${REPO}"
AUTH=(-H "Authorization: Bearer ${GH_TOKEN}" -H "Accept: application/vnd.github+json")

echo "== trigger workflow =="
curl -sS -X POST "${AUTH[@]}" "${API}/actions/workflows/redroid-phone.yml/dispatches" \
  -d "{\"ref\":\"main\",\"inputs\":{\"apk_url\":\"${APK_URL}\",\"wait_seconds\":\"${WAIT}\",\"live\":${LIVE}}}"
echo "terkirim, nunggu run muncul..."
sleep 15

RUN_ID=""
for _ in $(seq 1 20); do
  RUN_ID=$(curl -sS "${AUTH[@]}" "${API}/actions/workflows/redroid-phone.yml/runs?per_page=1" \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['workflow_runs'][0]['id'])" 2>/dev/null || true)
  [ -n "$RUN_ID" ] && break
  sleep 10
done
[ -z "$RUN_ID" ] && { echo "run tidak ketemu" >&2; exit 1; }
echo "run id: $RUN_ID"

echo "== nunggu selesai (maks ~6 jam) =="
while true; do
  STATUS=$(curl -sS "${AUTH[@]}" "${API}/actions/runs/${RUN_ID}" \
    | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['status']+'/'+str(d['conclusion']))")
  echo "status: $STATUS"
  case "$STATUS" in
    completed/*) break ;;
  esac
  sleep 60
done

echo "== unduh hasil tes =="
export GH_TOKEN
gh run download "$RUN_ID" --repo "$REPO" --dir ./hasil-tes 2>/dev/null \
  || gh run download "$RUN_ID" --repo "$REPO" -n hasil-tes --dir ./hasil-tes
ls -lh ./hasil-tes/hasil-tes/ 2>/dev/null || ls -lh ./hasil-tes/
cat ./hasil-tes/hasil-tes/verdict.txt 2>/dev/null || cat ./hasil-tes/verdict.txt 2>/dev/null || true
