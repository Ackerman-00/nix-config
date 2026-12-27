{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.my.apps.enable = lib.mkEnableOption "Desktop apps." // {
    default = true;
  };

  config = lib.mkIf config.my.apps.enable {
    home-manager.users.ackerman.xdg.configFile."mpv/mpv.conf".text = ''
      hwdec=auto
    '';

    environment.systemPackages = with pkgs; [
      blender
      evince
      file-roller
      gnome-text-editor
      godot
      imv
      loupe
      mpv
      nautilus
      #proton-vpn metadata check (nixpkgs#607213)
      (proton-vpn.overrideAttrs { dontCheckPythonMetadata = true; })
      qbittorrent
      sassc
      telegram-desktop
      vesktop
      zed-editor
    ];
  };
}
