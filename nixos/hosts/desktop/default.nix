{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos
  ];

  mymod.nixos = {
    core = {
      enable = true;
      hostName = "nixos-desktop";
    };

    gnome.enable = true;
    hyprland.enable = true;
    greeter.enable = true;
    gaming.enable = true;
    docker.enable = true;
    android.enable = true;
    t3Code.enable = true;

    nvidia.enable = true;

    services = {
      enable = true;
    };
  };

  # Allow the local MuMix backend to be reached by a physical device on the LAN.
  networking.firewall.allowedTCPPorts = [
    3001 # MuMix local backend
    3900 # MuMix local Garage S3 API
  ];

  # Hyprland + Noctalia, picked from the login screen session menu. GNOME stays the default.
  home-manager.users.geolan.mymod.home.hyprland = {
    enable = true;
    nvidia = true;
  };

  services.usbmuxd.enable = true;

  services.udev.extraRules = ''
    # General USB/HID access for WebUSB/WebHID (Wootility, VIA, Rawm, SayoDevice, etc.)
    SUBSYSTEM=="hidraw", TAG+="uaccess"
  '';

  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  environment.systemPackages = with pkgs; [
    inputs.limusic.packages."${pkgs.stdenv.hostPlatform.system}".default
    usbmuxd
    sbctl
    nicotine-plus
    feishin
    imagemagick
    ghostscript
  ];

  # Secure boot via lanzaboote. systemd-boot is disabled on purpose;
  # configurationLimit below only applies if you re-enable systemd-boot.
  # pkiBundle assumes `sbctl create-keys` was run once manually.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };

}
