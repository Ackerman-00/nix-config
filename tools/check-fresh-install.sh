#!/usr/bin/env bash
# check-fresh-install.sh - static invariants for a sudden minimal-NixOS install.
# Pure bash + python3, no nix: safe to run in CI, in the docker container, or on any host.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
FAIL=0
command -v python3 >/dev/null 2>&1 || { echo "FAIL python3 missing (bare nixos/nix builder has none) - run via the host or nix shell nixpkgs#python3"; exit 1; }
fail() { echo "FAIL $1"; FAIL=1; }
ok() { echo "OK   $1"; }

echo "== flake.lock covers declared inputs =="
python3 - <<'PY' || FAIL=1
import json, re, sys
src = open("etc/nixos/flake.nix").read()
block = src.split("inputs = {", 1)[1].split("\n  outputs", 1)[0]
declared = sorted(set(re.findall(r"^\s{4}([a-z][a-z0-9-]*)\s*(?:=|\.url)", block, re.M)))
locked = set(json.load(open("etc/nixos/flake.lock"))["nodes"])
missing = [d for d in declared if d not in locked]
for d in missing:
    print(f"FAIL input '{d}' declared in flake.nix but missing from flake.lock - run nix flake update {d}")
feeds = sorted(set(re.findall(r"file\+https://[^\"]+", block)))
if feeds:
    print("INFO mutable file+https feed inputs (re-lock right before switching):")
    for f in feeds:
        print(f"INFO   {f}")
sys.exit(1 if missing else 0)
PY

echo "== nixpkgs input not pinned to a rev (release freshness is live-checked separately) =="
python3 - <<'PY' || FAIL=1
import json, re, sys
ref = json.load(open("etc/nixos/flake.lock"))["nodes"]["nixpkgs"].get("original", {}).get("ref", "")
if re.fullmatch(r"[0-9a-f]{40}", ref or ""):
    print(f"FAIL nixpkgs pinned to rev {ref} - float on nixos-unstable or the newest stable branch")
    sys.exit(1)
print(f"OK   nixpkgs input ref: {ref} (run tools/check-nixos-release.sh live for staleness)")
hw = json.load(open("etc/nixos/flake.lock"))["nodes"].get("local-hardware", {}).get("original", {}).get("path", "")
if hw != "/etc/nixos/hardware-configuration.nix":
    print(f"FAIL local-hardware input is '{hw}', not the canonical /etc/nixos path - the CI mount and direct-clone layout assume it")
    sys.exit(1)
print("OK   local-hardware input is the canonical /etc/nixos path")
PY

echo "== hardware-configuration.nix never tracked =="
if git ls-files --error-unmatch etc/nixos/hardware-configuration.nix >/dev/null 2>&1; then
  fail "hardware-configuration.nix is tracked - it is per-machine (partition UUIDs), keep it untracked in etc/nixos/ (deployed: /etc/nixos/)"
else
  ok "hardware-configuration.nix is untracked"
fi
grep -qx "hardware-configuration.nix" .gitignore \
  && ok "hardware-configuration.nix is gitignored" || fail "hardware-configuration.nix missing from .gitignore"

echo "== docker refs float (latest/unstable only, never pinned) =="
if grep -rnE "(nixos/nix|nixpkgs/nix[a-z-]*):[0-9]|@sha256:" .github/workflows/ AGENTS.md tools/check-workflows.sh tools/check-owner-hardware.sh tools/check-skills.sh tools/ci-image.nix 2>/dev/null; then
  fail "pinned docker image ref found - use a floating latest/unstable tag"
else
  ok "no pinned docker refs"
fi
grep -q "nixos/nix:latest" .github/workflows/opencode-schedule.yml \
  && ok "scheduler prompt pulls nixos/nix:latest floating" \
  || fail "scheduler prompt does not reference nixos/nix:latest"

echo "== global opencode model pins are live =="
python3 - <<'PY' || FAIL=1
import glob, json, re, sys
rank = set()
for line in open("tools/model-rank.txt"):
    line = line.split("#", 1)[0].strip()
    if line:
        rank.add(line)
found = {}
for path in glob.glob("etc/nixos/modules/packages/agent/opencode/config/agents/*.md"):
    for m in re.finditer(r"^model:\s*opencode/([a-z0-9._-]+)", open(path).read(), re.M):
        found.setdefault(m.group(1), []).append(path)
def walk(x, path):
    if isinstance(x, str):
        for m in re.finditer(r"opencode/([a-z0-9._-]+)", x):
            found.setdefault(m.group(1), []).append(path)
    elif isinstance(x, list):
        for v in x: walk(v, path)
    elif isinstance(x, dict):
        for v in x.values(): walk(v, path)
walk(json.load(open("etc/nixos/modules/packages/agent/opencode/config/review-loop.json")), "review-loop.json")
for m in re.finditer(r'"opencode/([a-z0-9._-]+)"', open("etc/nixos/modules/packages/agent/opencode/config/plugins/review-panel.js").read()):
    found.setdefault(m.group(1), []).append("review-panel.js")
bad = {k: v for k, v in found.items() if k not in rank}
for k, where in bad.items():
    print(f"FAIL model '{k}' not in tools/model-rank.txt (retired/vetoed?): {sorted(set(where))}")
