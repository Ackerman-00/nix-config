{ config, pkgs, ... }:
{
  programs.git = {
    enable = true;
    package = pkgs.git.override { withLibsecret = true; };

    settings = {
      user.name = "Ackerman-00";
      user.email = "Ackerman-00@users.noreply.github.com";
      credential.helper = "libsecret";
      push.autoSetupRemote = true;
      init.defaultBranch = "main";
      safe.directory = [
        "/etc/nixos"
        "${config.home.homeDirectory}/nix-config"
      ];
    };
  };
}
