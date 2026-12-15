#!/usr/bin/env bash
# Regenerate artifacts
# Keep the hyperframes owner
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../../.." && pwd)
export PATH="/nix/var/nix/profiles/default/bin:$PATH"

if ! command -v python3 >/dev/null 2>&1; then
  exec nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#python3 --command bash "$root/etc/nixos/modules/packages/agent/skills/generate.sh" "$@"
fi

skills=$(nix --extra-experimental-features 'nix-command flakes' --accept-flake-config \
  build --no-link --print-out-paths "$root/etc/nixos#hyperframes-skills" | tail -1)

python3 "$root/etc/nixos/modules/packages/agent/skills/generate.py" \
  --hyperframes-dir "$skills/skills" \
  "$@"
