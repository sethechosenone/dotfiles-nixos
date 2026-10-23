{ lib, config, osConfig, ... }: let
  hostname = osConfig.networking.hostName or "unknown";
  rightBarLayouts = {
    "SA-Framework16" = [ "cpu" "volume" "network" "bluetooth" "battery" "notifications" ];
    "SA-Framework12" = [ "separator" "cpu" "volume" "network" "bluetooth" "battery" "notifications" ];
    "SA-PowerTower"  = [ "cpu" "volume" "network" "bluetooth" "notifications" ];
  };
in {
  services.wayle = {
    enable = true;
    autoInstallDependencies = true;
    settings = {
      bar = {
        location = "top";
        layer = "top";
        rounding = "md";
        scale = 0.65;
        inset-edge = 0.35;
        inset-ends = 0.4;
        padding = 0.3;
        padding-ends = 1.5;
        module-gap = 1.0;
        button-variant = "block-prefix";
        button-rounding = "lg";
        button-bg-color = "transparent";
        dropdown-autohide = true;
        layout = [
          {
            monitor = "*";
            left   = [ "dashboard" "niri-workspaces" "hyprland-workspaces" "systray" ] ++ (if hostname == "SA-Framework12" then [ "separator" ] else []);
            center = [ "clock" "weather" ];
            right  = rightBarLayouts.${hostname} or [ "cpu" "volume" "network" "bluetooth" "notifications" ];
          }
          {
            monitor = "HDMI-A-1";
            show   = false;
          }
        ];
      };
      osd = {
        enabled  = true;
        position = "top";
      };
      wallpaper.engine-enabled = false;
      styling = {
        scale = 0.7;
        palette = {
          yellow = lib.mkForce "#f9f06b";
          red = lib.mkForce "#${config.lib.stylix.colors.base08}";
          surface = lib.mkForce "#${config.lib.stylix.colors.base00}";
        };
      };
      modules = {
        "hyprland-workspaces" = {
          numbering         = "absolute";
          active-indicator  = "background";
          workspace-padding = 0.9;
          show-special = false;
        };
        "niri-workspaces" = {
          label-strategy    = "index";
          active-indicator  = "background";
          workspace-padding = 0.9;
        };
        clock.format = "%a %b %d -- %I:%M %p";
        weather = {
          provider = "open-meteo";
          location = "Columbus";
          units    = "imperial";
        };
        cpu = {
          border-color = "accent";
          icon-bg-color = "accent";
          label-color  = "accent";
          temp-sensor = "auto";
          format      = "{{ temp_c }}°";
          thresholds  = [
            { above = 70; icon-bg-color = "yellow"; label-color = "yellow"; }
            { above = 90; icon-bg-color = "red"; label-color = "red"; }
          ];
        };
        battery = {
          border-color = "accent";
          icon-bg-color = "accent";
          label-color  = "accent";
          thresholds = [
            { below = 20; icon-bg-color = "yellow"; label-color = "yellow"; }
            { below = 10; label-color = "red"; icon-bg-color = "red"; }
          ];
        };
        network = {
          label-show   = true;
          border-color = "accent";
          icon-bg-color = "accent";
          label-color  = "accent";
          label-max-length = 16;
        };
        bluetooth = {
          label-show   = true;
          border-color = "accent";
          icon-bg-color = "accent";
          label-color  = "accent";
        };
        notifications = {
          border-color  = "accent";
          icon-bg-color = "accent";
          label-color   = "accent";
          thresholds    = [
            { above = 1; icon-bg-color = "green"; label-color = "green"; border-color = "green"; }
          ];
        };
        systray = {
          item-gap         = 0.5;
          internal-padding = 1.0;
        };
        volume = {
          border-color  = "accent";
          icon-bg-color = "accent";
          label-color   = "accent";
        };
        separator = {
          size   = 1;
          length = 1.0;
          color  = "transparent";
        };
        dashboard = {
          icon-bg-color = "#7AA2F7";
          dropdown-logout-command = "case \"$XDG_CURRENT_DESKTOP\" in niri) niri msg action quit ;; Hyprland) uwsm stop 2>/dev/null || hyprctl dispatch exit ;; esac";
        };
      };
    };
  };
}
