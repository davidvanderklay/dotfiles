{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.mymod.home.hyprland;
  colors = import ../palette.nix;

  # Lock screen layout, copied from the greeter's so the two screens line up:
  # same positions (offsets from the screen center), sizes and font.
  screen = map lib.toInt (lib.splitString "x" cfg.resolution);
  lockWidget = type: dy: width: height: settings: {
    inherit type settings;
    output = cfg.monitor;
    cx = builtins.elemAt screen 0 / 2.0;
    cy = builtins.elemAt screen 1 / 2.0 + dy;
    box_width = width;
    box_height = height;
    rotation = 0.0;
  };
  lockText = color: {
    inherit color;
    background = false;
    shadow = false;
  };
  loginBox = "lockscreen-login-box@${cfg.monitor}";

  # Noctalia draws clock widgets bold; the greeter's clock is regular. This font
  # name resolves to Adwaita Sans forced to regular weight (fontconfig rule below),
  # which keeps the stock, cached Noctalia package.
  clockFont = "Adwaita Sans Clock";

  # Lock screen background, pinned black like the greeter whatever the desktop wallpaper is.
  blackImage = pkgs.runCommand "black.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick -size 16x16 xc:${colors.surface} $out
  '';
in
{
  # Hyprland + Noctalia session. Meant to sit beside GNOME: everything here only
  # takes effect inside Hyprland (env via hl.env, noctalia started by Hyprland),
  # so picking GNOME at GDM is unaffected. Needs mymod.nixos.hyprland on the host.
  options.mymod.home.hyprland = {
    enable = lib.mkEnableOption "Hyprland window manager configuration";

    nvidia = lib.mkEnableOption "NVIDIA environment variables for Hyprland";

    monitor = lib.mkOption {
      type = lib.types.str;
      default = "DP-1";
      description = "Monitor output name";
    };

    resolution = lib.mkOption {
      type = lib.types.str;
      default = "2560x1440";
      description = "Monitor resolution (e.g., 2560x1440)";
    };

    refreshRate = lib.mkOption {
      type = lib.types.str;
      default = "239.99";
      description = "Monitor refresh rate (e.g., 239.99)";
    };
  };

  config = lib.mkIf cfg.enable {
    # No systemd service: its target is graphical-session.target, which GNOME
    # also reaches. Hyprland starts it instead.
    xdg.configFile."fontconfig/conf.d/60-adwaita-sans-clock.conf".text = ''
      <?xml version="1.0"?>
      <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
      <fontconfig>
        <match target="pattern">
          <test name="family"><string>${clockFont}</string></test>
          <edit name="family" mode="assign" binding="strong"><string>Adwaita Sans</string></edit>
          <edit name="weight" mode="assign" binding="strong"><const>regular</const></edit>
        </match>
      </fontconfig>
    '';

    programs.noctalia = {
      enable = true;

      settings = {
        # Noctalia's default palette on pure black (OLED). The greeter copies it
        # from modules/palette.nix.
        theme = {
          source = "builtin";
          builtin = "Noctalia";
          mode = "dark";
          pure_black_dark = true;
        };
        # Same font as the greeter (installed by mymod.nixos.greeter).
        shell.font_family = "Adwaita Sans";

        # Plain black lock screen with no blur, tint or transition effect.
        lockscreen = {
          wallpaper = "${blackImage}";
          blurred_desktop = false;
          blur_intensity = 0.0;
          tint_intensity = 0.0;
          transition = [ ];
        };
        lockscreen_widgets = {
          enabled = true;
          widget_order = [
            "lock_time"
            "lock_date"
            "lock_user"
            loginBox
          ];
          # Box sizes set the text size: tuned against greeter renders at 1440p.
          # Positions match the greeter's; its avatar spot (above the name) is left empty.
          # Noctalia copies this layout into ~/.local/state/noctalia/settings.toml
          # on load, and that copy wins. After changing it here, delete the
          # [lockscreen_widgets] section there while the new config is running.
          widget = {
            lock_time = lockWidget "clock" (-190.0) 186.0 300.0 (
              lockText "on_surface"
              // {
                format = "{:%H:%M}";
                center_text = true;
                font_family = clockFont;
              }
            );
            lock_date = lockWidget "clock" (-130.0) 400.0 16.5 (
              lockText "on_surface_variant"
              // {
                format = "{:%A, %B %-d}";
                center_text = true;
                font_family = clockFont;
              }
            );
            lock_user = lockWidget "label" 13.0 53.0 100.0 (
              lockText "on_surface" // { title = config.home.username; }
            );
            ${loginBox} = lockWidget "login_box" 63.0 360.0 70.0 {
              layout = "compact";
              background_opacity = 0.0;
              background_radius = 0.0;
              input_radius = 4.0;
              show_session_buttons = false;
              show_media = false;
              show_weather = false;
              show_password_reveal = false;
              show_keyboard_layout = false;
              show_unlock_hint = false;
              show_login_button = true;
              show_caps_lock = true;
            };
          };
        };

        # GNOME-like: network, bluetooth and media live in the control center.
        bar.default = {
          start = [ "workspaces" ];
          center = [
            "clock"
            "notifications"
          ];
          end = [
            "clipboard"
            "tray"
            "volume"
            "control-center"
          ];
          shadow = false;
          compositor_blur = false;
          radius = 0;
          margin_ends = 0;
        };

        # One wheel detent = one workspace, so fast scrolling crosses several.
        widget.workspaces.scroll_repeat = "steps";

        # Calculator only on "/calc"; otherwise any digit (e.g. "t3") shows a result first.
        shell.launcher.providers.calculator.global = false;

        idle.behavior.screen-off = {
          timeout = 60;
          action = "screen_off";
          enabled = true;
        };
      };
    };

    wayland.windowManager.hyprland = {
      enable = true;
      # Binary and portal come from the NixOS module (programs.hyprland).
      package = null;
      portalPackage = null;
      configType = "lua";

      # Hyprland 0.55+ reads hyprland.lua. Written by hand rather than through
      # `settings`, since nearly every bind would need mkLuaInline.
      extraConfig = ''
        local mod = "SUPER"
        local ipc = "noctalia msg "

        hl.monitor({
          output = "${cfg.monitor}",
          mode = "${cfg.resolution}@${cfg.refreshRate}",
          position = "0x0",
          scale = 1,
        })

        hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
        hl.env("XCURSOR_SIZE", "24")
        hl.env("HYPRCURSOR_SIZE", "24")
        hl.env("NIXOS_OZONE_WL", "1")
        hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
        hl.env("MOZ_ENABLE_WAYLAND", "1")
        hl.env("QT_QPA_PLATFORM", "wayland;xcb")
        hl.env("SDL_VIDEODRIVER", "wayland,x11")
        ${lib.optionalString cfg.nvidia ''
          hl.env("LIBVA_DRIVER_NAME", "nvidia")
          hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
          hl.env("NVD_BACKEND", "direct")
        ''}
        hl.config({
          general = {
            gaps_in = 0,
            gaps_out = 0,
            border_size = 2,
            col = {
              active_border = "rgb(444444)",
              inactive_border = "rgb(111111)",
            },
            layout = "dwindle",
          },
          decoration = {
            rounding = 0,
            shadow = { enabled = false },
            blur = { enabled = false },
          },
          animations = { enabled = true },
          dwindle = {
            preserve_split = true,
          },
          misc = {
            focus_on_activate = true,
            key_press_enables_dpms = true,
            disable_hyprland_logo = true,
            disable_splash_rendering = true,
            force_default_wallpaper = 0,
            background_color = 0x000000,
          },
          -- Auto HDR flips the monitor into HDR when a fullscreen Chromium/Electron
          -- window tags itself HDR. Each flip is a full modeset: seconds of black
          -- on entering and leaving fullscreen.
          render = { cm_auto_hdr = 0 },
          ecosystem = {
            no_donation_nag = true,
            no_update_news = true,
          },
          input = {
            kb_layout = "us",
            follow_mouse = 1,
            repeat_delay = 250,
            repeat_rate = 40,
            accel_profile = "flat",
            sensitivity = 0,
            touchpad = { natural_scroll = false },
          },
        })

        -- Short, GNOME-like transitions: workspaces slide, windows pop in.
        -- Speeds are in 100ms units.
        -- easeOutCubic decelerates more gently than quint, closer to GNOME's feel.
        hl.curve("easeOutCubic", { type = "bezier", points = { {0.33, 1}, {0.68, 1} } })
        hl.animation({ leaf = "global", enabled = true, speed = 3.5, bezier = "easeOutCubic" })
        hl.animation({ leaf = "workspaces", enabled = true, speed = 3.5, bezier = "easeOutCubic", style = "slide" })
        hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, bezier = "easeOutCubic", style = "popin 90%" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "easeOutCubic", style = "popin 90%" })
        hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, bezier = "easeOutCubic" })
        hl.animation({ leaf = "border", enabled = false })

        -- Game mode (Super+Shift+G): animations off, tearing allowed. Resets on config reload.
        -- Tearing only kicks in for fullscreen windows that ask for it (vsync off in game).
        local gameMode = false
        local function toggleGameMode()
          gameMode = not gameMode
          hl.config({
            animations = { enabled = not gameMode },
            general = { allow_tearing = gameMode },
          })
          hl.exec_cmd("notify-send -t 1500 -u low 'Game mode' '" .. (gameMode and "On: animations off, tearing allowed" or "Off") .. "'")
        end

        -- Keep empty workspaces visible in Noctalia's workspace widget.
        for i = 1, 6 do
          hl.workspace_rule({ workspace = tostring(i), monitor = "${cfg.monitor}", persistent = true })
        end

        -- Noctalia animates its own surfaces; Hyprland layer animations on top glitch.
        hl.layer_rule({
          name = "noctalia-no-anim",
          match = {
            namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
          },
          no_anim = true,
        })

        -- A lone tiled window is obviously focused, so skip its border.
        hl.window_rule({
          name = "no-border-when-alone",
          match = { float = false, workspace = "w[tv1]" },
          border_size = 0,
        })

        hl.window_rule({
          match = { class = "dev.noctalia.Noctalia" },
          float = true,
          size = "monitor_w*0.5625 monitor_h*0.85",
        })

        hl.on("hyprland.start", function()
          hl.exec_cmd("noctalia")
        end)

        hl.bind(mod .. " + Q", hl.dsp.window.close())
        hl.bind(mod .. " + SHIFT + Q", hl.dsp.window.kill())
        hl.bind("F11", hl.dsp.window.fullscreen())
        hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen())
        hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
        hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))

        hl.bind(mod .. " + U", hl.dsp.exec_cmd("ghostty"))
        hl.bind(mod .. " + W", hl.dsp.exec_cmd("helium"))
        hl.bind(mod .. " + R", hl.dsp.exec_cmd("nautilus"))
        hl.bind(mod .. " + Space", hl.dsp.exec_cmd(ipc .. "panel-toggle launcher"))
        hl.bind(mod .. " + S", hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))
        hl.bind(mod .. " + comma", hl.dsp.exec_cmd(ipc .. "settings-toggle"))
        hl.bind("ALT + Tab", hl.dsp.exec_cmd(ipc .. "window-switcher hold"))
        hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd(ipc .. "window-switcher hold reverse"))
        hl.bind(mod .. " + SHIFT + G", toggleGameMode)
        hl.bind(mod .. " + SHIFT + E", hl.dsp.exec_cmd(ipc .. "panel-toggle session"))

        local dirs = { H = "left", L = "right", K = "up", J = "down" }
        for key, dir in pairs(dirs) do
          hl.bind(mod .. " + " .. key, hl.dsp.focus({ direction = dir }))
          hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
        end

        for i = 1, 6 do
          hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
          hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
        end

        hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
        hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

        hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy"))

        hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(ipc .. "volume-up"), { locked = true, repeating = true })
        hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(ipc .. "volume-down"), { locked = true, repeating = true })
        hl.bind("XF86AudioMute", hl.dsp.exec_cmd(ipc .. "volume-mute"), { locked = true })
      '';
    };

    home.packages = with pkgs; [
      slurp
      grim
      wl-clipboard
      libnotify
    ];
  };
}
