#!/usr/bin/env bash
# check-nixos-release.sh - live check: which NixOS release is newest, and does this
# flake track it? Nothing about the release is hardcoded here: candidates are
# derived from system.stateVersion and probed against channels.nixos.org, where
# an unreleased channel answers 404 (verified: nixos-27.05, 2026-12-11).
#
# system.stateVersion NEVER changes (it records the first-install release).
# What must float is the nixpkgs input: either nixos-unstable, or exactly the
# newest stable release branch. A pinned release branch older than the newest
# stable, a pinned nixpkgs rev, or a stateVersion from the future all fail.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2

state_version=$(grep -oE 'stateVersion = "[0-9]+\.[0-9]+"' hosts/quietcraft/default.nix | head -n 1 | grep -oE '[0-9]+\.[0-9]+')
[ -n "$state_version" ] || { echo "FAIL could not read system.stateVersion"; exit 1; }

read -r input_ref locked_date <<<"$(python3 - <<'PY'
import datetime, json
n = json.load(open("flake.lock"))["nodes"]["nixpkgs"]
orig = n.get("original", {})
ref = orig.get("ref") or orig.get("url") or "?"
date = datetime.datetime.fromtimestamp(n["locked"]["lastModified"], datetime.timezone.utc).date()
print(ref, date)
PY
)"

next_release() {
  local yy=${1%%.*} mm=${1##*.}
  if [ "$mm" = "11" ]; then echo "$((yy + 1)).05"; else echo "$yy.11"; fi
}
ver_gt() { # 1 if $1 > $2 (YY.MM tuples)
  [ "${1%%.*}" -gt "${2%%.*}" ] || { [ "${1%%.*}" -eq "${2%%.*}" ] && [ "${1##*.}" -gt "${2##*.}" ]; }
}
probe() { curl -sSL --max-time 20 -o /dev/null -w "%{http_code}" "https://channels.nixos.org/nixos-$1"; }

latest=$state_version
for _ in 1 2 3; do
  cand=$(next_release "$latest")
  code=$(probe "$cand")
  echo "probe nixos-$cand: HTTP $code"
  [ "$code" = "200" ] || break
  latest=$cand
done
echo "latest stable NixOS release (live): $latest"
echo "system.stateVersion (never changes): $state_version"
echo "nixpkgs input ref: $input_ref (locked $locked_date)"

fail=0
if ver_gt "$state_version" "$latest"; then
  echo "FAIL stateVersion $state_version is newer than the newest stable release $latest"
  fail=1
fi
case "$input_ref" in
  nixos-unstable)
    echo "OK   nixpkgs floats on nixos-unstable - always current; read the $latest release notes before updating (see AGENTS.md Release tracking)"
    ;;
  nixos-[0-9]*.[0-9]*)
    branch=${input_ref#nixos-}
    if [ "$branch" = "$latest" ]; then
      echo "OK   nixpkgs pinned to newest stable branch nixos-$branch"
    else
      echo "FAIL nixpkgs pinned to stale release branch nixos-$branch, newest stable is $latest - bump the input ref, flake update, and follow the migration protocol"
      fail=1
    fi
    ;;
  *)
    echo "FAIL nixpkgs input ref '$input_ref' is not a floating branch - never pin a rev or old release in flake.nix"
    fail=1
    ;;
esac

if [ "$fail" -ne 0 ]; then
  echo "NIXOS RELEASE CHECK FAILED"
  exit 1
fi
echo "NIXOS RELEASE CHECK PASSED"
