{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  cfg = config.mymod.nixos.gaming;
in
{
  options.mymod.nixos.gaming = {
    enable = lib.mkEnableOption "gaming packages and configuration";
  };

  config = lib.mkIf cfg.enable {
    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
    };

    programs.gamemode.enable = true;
    # gamemode's polkit rule only skips the password prompt for this group.
    users.users.${config.mymod.nixos.core.userName}.extraGroups = [ "gamemode" ];
    programs.gamescope.enable = true;

    # Irori's Big Picture session in the greeter's session picker.
    services.displayManager.sessionPackages = [
      inputs.irori.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
