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

  # Stay reachable after an unattended reboot, such as a power cut. Lingering
  # starts the T3 Code server before login, and GDM would otherwise suspend the
  # machine after 15 idle minutes at the login screen.
  users.users.geolan.linger = true;
  services.displayManager.gdm.autoSuspend = false;

  # Backup way in if T3 Code is down. SSH only accepts traffic over Tailscale.
  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
  # Logging in with the password also unlocks the keyring that holds gh's token.
  security.pam.services.sshd.enableGnomeKeyring = true;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 ];

  # GDM's mutter falls back to the EDID default (60Hz) on the login screen.
  # It reads system-wide monitor configs from XDG config dirs, so pin the
  # panel's max refresh rate here. A user's own monitors.xml still wins.
  environment.etc."xdg/monitors.xml".text = ''
    <monitors version="2">
      <configuration>
        <layoutmode>logical</layoutmode>
        <logicalmonitor>
          <x>0</x>
          <y>0</y>
          <scale>1</scale>
          <primary>yes</primary>
          <monitor>
            <monitorspec>
              <connector>DP-1</connector>
              <vendor>SKG</vendor>
              <product>OLED G27P6</product>
              <serial>0x00000000</serial>
            </monitorspec>
            <mode>
              <width>2560</width>
              <height>1440</height>
              <rate>239.999</rate>
            </mode>
          </monitor>
        </logicalmonitor>
      </configuration>
    </monitors>
  '';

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
