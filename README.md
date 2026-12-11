# quietcraft

NixOS flake for `quietcraft`: one x86_64-linux machine, Umbriel compositor,
Noctalia shell.

Host `quietcraft` · user `ackerman` · stateVersion `26.11`

## Install

The system flake lives in `etc/nixos/` in this repo and deploys to the
canonical `/etc/nixos/` on the target — one subtree to sync, no duplicate
copy to drift and no symlinked flake dir (Nix mishandles those).

```sh
nix-shell -p git rsync --extra-experimental-features 'nix-command flakes'

git clone https://github.com/Ackerman-00/nix-config ~/nix-config

# deploy the flake subtree; the installer's hardware file stays only at
# /etc/nixos/hardware-configuration.nix (per-machine partition UUIDs,
# untracked, never synced from the repo, never committed)
sudo rsync -a --exclude hardware-configuration.nix ~/nix-config/etc/nixos/ /etc/nixos/
sudo rm -f /etc/nixos/configuration.nix

sudo nix --extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true flake update local-hardware --flake /etc/nixos

sudo nixos-rebuild switch --flake /etc/nixos#quietcraft \
  --extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true

sudo passwd ackerman
```

Regenerate the hardware file on the target (`nixos-generate-config`)
whenever the partition layout changes — never copy it from another
install, and never commit the CI stub (`tools/ci-hardware.nix`) over it.
`stateVersion` is the ISO release of the first install and never changes.
Commit in the repo, sync `etc/nixos/` across, then rebuild:
`/etc/nixos#quietcraft` reads the deployed tree. Edit in the repo, not in
the deployed copy (your git `safe.directory` for `/etc/nixos` is already
set by the HM git module for the times you must).

## Daily

```sh
sudo rsync -a --exclude hardware-configuration.nix etc/nixos/ /etc/nixos/
nh os switch      # rebuild (reads the deployed /etc/nixos)
nh os test        # build + activate, no boot entry
nh clean all      # prune generations
```

## Layout

```
etc/nixos/               the system flake (deploys to /etc/nixos/)
  flake.nix              inputs, outputs, checks, cachix substituters
  hosts/quietcraft/      root module
  home.nix               home-manager entry point
  modules/
    system/              nix settings, boot, network, locale, users, maintenance
    desktop/             greeter, fonts, services, noctalia, umbriel
    browsers/            helium (vendored), firefox, brave-origin
    shell/               zsh tooling, neovim
    home-manager/        shell, programs
    packages/
      agent/             skills, opencode, neurakeep, openchamber, freebuff,
                         omnirush, ollama, cline
      media/             hyperframes, concat, craft-launcher, tts
      mcp/               youtube transcript + playwright, blender
      packages-*.nix     flat groups: apps, desktop, dev, gaming, kankan, utils
docs/                    research notes (not imported by the flake)
tools/                   scheduler + CI checks (run from the repo root)
.github/, .opencode/     scheduler workflow + its skills
```

Every module is gated by `my.<name>.enable` and defaults to on, except
`my.firefox`, `my.cline` and `my.mcp.<server>.enable` (opt-in MCP servers).

## Checks

```sh
nix flake check
nix fmt $(git ls-files '*.nix')
nix flake update          # bump every input
bash tools/check-nixos-release.sh   # live: newest stable release vs this flake's input
```

The nixpkgs input floats on `nixos-unstable`; nothing release-specific is
hardcoded except `stateVersion` (the first-install release, which never
changes). When a new stable release lands, read its release-notes
incompatibilities and cross-check this repo before updating — see
"Release tracking" in AGENTS.md.
