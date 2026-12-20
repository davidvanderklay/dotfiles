{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.mymod.nixos.greeter;
  colors = import ../palette.nix;
  greeter = config.services.displayManager.noctalia-greeter.package;
  systemdCat = "${config.systemd.package}/bin/systemd-cat";

  # Session entries whose output goes to the journal instead of tty1. Otherwise
  # Hyprland's startup log and Xwayland warnings show through on the VT between
  # the greeter closing and the desktop drawing. GDM does the same.
  quietSessions = pkgs.runCommand "quiet-wayland-sessions" { } ''
    mkdir -p $out/share/wayland-sessions
    for f in ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions/*.desktop; do
      id=$(basename "$f" .desktop)
      sed "s|^Exec=|Exec=${systemdCat} --identifier=session-$id -- |" "$f" \
        > "$out/share/wayland-sessions/$id.desktop"
    done
  '';

  # Blank tty1 and hide its cursor so the handover is black, and send the
  # greeter's own startup chatter to the journal too.
  greeterCommand = pkgs.writeShellScript "noctalia-greeter-quiet" ''
    printf '\033[2J\033[3J\033[H\033[?25l'
    export XDG_DATA_DIRS=${quietSessions}/share
    exec ${systemdCat} --identifier=noctalia-greeter -- ${lib.getExe' greeter "noctalia-greeter-session"}
  '';
in
{
  options.mymod.nixos.greeter = {
    enable = lib.mkEnableOption "greetd + noctalia-greeter in place of GDM (true black, no card, GNOME-style corner session picker)";
  };

  config = lib.mkIf cfg.enable {
    services.displayManager.gdm.enable = false;

    services.displayManager.noctalia-greeter = {
      enable = true;
      # Patch: session picker moves from the card to the bottom-right corner
      # (like GDM's gear), the card narrows, and XDG_DATA_DIRS session entries
      # take precedence so the quiet ones below win.
      package = pkgs.noctalia-greeter.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../../packages/noctalia-greeter-tweaks.patch ];
      });

      settings = {
        # No session.default: it overrides the remembered [session].last in
        # sync.toml, so the picker would reset on every logout. Without it the
        # greeter preselects whatever was used last, like GDM.
        appearance = {
          scheme = "Synced";
          hide_logo = true;
          scheme_selector_position = "hidden";
          power_buttons_position = "bottom-right";
          theme_mode = "dark";
          corner_radius_scale = 0.5;
          font_family = "Adwaita Sans";
          palette = with colors; {
            inherit
              primary
              on_primary
              tertiary
              on_tertiary
              error
              on_error
              surface
              on_surface
              on_surface_variant
              hover
              on_hover
              ;
            # Highlighted row in the session menu.
            secondary = surface_container_high;
            on_secondary = on_surface;
            # Same as the background, so the login card has no visible box.
            surface_variant = surface;
            outline = surface;
            shadow = surface;
          };
          wallpaper.fill_color = colors.surface;
        };
        clock = {
          position = "above-panel";
          time_format = "{:%H:%M}";
          date_format = "%A, %B %-d";
          time_font_size = 72;
          date_font_size = 15;
        };
        cursor = {
          theme = "Bibata-Modern-Ice";
          size = 24;
          path = "${pkgs.bibata-cursors}/share/icons";
        };
        pointer.accel_profile = "flat";
        output = {
          # Above any real mode, so each display falls back to its highest refresh
          # rate instead of the often-60Hz EDID default. 1000 is the accepted max.
          refresh_rate = 1000.0;
          # Auto scale picked 1.15 at 1440p, which upscales the UI and blurs it.
          scale = 1.0;
        };
      };
    };

    services.greetd.settings.default_session.command = "${greeterCommand}";

    # Adwaita Sans for the greeter UI.
    fonts.packages = [ pkgs.adwaita-fonts ];
  };
}
