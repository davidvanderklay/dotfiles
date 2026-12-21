{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

let
  cfg = config.mymod.home.gaming;
  # Turns on middle-click autoscroll. Ardia's own setting for it doesn't reach
  # the engine, so pass the Chromium feature where the launcher starts the
  # browser; a wrapper flag would stop `ardia <command>` reaching the CLI.
  # CHROME_WRAPPER is what Chromium writes into PWA shortcuts. Unset, they run
  # the raw engine from a pinned store path, skipping this launcher's Wayland
  # flags: a PWA opened while Ardia is closed comes up broken.
  # --replace-fail breaks the build loudly if upstream changes that line.
  ardia = inputs.ardia.packages.${pkgs.stdenv.hostPlatform.system}.nightly.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      substituteInPlace $out/lib/ardia/ardia-launch \
        --replace-fail \
        'exec "$browser" "$@"' \
        'export CHROME_WRAPPER=${config.home.profileDirectory}/bin/ardia
        exec "$browser" --enable-features=HeliumMiddleClickAutoscroll "$@"'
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
  # Phoenix builds stopped shipping icons in 2.0.100825, so pin Papirus's.
  phoenixIcon = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-icon-theme/626182cfe885b7eb2dbb7bcae5cde6d8d1048f2f/Papirus/64x64/apps/discord.svg";
    hash = "sha256-bWqauj67FUnXXbcZUOs/kkme0Cp/tub4YtoygFBCZwU=";
  };
  # Sunbird rewrites these on every launcher self-update. They start Phoenix
  # outside the FHS env and, living in ~/.local, shadow the wrapper and entries
  # below (~/.local/bin precedes the profile on PATH).
  sunbirdInstallerFiles =
    map (name: "${config.xdg.dataHome}/applications/${name}.desktop") [
      "com.discord.libdiscord"
      "sunbird"
      "sunbird-gate-only"
    ]
    ++ [ "${config.home.homeDirectory}/.local/bin/sunbird" ];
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
      ardia
      irori
      sunbird
    ];

    # Named after Phoenix's Wayland app id so the dock matches its window.
    xdg.desktopEntries = {
      "com.discord.libdiscord" = {
        name = "Sunbird";
        comment = "Discord Phoenix with Sunbird";
        exec = "${lib.getExe sunbird} %U";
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
        exec = "${lib.getExe sunbird} --no-runtime %U";
        icon = phoenixIcon;
        categories = [
          "Network"
          "InstantMessaging"
        ];
      };
    };

    systemd.user.paths.sunbird-entries = {
      Unit.Description = "Watch for Sunbird's installer launchers";
      Path.PathExists = sunbirdInstallerFiles;
      Install.WantedBy = [ "paths.target" ];
    };

    systemd.user.services.sunbird-entries = {
      Unit.Description = "Remove Sunbird's installer launchers";
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.coreutils}/bin/rm -f ${lib.escapeShellArgs sunbirdInstallerFiles}";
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
