{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

let
  cfg = config.mymod.home.gaming;
  # Adds middle-click autoscroll, which Helium disables by default.
  # Fragile by nature: uses --replace-fail so the build breaks loudly
  # if upstream renames the WaylandWindowDecorations flag. Fix by
  # updating the flag strings below, not by removing --replace-fail.
  helium = inputs.helium.packages."${pkgs.stdenv.hostPlatform.system}".default.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      substituteInPlace $out/bin/helium \
        --replace-fail \
        '--enable-features=WaylandWindowDecorations' \
        '--enable-features=WaylandWindowDecorations,HeliumMiddleClickAutoscroll'
    '';
  });
  irori = inputs.irori.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # nixpkgs 740730748ec2 made GTK's `-lz` link libz.so, but localsend_app's
  # rpath lacks zlib, so it fails at launch. Drop once upstream fixes it.
  localsend = pkgs.symlinkJoin {
    name = "localsend-zlib-fix";
    paths = [ pkgs.localsend ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/localsend_app \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.zlib ]}
    '';
  };
  # Discord Phoenix (Discord's alpha Rust client) with the Sunbird mod. Sunbird's
  # installer (assets.sunbird.tools/plugins/install-discord.sh) keeps Phoenix
  # and a self-updating launcher in ~/.local, so updates need no hash bumps.
  # This runs that launcher in an FHS env: under nix-ld, Sunbird's LD_PRELOAD
  # loader leaves Phoenix unable to see XDG_RUNTIME_DIR and open a window.
  sunbirdHome = "${config.home.homeDirectory}/.local/share/sunbird";
  phoenixIcon = "${config.home.homeDirectory}/.local/opt/discord-phoenix/share/icons/hicolor/256x256/apps/com.discord.libdiscord.png";
  sunbird = pkgs.buildFHSEnv (
    pkgs.appimageTools.defaultFhsEnvArgs
    // {
      name = "sunbird";
      targetPkgs =
        p:
        pkgs.appimageTools.defaultFhsEnvArgs.targetPkgs p
        ++ (with p; [
          alsa-lib
          curl
          libpulseaudio
          libva
          libxkbcommon
          pipewire
          vulkan-loader
          wayland
        ]);
      runScript = "${sunbirdHome}/sunbird";
    }
  );
in
{
  options.mymod.home.gaming = {
    enable = lib.mkEnableOption "gaming home packages";

    enableLudusaviBackup = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      distrobox
      localsend
      r2modman
      prismlauncher
      protonplus
      ludusavi
      wineWow64Packages.stable
      winetricks
      helium
      irori
      sunbird
    ];

    # Named after Phoenix's Wayland app id so the dock matches its window.
    xdg.desktopEntries = {
      "com.discord.libdiscord" = {
        name = "Sunbird";
        comment = "Discord Phoenix with Sunbird";
        exec = "sunbird %U";
        icon = phoenixIcon;
        categories = [
          "Network"
          "InstantMessaging"
        ];
        settings.StartupWMClass = "com.discord.libdiscord";
      };
      sunbird-gate-only = {
        name = "Sunbird (access gate only)";
        comment = "Discord Phoenix past the access gate, without plugins";
        exec = "sunbird --no-runtime %U";
        icon = phoenixIcon;
        categories = [
          "Network"
          "InstantMessaging"
        ];
      };
    };

    systemd.user.services.ludusavi-backup = lib.mkIf cfg.enableLudusaviBackup {
      Unit.Description = "Ludusavi Auto Backup with Cloud Sync";
      Service = {
        ExecStart = "${pkgs.ludusavi}/bin/ludusavi backup --force --cloud-sync";
        Type = "oneshot";
      };
    };

    systemd.user.timers.ludusavi-backup = lib.mkIf cfg.enableLudusaviBackup {
      Timer = {
        OnCalendar = "daily";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