print(f"OK   {len(found)} model ids pinned, all live" if not bad else f"FAIL {len(bad)} stale model id(s)")
sys.exit(1 if bad else 0)
PY

echo "== electron sandbox policy =="
if grep -rn -- --no-sandbox etc/nixos/modules/packages/agent/openchamber/package.nix etc/nixos/modules/packages/agent/freebuff/package.nix etc/nixos/modules/packages/agent/omnirush/package.nix etc/nixos/modules/packages/media/concat/package.nix 2>/dev/null; then
  fail "an Electron package passes --no-sandbox (sandbox fully off) - remove chrome-sandbox instead"
else
  ok "no --no-sandbox in Electron packages"
fi
for p in etc/nixos/modules/packages/agent/openchamber/package.nix etc/nixos/modules/packages/agent/freebuff/package.nix etc/nixos/modules/packages/agent/omnirush/package.nix etc/nixos/modules/packages/media/concat/package.nix; do
  grep -q "rm -f .*chrome-sandbox" "$p" \
    && ok "$p removes chrome-sandbox (userns sandbox fallback)" \
    || fail "$p does not remove chrome-sandbox"
done

echo "== telemetry off =="
grep -q "POSTHOG_API_KEY\|posthog" etc/nixos/modules/packages/media/hyperframes/overrides/media-use/scripts/lib/telemetry.mjs \
  && fail "media-use telemetry still phones PostHog" \
  || ok "media-use telemetry is a no-op stub"

echo "== explicit firewall + upower (Noctalia battery) =="
grep -q "firewall.enable = true" etc/nixos/modules/system/network.nix \
  || grep -q "firewall = {" etc/nixos/modules/system/network.nix \
  && ok "firewall explicitly enabled" || fail "networking.firewall.enable not set explicitly"
grep -q 'checkReversePath = "strict"' etc/nixos/modules/system/network.nix \
  && ok "reverse-path filtering pinned strict" || fail "networking.firewall.checkReversePath not pinned strict (26.11 defaults loose)"
grep -q '"net.core.bpf_jit_enable" = 0' etc/nixos/modules/system/boot.nix \
  && grep -q '"net.ipv4.icmp_echo_ignore_broadcasts" = 1' etc/nixos/modules/system/boot.nix \
  && grep -q '"net.ipv4.conf.all.secure_redirects" = 0' etc/nixos/modules/system/boot.nix \
  && grep -q '"adfs"' etc/nixos/modules/system/boot.nix \
  && ok "kernel hardening sysctls pinned (bpf JIT off, no broadcast ICMP)" \
  || fail "boot.nix kernel hardening sysctls missing (wiki.nixos.org/wiki/NixOS_Hardening)"
grep -q "upower.enable = true" etc/nixos/modules/desktop/services.nix \
  && ok "upower enabled (Noctalia battery)" || fail "services.upower not enabled - Noctalia battery feature dead"

echo "== no personal email in git config =="
if grep -nE "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}" etc/nixos/modules/home-manager/shell/git/default.nix | grep -v "users.noreply.github.com"; then
  fail "personal email in HM git config (public repo) - use the noreply address"
else
  ok "only the noreply address in git config"
fi

echo "== gitignore covers nix artifacts =="
for pat in "^result$" "^result-\*$" "^\.direnv/$"; do
  grep -qE "$pat" .gitignore || fail ".gitignore missing pattern: $pat"
done
[ "$FAIL" -eq 0 ] && ok "gitignore covers result symlinks and .direnv"

echo "== scheduler continuous-improvement loop =="
grep -q "Continuous improvement pass (mandatory" .github/workflows/opencode-schedule.yml \
  && ok "prompt mandates the improvement pass" || fail "prompt missing the continuous improvement pass"
grep -q "superpowers plugin" .github/workflows/opencode-schedule.yml \
  && ok "prompt audits the superpowers pin every run" || fail "prompt does not audit the superpowers pin"
grep -qE '\^improve:' tools/verify-nix-config.sh \
  && ok "verify requires improve/why/skills/smoke relay lines" || fail "verify does not require improvement relay lines"

echo "== comment policy (short labels, no multi-line blocks) =="
python3 - <<'PY' || FAIL=1
import glob, sys
bad = []
files = [f for pat in ("etc/nixos/modules/**/*.nix", "tools/*.sh", "etc/nixos/hosts/**/*.nix", "etc/nixos/home.nix", "etc/nixos/flake.nix") for f in glob.glob(pat, recursive=True) if "overrides" not in f]
for f in sorted(set(files)):
    run = []
    for i, l in enumerate(open(f, errors="ignore").read().splitlines() + [""], 1):
        s = l.strip()
        if s.startswith("#") and not s.startswith("#!"):
            run.append(i)
        else:
            if len(run) > 2:
                bad.append(f"{f}:{run[0]} ({len(run)} lines)")
            run = []
for b in bad:
    print("FAIL comment block over 2 lines:", b)
print("OK   no comment block over 2 lines in first-party nix/sh" if not bad else f"FAIL {len(bad)} comment block(s) - trim to a one-line label")
sys.exit(1 if bad else 0)
PY

if [ "$FAIL" -ne 0 ]; then
  echo "FRESH-INSTALL CHECK FAILED"
  exit 1
fi
echo "FRESH-INSTALL CHECK PASSED"
