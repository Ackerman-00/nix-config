# quietcraft

NixOS flake for `quietcraft`: one x86_64-linux machine, Umbriel compositor,
Noctalia shell.

Host `quietcraft` · user `ackerman` · stateVersion `26.11`

## Install

One checkout, one canonical path: the repo lives in `~/nix-config` and
`/etc/nixos` is a symlink to it, so `nixos-rebuild`/`nh` defaults and the
absolute `local-hardware` input path all resolve to the same tree. Never
keep two copies in sync.

```sh
nix-shell -p git --extra-experimental-features 'nix-command flakes'

git clone https://github.com/Ackerman-00/nix-config ~/nix-config

# the installer's hardware config stays at the repo root, untracked
sudo cp /etc/nixos/hardware-configuration.nix ~/nix-config/
sudo rm -rf /etc/nixos
sudo ln -s /home/ackerman/nix-config /etc/nixos

sudo nix --extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true flake update local-hardware --flake /etc/nixos

sudo nixos-rebuild switch --flake /etc/nixos#quietcraft \
  --extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true

sudo passwd ackerman
```

`hardware-configuration.nix` sits at the repo root, untracked (gitignored).
`stateVersion` is the ISO release of the first install and never changes.
`/etc/nixos#quietcraft` reads the committed tree, so commit before a
rebuild. If a root-run switch rewrites `flake.lock` as root, hand it back
with `sudo chown ackerman:users ~/nix-config/flake.lock`.

## Daily

```sh
nh os switch      # rebuild
nh os test        # build + activate, no boot entry
nh clean all      # prune generations
```

## Layout

```
flake.nix                inputs, outputs, checks, cachix substituters
hosts/quietcraft/        root module
home.nix                 home-manager entry point
docs/                    research notes (not imported by the flake)
modules/
  system/                nix settings, boot, network, locale, users, maintenance
  desktop/               greeter, fonts, services, noctalia, umbriel
  browsers/              helium (vendored), firefox, brave-origin
  shell/                 zsh tooling, neovim
  home-manager/          shell, programs
  packages/
    agent/               skills, opencode, neurakeep, openchamber, freebuff,
                         omnirush, ollama, cline
    media/               hyperframes, concat, craft-launcher, tts
    mcp/                 youtube transcript + playwright, blender
    packages-*.nix       flat groups: apps, desktop, dev, gaming, kankan, utils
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
