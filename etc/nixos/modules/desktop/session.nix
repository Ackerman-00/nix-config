{ pkgs, ... }:
{
  services.displayManager.noctalia-greeter = {
    enable = true;
    passwordlessSyncUsers = [ "ackerman" ];
    settings = {
      cursor = {
        size = 24;
        theme = "Bibata-Modern-Classic";
        path = "${pkgs.bibata-cursors}/share/icons";
      };
      keyboard.layout = "us";
      user.default = "ackerman";
    };
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    LIBVA_DRIVER_NAME = "radeonsi";
  };

  xdg = {
    portal = {
      enable = true;
      xdgOpenUsePortal = true;
      extraPortals = [
        pkgs.xdg-desktop-portal-gtk
      ];
    };

    mime.defaultApplications = {
      "inode/directory" = "org.gnome.Nautilus.desktop";
    };
  };
}
