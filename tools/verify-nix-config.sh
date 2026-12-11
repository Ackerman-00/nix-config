#!/usr/bin/env bash
set -euo pipefail
RUN_ID="${RUN_ID:-}"
RELAY=".opencode-relay.md"
echo "----- VERIFICATION REPORT -----"
[[ -f "$RELAY" ]] || { echo "FAIL: missing relay file"; exit 1; }
[[ -n "$RUN_ID" ]] || { echo "FAIL: RUN_ID not set"; exit 1; }
grep -qx "run_id: $RUN_ID" "$RELAY" || { echo "FAIL: relay run_id mismatch"; exit 1; }
grep -qix "status: complete" "$RELAY" || { echo "FAIL: relay status not complete"; exit 1; }
grep -qx "verified: sudo nixos-rebuild switch --flake /etc/nixos#quietcraft" "$RELAY" || { echo "FAIL: relay has no verified switch line"; exit 1; }
grep -q "^docker: " "$RELAY" || { echo "FAIL: relay has no docker: line for the next run"; exit 1; }
echo "PASS: relay run_id, status, verified and docker line"
grep -qiE "^improve:" "$RELAY" || { echo "FAIL: relay missing improve: line (step 13 continuous improvement pass is mandatory)"; exit 1; }
grep -qiE "^why:" "$RELAY" || { echo "FAIL: relay missing why: line"; exit 1; }
grep -qiE "^skills:" "$RELAY" || { echo "FAIL: relay missing skills: line (step 5 skills audit is mandatory)"; exit 1; }
grep -qiE "^smoke:" "$RELAY" || { echo "FAIL: relay missing smoke: lines (step 11 post-switch smoke is mandatory)"; exit 1; }
echo "PASS: relay improve/why/skills/smoke lines"
bash tools/load-runner-modules.sh --check
bash tools/check-owner-hardware.sh
bash tools/check-skills.sh
bash tools/check-fresh-install.sh
