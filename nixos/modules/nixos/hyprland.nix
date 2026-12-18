{
  config,
  lib,
  ...
}:

let
  cfg = config.mymod.nixos.hyprland;
in
{
  options.mymod.nixos.hyprland = {
    enable = lib.mkEnableOption "Hyprland session (selectable at GDM). Pair with mymod.home.hyprland.";
  };

  config = lib.mkIf cfg.enable {
    # Installs Hyprland, its portal, and the session entry for the display manager.
    programs.hyprland.enable = true;

    # gnome.nix sets portals.conf to default=gnome, which xdg-desktop-portal also
    # uses under Hyprland, so screen sharing hit the GNOME portal and found nothing.
    # A desktop-specific file in the same dir takes precedence.
    xdg.portal.config.hyprland.default = [
      "hyprland"
      "gtk"
    ];
  };
}
