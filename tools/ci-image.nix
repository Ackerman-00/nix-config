let
  flake = builtins.getFlake "/etc/nixos";
  inherit (flake.inputs.nixpkgs) lib;
  system = flake.nixosConfigurations.quietcraft.extendModules {
    #ci-image: docker-image plainly disables firewall; CI tests it on
    modules = [
      "${flake.inputs.nixpkgs}/nixos/modules/virtualisation/docker-image.nix"
      { networking.firewall.enable = lib.mkForce true; }
    ];
  };
in
system.config.system.build.tarball
