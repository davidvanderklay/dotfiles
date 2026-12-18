{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.mymod.nixos.gnome;
in
{
  options.mymod.nixos.gnome = {
    enable = lib.mkEnableOption "GNOME desktop environment (GDM + GNOME Shell)";
  };

  config = lib.mkIf cfg.enable {
    hardware.uinput.enable = true;
    boot.kernelModules = [ "uinput" ];

    services.udev.extraRules = ''
      KERNEL=="uinput", GROUP="input", TAG+="uaccess"
    '';

    services.xserver.enable = true;

    # mkDefault so mymod.nixos.greeter can swap GDM out.
    services.displayManager.gdm.enable = lib.mkDefault true;
    services.desktopManager.gnome.enable = true;

    environment.gnome.excludePackages = [ pkgs.totem ];

    services.xserver.xkb = {
      layout = "us";
      variant = "";
    };

    services.printing = {
      enable = true;
      drivers = [ pkgs.brlaser ];
    };

    services.avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };

    services.resolved.enable = true;

    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    xdg.portal = {
      enable = true;
      extraPortals = [
        pkgs.xdg-desktop-portal-gnome
        pkgs.xdg-desktop-portal-gtk
      ];
      config.common.default = "gnome";
    };
  };
}
