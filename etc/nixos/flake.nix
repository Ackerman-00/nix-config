{
  description = "NixOS Optimized Flake";

  nixConfig = {
    extra-substituters = [ "https://umbriel.cachix.org" ];
    extra-trusted-public-keys = [
      "umbriel.cachix.org-1:JfNq/2yg2S6D6z4Z2dVSZrZlDPQTKtexB6GAVLD98nw="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    #umbriel cachix: own nixpkgs pin keeps cache hits - never follows
    umbriel.url = "github:noctalia-dev/umbriel/cachix";

    concat-manifest = {
      url = "file+https://github.com/jub0t/Concat/releases/latest/download/manifest.json";
      flake = false;
    };

    omnirush-feed = {
      url = "file+https://github.com/omnirush-ai/omnirush-gui/releases/latest/download/latest-linux.yml";
      flake = false;
    };

    freebuff-feed = {
      url = "file+https://freebuff.com/api/desktop/updates/linux-x64-deb/latest-linux.yml";
      flake = false;
    };

    blender-mcp-src = {
      url = "github:ahujasid/mcp-for-blender/b4b723bbe1f26c3c24ac14802c31eabddc50b0d9";
      flake = false;
    };

    mcp-youtube-transcript-src = {
      url = "git+https://github.com/jkawamoto/mcp-youtube-transcript.git?ref=refs/tags/v0.8.7";
      flake = false;
    };

    hyperframes-src = {
      url = "git+https://github.com/heygen-com/hyperframes.git?rev=d4f52d7c965bf3d2498e54a67f3e7c8ed4763a6e";
      flake = false;
    };

    hyperframes-npm = {
      url = "file+https://registry.npmjs.org/-/package/hyperframes/dist-tags";
      flake = false;
    };

    superpowers-src = {
      url = "github:obra/superpowers";
      flake = false;
    };

    kokoro-pypi = {
      url = "file+https://pypi.org/pypi/kokoro-onnx/json";
      flake = false;
    };

    torch-pypi = {
      url = "file+https://pypi.org/pypi/torch/json";
      flake = false;
    };

    transformers-pypi = {
      url = "file+https://pypi.org/pypi/transformers/json";
      flake = false;
    };

    neurakeep-npm = {
      url = "file+https://registry.npmjs.org/-/package/neurakeep/dist-tags";
      flake = false;
    };

    playwright-mcp-npm = {
      url = "file+https://registry.npmjs.org/-/package/%40playwright%2Fmcp/dist-tags";
      flake = false;
    };

    soundfile-pypi = {
      url = "file+https://pypi.org/pypi/soundfile/json";
      flake = false;
    };

    local-hardware = {
      url = "path:/etc/nixos/hardware-configuration.nix";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      ...
    }@inputs:
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;

      checks.x86_64-linux =
        let
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in
        {
          formatting = pkgs.runCommand "check-nixfmt" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
            cd ${self}
            find . -name '*.nix' -not -name 'hardware-configuration.nix' -print0 | xargs -0 nixfmt --check
            touch $out
          '';
          statix = pkgs.runCommand "check-statix" { nativeBuildInputs = [ pkgs.statix ]; } ''
            cd ${self}
            statix check -i 'hardware-configuration.nix' .
            touch $out
          '';
          deadnix = pkgs.runCommand "check-deadnix" { nativeBuildInputs = [ pkgs.deadnix ]; } ''
            cd ${self}
            deadnix --no-lambda-arg --no-lambda-pattern-names --fail --exclude hardware-configuration.nix .
            touch $out
          '';
          noctalia-toml = pkgs.runCommand "check-noctalia-toml" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            python3 -c "import tomllib; tomllib.load(open('${self}/modules/home-manager/programs/noctalia/config.toml','rb'))"
            touch $out
          '';
        };

      packages.x86_64-linux =
        let
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in
        {
          craft-launcher = pkgs.callPackage ./modules/packages/media/craft-launcher/package.nix { };
          helium = pkgs.callPackage ./modules/browsers/helium/package.nix { };
          openchamber = pkgs.callPackage ./modules/packages/agent/openchamber/package.nix { };
          freebuff = pkgs.callPackage ./modules/packages/agent/freebuff/package.nix {
            freebuffFeed = inputs.freebuff-feed;
          };
          omnirush = pkgs.callPackage ./modules/packages/agent/omnirush/package.nix {
            omnirushFeed = inputs.omnirush-feed;
          };
          concat = pkgs.callPackage ./modules/packages/media/concat/package.nix {
            concatManifest = inputs.concat-manifest;
          };
          update-user-apps = pkgs.writeShellApplication {
            name = "update-user-apps";
            runtimeInputs = [
              pkgs.nix
              pkgs.nix-update
              pkgs.git
            ];
            text = ''
              root="$(git rev-parse --show-toplevel 2>/dev/null || printf '%s' "$PWD")"
              cd "$root"
              nix-update --flake craft-launcher
              nix-update --flake helium
              nix-update --flake openchamber
              nix flake update freebuff-feed omnirush-feed concat-manifest hyperframes-npm neurakeep-npm playwright-mcp-npm kokoro-pypi soundfile-pypi torch-pypi transformers-pypi
            '';
          };
          hyperframes-skills = pkgs.callPackage ./modules/packages/media/hyperframes/skills.nix {
            hyperframesSrc = inputs.hyperframes-src;
          };
          agent-skills = pkgs.callPackage ./modules/packages/agent/skills/package.nix { };
          default = self.packages.x86_64-linux.craft-launcher;
        };

      nixosConfigurations."quietcraft" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          {
            #python314 doc build (nixpkgs#607229)
            nixpkgs.overlays = [
              (
                _final: prev:
                let
                  python = prev.python314.overrideAttrs (old: {
                    passthru = old.passthru // {
                      doc = old.passthru.doc.overrideAttrs {
                        preBuildSphinx = "ln -s Doc/tools tools";
                      };
                    };
                  });
                in
                {
                  python314 = python;
                  python3 = python;
                }
              )
            ];
          }
          ./hosts/quietcraft
          inputs.umbriel.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "hm-backup";
              extraSpecialArgs = { inherit inputs; };
              users.ackerman = ./home.nix;
            };
          }
        ];
      };
    };
}
