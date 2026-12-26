{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.mymod.home.t3Code;
  desktopLauncher = "${config.home.profileDirectory}/bin/t3code";
  desktopDownloadUrl =
    if cfg.channel == "nightly" then
      ''
        curl -fsSL 'https://api.github.com/repos/pingdotgg/t3code/releases?per_page=50' \
          | jq -er --arg asset "T3-Code-Nightly-$arch.AppImage" \
            '[.[] | select(.tag_name | contains("-nightly.")) | .assets[] | select(.name == $asset)][0].browser_download_url'
      ''
    else
      ''
        printf '%s\n' "https://github.com/pingdotgg/t3code/releases/latest/download/T3-Code-$arch.AppImage"
      '';

  # Installs the headless server with upstream's installer. After that,
  # `t3 service install` owns t3code.service and `t3 update` replaces it.
  t3CodeInstall = pkgs.writeShellApplication {
    name = "t3code-install";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      findutils
      gnugrep
      gnused
      gnutar
      gzip
      systemd
    ];
    text = ''
      curl -fsSL https://t3.codes/install.sh | T3CODE_CHANNEL=${cfg.channel} sh
      "$HOME/.local/bin/t3" service install
    '';
  };

  # The app updates itself only from a writable AppImage, so it lives in the home
  # directory. appimage-run's sandbox blocks sudo, which is fine while the app
  # only connects to the service: agents and terminals run there.
  t3CodeDesktop = pkgs.writeShellApplication {
    name = "t3code";
    runtimeInputs = with pkgs; [
      appimage-run
      coreutils
      curl
      jq
      util-linux
    ];
    text = ''
      dir="''${XDG_DATA_HOME:-$HOME/.local/share}/t3code-app/${cfg.channel}"
      app="$dir/T3-Code.AppImage"

      if [ ! -e "$app" ]; then
        mkdir -p "$dir"
        (
          flock 9
          if [ ! -e "$app" ]; then
            case "$(uname -m)" in
              x86_64) arch=x86_64 ;;
              aarch64) arch=arm64 ;;
              *) echo "No T3 Code AppImage for $(uname -m)." >&2; exit 1 ;;
            esac
            url=$(${desktopDownloadUrl})
            curl -fL -o "$app.tmp" "$url"
            chmod +x "$app.tmp"
            mv -f "$app.tmp" "$app"
          fi
        ) 9>"$dir/install.lock"
      fi

      # Links the app opens must not start a browser inside its sandbox.
      export NIXOS_XDG_OPEN_USE_PORTAL=1
      # The app registers this for t3code:// links instead of the AppImage.
      export T3CODE_DESKTOP_LAUNCHER_PATH=${lib.escapeShellArg desktopLauncher}
      # Keep appimage-run's extractions private to this launcher.
      export XDG_CACHE_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/t3code-app/${cfg.channel}"

      # An in-app update replaces the AppImage and quits. Start the new version and
      # drop the old one, which appimage-run would otherwise keep extracted.
      while :; do
        before=$(sha256sum "$app" | cut -d " " -f 1)
        status=0
        appimage-run "$app" "$@" || status=$?
        after=$(sha256sum "$app" | cut -d " " -f 1)
        [ "$after" = "$before" ] && exit "$status"
        rm -rf "$XDG_CACHE_HOME/appimage-run/$before"
        set --
      done
    '';
  };
in
{
  options.mymod.home.t3Code = {
    enable = lib.mkEnableOption "the T3 Code server as a background service";

    channel = lib.mkOption {
      type = lib.types.enum [
        "stable"
        "nightly"
      ];
      default = "nightly";
      description = "Release channel for the initial server and desktop installs.";
    };

    desktop.enable = lib.mkEnableOption "the T3 Code desktop app as a client for the service";
  };

  config = lib.mkIf cfg.enable {
    # Runs once, while the t3 command is missing.
    systemd.user.services.t3code-install = {
      Unit = {
        Description = "Install the T3 Code headless server";
        ConditionPathExists = "!%h/.local/bin/t3";
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${t3CodeInstall}/bin/t3code-install";
        # The network may not be up yet at boot.
        Restart = "on-failure";
        RestartSec = 60;
      };
      Install.WantedBy = [ "default.target" ];
    };

    home.packages = lib.mkIf cfg.desktop.enable [ t3CodeDesktop ];

    xdg.mimeApps.defaultApplications = lib.mkIf cfg.desktop.enable {
      "x-scheme-handler/t3code" = [ "t3code.desktop" ];
    };

    xdg.desktopEntries = lib.mkIf cfg.desktop.enable {
      t3code = {
        name = "T3 Code";
        exec = "${desktopLauncher} %U";
        # The app writes this icon on its first launch.
        icon = "${config.xdg.dataHome}/icons/com.t3tools.T3Code.desktop.png";
        categories = [ "Development" ];
        mimeType = [ "x-scheme-handler/t3code" ];
        settings.StartupWMClass = "com.t3tools.T3Code";
      };
    };
  };
}
