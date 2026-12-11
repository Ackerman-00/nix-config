# quietcraft

NixOS flake for `quietcraft`: one x86_64-linux machine, Umbriel compositor,
Noctalia shell.

Host `quietcraft` · user `ackerman` · stateVersion `26.11`

## Install

The config is cloned directly into `/etc/nixos` — the checkout *is* the
system configuration, so `nixos-rebuild`/`nh` defaults and the absolute
`local-hardware` input path all resolve in place. No second copy and no
symlink (Nix mishandles flake paths reached through symlinked directories).

```sh
nix-shell -p git --extra-experimental-features 'nix-command flakes'

# keep the installer's hardware config aside: it is machine-specific
# (partition UUIDs differ per install) and is never committed
sudo mv /etc/nixos/hardware-configuration.nix /tmp/hardware-configuration.nix
sudo rm -rf /etc/nixos

sudo git clone https://github.com/Ackerman-00/nix-config /etc/nixos
sudo mv /tmp/hardware-configuration.nix /etc/nixos/hardware-configuration.nix

sudo nix --extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true flake update local-hardware --flake /etc/nixos

sudo nixos-rebuild switch --flake /etc/nixos#quietcraft \
  --extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true

sudo passwd ackerman
```

`hardware-configuration.nix` sits at the repo root, untracked (gitignored):
regenerate it on the target machine (`nixos-generate-config`) whenever the
partition layout changes — never copy it from another install, and never
commit the CI stub (`tools/ci-hardware.nix`) over it.
`stateVersion` is the ISO release of the first install and never changes.
`/etc/nixos#quietcraft` reads the committed tree, so commit before a
rebuild. The tree is root-owned; edit with `sudo` (your git
`safe.directory` for `/etc/nixos` is already set by the HM git module).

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
