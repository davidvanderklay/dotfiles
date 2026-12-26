{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

let
  cfg = config.mymod.home.workstation;
in
{
  options.mymod.home.workstation = {
    enable = lib.mkEnableOption "shared Linux workstation apps (browser, fonts, mime, GTK). Pair with gnome, hyprland, or niri.";
  };

  config = lib.mkIf cfg.enable {
    mymod.home.t3Code = {
      enable = true;
      desktop.enable = true;
    };

    home.packages = with pkgs; [
      adwaita-fonts
      bibata-cursors
      gnome-tweaks
      gnome-extension-manager
      nautilus
      celluloid
      appimage-run
      inputs.zen-browser.packages."${pkgs.stdenv.hostPlatform.system}".default
      gnomeExtensions.appindicator
      gnomeExtensions.tiling-assistant
      gnomeExtensions.hot-edge
      gnomeExtensions.clipboard-indicator
      gnomeExtensions.xremap
      gnomeExtensions.caffeine
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      liberation_ttf
      corefonts
      vista-fonts
      obsidian
    ];

    home.pointerCursor = {
      enable = true;
      gtk.enable = true;
      x11.enable = true;
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
      size = 24;
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "text/html" = "ardia.desktop";
        "x-scheme-handler/http" = "ardia.desktop";
        "x-scheme-handler/https" = "ardia.desktop";
        "x-scheme-handler/about" = "ardia.desktop";
        "x-scheme-handler/unknown" = "ardia.desktop";
        "application/pdf" = "org.gnome.Papers.desktop";
        "video/mp4" = "io.github.celluloid_player.Celluloid.desktop";
        "video/webm" = "io.github.celluloid_player.Celluloid.desktop";
        "video/x-matroska" = "io.github.celluloid_player.Celluloid.desktop";
        "video/x-msvideo" = "io.github.celluloid_player.Celluloid.desktop";
        "video/quicktime" = "io.github.celluloid_player.Celluloid.desktop";
        "video/mpeg" = "io.github.celluloid_player.Celluloid.desktop";
        "video/ogg" = "io.github.celluloid_player.Celluloid.desktop";
        "image/png" = "org.gnome.Loupe.desktop";
        "image/jpeg" = "org.gnome.Loupe.desktop";
        "image/gif" = "org.gnome.Loupe.desktop";
        "image/webp" = "org.gnome.Loupe.desktop";
        "image/svg+xml" = "org.gnome.Loupe.desktop";
      };
    };

    services.xremap = {
      enable = true;
      # nixpkgs' build has every feature, GNOME included, and is in the binary
      # cache. The flake's own package is compiled locally on every nixpkgs bump.
      package = pkgs.xremap;
      withGnome = true;
      watch = true;
      config.keymap = [
        {
          name = "Ardia search navigation";
          application.only = [ "/(?i)ardia/" ];
          exact_match = true;
          remap = {
            "C-n" = "Down";
            "C-p" = "Up";
          };
        }
      ];
    };

    xdg.configFile."autostart/org.localsend.localsend_app.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=LocalSend
      Exec=localsend_app --hidden
      Icon=localsend
      Comment=An open source cross-platform alternative to AirDrop
      X-GNOME-Autostart-enabled=true
    '';

    gtk = {
      enable = true;
      theme = {
        name = "Adwaita-dark";
        package = pkgs.gnome-themes-extra;
      };
      gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
      gtk4 = {
        theme = config.gtk.theme;
        extraConfig.gtk-application-prefer-dark-theme = 1;
      };
    };

    dconf.settings = {
      "io/github/celluloid-player/celluloid" = {
        mpv-options = "--hwdec=auto";
      };

      "org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = [
          "appindicatorsupport@rgcjonas.gmail.com"
          "tiling-assistant@leleat-on-github"
          "hotedge@jonathan.jdoda.ca"
          "clipboard-indicator@tudmotu.com"
          "xremap@k0kubun.com"
          "caffeine@patapon.info"
        ];
      };

      "org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
        cursor-theme = "Bibata-Modern-Ice";
        cursor-size = 24;
        icon-theme = "Adwaita";
        font-name = "Noto Sans 10";
        document-font-name = "Noto Sans 10";
        monospace-font-name = "Adwaita Mono 10";
      };

      "org/gnome/shell/extensions/clipboard-indicator" = {
        move-item-first = true;
        history-size = 50;
      };

      "org/gnome/desktop/peripherals/mouse" = {
        accel-profile = "flat";
        speed = 0.0;
      };

      "org/gnome/mutter" = {
        dynamic-workspaces = false;
        workspaces-only-on-primary = true;
        experimental-features = [ "scale-monitor-framebuffer" ];
      };

      "org/gnome/desktop/wm/preferences" = {
        num-workspaces = 6;
      };

      "org/gnome/shell/keybindings" = {
        switch-to-application-1 = [ ];
        switch-to-application-2 = [ ];
        switch-to-application-3 = [ ];
        switch-to-application-4 = [ ];
        switch-to-application-5 = [ ];
        switch-to-application-6 = [ ];
        show-screenshot-ui = [ "<Super><Shift>s" ];
      };

      "org/gnome/desktop/wm/keybindings" = {
        switch-to-workspace-1 = [ "<Super>1" ];
        switch-to-workspace-2 = [ "<Super>2" ];
        switch-to-workspace-3 = [ "<Super>3" ];
        switch-to-workspace-4 = [ "<Super>4" ];
        switch-to-workspace-5 = [ "<Super>5" ];
        switch-to-workspace-6 = [ "<Super>6" ];
        switch-to-workspace-left = [ ];
        switch-to-workspace-right = [ ];
        move-to-workspace-left = [ ];
        move-to-workspace-right = [ ];
        move-to-workspace-1 = [ "<Super><Shift>1" ];
        move-to-workspace-2 = [ "<Super><Shift>2" ];
        move-to-workspace-3 = [ "<Super><Shift>3" ];
        move-to-workspace-4 = [ "<Super><Shift>4" ];
        move-to-workspace-5 = [ "<Super><Shift>5" ];
        move-to-workspace-6 = [ "<Super><Shift>6" ];
        close = [ "<Super>q" ];
        toggle-maximized = [ "<Super>f" ];
        toggle-fullscreen = [ "<Super><Shift>f" ];
      };

      "org/gnome/settings-daemon/plugins/media-keys" = {
        custom-keybindings = [
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/"
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom1/"
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom2/"
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom3/"
        ];
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0" = {
        binding = "<Super>u";
        command = "ghostty";
        name = "Terminal";
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom1" = {
        binding = "<Super>w";
        # Absolute path: GNOME puts ~/.local/bin first in PATH, where Ardia's
        # self-installed CLI shim would otherwise win over the Nix build.
        command = "${config.home.profileDirectory}/bin/ardia";
        name = "Browser";
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom2" = {
        binding = "<Super>r";
        command = "nautilus";
        name = "File Manager";
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom3" = {
        binding = "<Control><Shift>Escape";
        command = "gnome-system-monitor";
        name = "System Monitor";
      };
    };
  };
}
