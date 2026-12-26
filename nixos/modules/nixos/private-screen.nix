{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.mymod.nixos.privateScreen;
  scripts = ../../configs/scripts;

  privateScreen = pkgs.writeShellApplication {
    name = "private-screen";
    runtimeInputs = with pkgs; [
      coreutils
      dbus
      fuse3
      gnused
      grim
      sway-unwrapped
      systemd
      util-linux
      wayvnc
      wtype
      (writers.writePython3Bin "private-screen-mouse" { doCheck = false; } (
        builtins.readFile "${scripts}/private-screen-mouse.py"
      ))
    ];
    text = builtins.readFile "${scripts}/private-screen";
  };

  description = "Open, see and control a desktop app (a real window, not a web page) without touching the logged-in desktop.";
  instructions = ''
    Use `private-screen` for desktop apps on this machine. Never open them on the
    logged-in desktop. Run `private-screen help` first. For web pages, use a
    headless browser instead.
  '';
in
{
  options.mymod.nixos.privateScreen = {
    enable = lib.mkEnableOption "hidden screens where agents can run GUI apps";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      privateScreen
      pkgs.appimage-run
    ];

    # Only this machine has the command, so the notes stay out of the shared
    # agent-config repo. Claude Code reads this file on top of ~/.claude/CLAUDE.md.
    environment.etc."claude-code/CLAUDE.md".text = ''
      # Desktop apps on this machine

      ${instructions}'';

    # Codex has no such file, but finds skills here.
    home-manager.users.${config.mymod.nixos.core.userName}.home.file.".agents/skills/private-screen/SKILL.md".text =
      ''
        ---
        name: private-screen
        description: ${description}
        ---

        ${instructions}'';
  };
}
