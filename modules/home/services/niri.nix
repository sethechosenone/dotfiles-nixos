{ osConfig, lib, ... }: let
  hostname = osConfig.networking.hostName or "unknown";
  outputs = {
    "SA-PowerTower" = {
      "DP-6" = { mode = "3840x2160@144"; scale = 1.5; x = 0; y = 0; };
      "HDMI-A-1" = { mode = "1920x1080@75"; scale = 1.0; x = 2560; y = 180; };
    };
    "SA-Framework12" = {
      "eDP-1" = { mode = "1920x1200@60"; scale = 1.25; };
    };
  }.${hostname} or {
    "eDP-1" = { mode = "2560x1600@165"; scale = 1.25; };
  };
  digits = builtins.genList (x: x + 1) 9;
  spawn = args: { spawn = args; };
  sh = cmd: spawn [ "sh" "-c" cmd ];
  locked = action: { _props.allow-when-locked = true; } // action;
in {
  wayland.windowManager.niri = {
    enable = true;
    settings = {
      prefer-no-csd = {};
      layout = {
        gaps = 5;
        border.off = {};
        focus-ring.off = {};
        default-column-width.proportion = 1.0;
        preset-column-widths._children = [
          { proportion = 0.5; }
          { proportion = 1.0; }
        ];
        shadow = {
          on = {};
          softness = 30;
          spread = 5;
          offset._props = { x = 0; y = 5; };
          color = "#0007";
          inactive-color = "#0004";
        };
      };
      input = {
        mouse.accel-profile = if hostname == "SA-PowerTower" then "flat" else "adaptive";
        touchpad = {
          natural-scroll = {};
          click-method = "clickfinger";
          accel-profile = if hostname == "SA-PowerTower" then "flat" else "adaptive";
        };
        warp-mouse-to-focus = {};
        focus-follows-mouse._props.max-scroll-amount = "0%";
      } // lib.optionalAttrs (hostname == "SA-PowerTower") {
        touch.map-to-output = "HDMI-A-1";
      } // lib.optionalAttrs (hostname == "SA-Framework12") {
        tablet.map-to-output = "eDP-1";
      };
      gestures.hot-corners.off = {};
      switch-events = {
        lid-close = sh "brightnessctl -s set 0%; brightnessctl -sd framework_laptop::kbd_backlight set 0%";
        lid-open = sh "brightnessctl -r; brightnessctl -rd framework_laptop::kbd_backlight";
      };
      binds = {
        "Mod+Return" = spawn [ "kitty" ];
        "Mod+R" = spawn [ "wofi" "--show" "drun" ];
        "Mod+Q".close-window = {};
        "Mod+F".switch-preset-column-width = {};
        "Mod+L" = sh "pidof hyprlock || loginctl lock-session";
        "Mod+Escape" = spawn [ "wayle" "toggle" "power" ];
        "Mod+O" = { _props.repeat = false; toggle-overview = {}; };
        "Mod+Slash".show-hotkey-overlay = {};

        "Mod+Left".focus-column-left = {};
        "Mod+Right".focus-column-right = {};
        "Mod+Up".focus-window-up = {};
        "Mod+Down".focus-window-down = {};
        "Mod+Shift+Left".move-column-left = {};
        "Mod+Shift+Right".move-column-right = {};
        "Mod+Shift+Up".move-window-up = {};
        "Mod+Shift+Down".move-window-down = {};

        "Mod+Shift+Alt+Up".move-column-to-workspace-up = {};
        "Mod+Shift+Alt+Down".move-column-to-workspace-down = {};

        # monitors: Alt switches focus, Shift+Alt carries the column along
        "Mod+Alt+Left".focus-monitor-left = {};
        "Mod+Alt+Right".focus-monitor-right = {};
        "Mod+Shift+Alt+Left".move-column-to-monitor-left = {};
        "Mod+Shift+Alt+Right".move-column-to-monitor-right = {};

        # niri has no submaps, so resizing lives directly on Mod+Ctrl+arrows
        "Mod+Ctrl+Right".set-column-width = "+10";
        "Mod+Ctrl+Left".set-column-width = "-10";
        "Mod+Ctrl+Up".set-window-height = "-10";
        "Mod+Ctrl+Down".set-window-height = "+10";
        # the F cluster: plain toggles 0.5/1.0, Shift fullscreens, Ctrl floats
        "Mod+Ctrl+F".toggle-window-floating = {};
        "Mod+Shift+F".fullscreen-window = {};
        # fills whatever the fully-visible columns aren't using
        "Mod+Ctrl+Space".expand-column-to-available-width = {};
        "Mod+M".maximize-column = {};
        # pull the neighboring window into this column, or push it back beside
        "Mod+BracketLeft".consume-or-expel-window-left = {};
        "Mod+BracketRight".consume-or-expel-window-right = {};

        "Print".screenshot-screen = {};
        "Mod+Print".screenshot = {};

        "XF86AudioRaiseVolume" = locked (spawn [ "pamixer" "--increase" "5" ]);
        "XF86AudioLowerVolume" = locked (spawn [ "pamixer" "--decrease" "5" ]);
        "XF86AudioMute" = locked (spawn [ "pamixer" "--toggle-mute" ]);
        "XF86MonBrightnessDown" = locked (spawn [ "brightnessctl" "-s" "set" "5%-" ]);
        "XF86MonBrightnessUp" = locked (spawn [ "brightnessctl" "-s" "set" "5%+" ]);
      } // builtins.listToAttrs (builtins.concatMap (n: [
        { name = "Mod+${toString n}"; value.focus-workspace = n; }
        { name = "Mod+Shift+${toString n}"; value.move-column-to-workspace = n; }
      ]) digits) // {
        "Mod+0".focus-workspace = 10;
        "Mod+Shift+0".move-column-to-workspace = 10;
      };
      _children =
        (lib.mapAttrsToList (name: o: {
          output = {
            _args = [ name ];
            inherit (o) mode scale;
          } // lib.optionalAttrs (o ? x) {
            position._props = { inherit (o) x y; };
          };
        }) outputs)
        ++ [
          {
            window-rule._children = [
              { geometry-corner-radius = 8; }
              { clip-to-geometry = true; }
            ];
          }
          {
            window-rule._children = [
              { match._props.is-active = false; }
              { opacity = 0.9; }
              # frost whatever shows through the 10% translucency above.
              # xray is left unset, which means it defaults on while a
              # background effect is active: the blur samples the backdrop
              # rather than the windows behind. set xray=false to sample those
              { background-effect.blur = true; }
            ];
          }
          {
            window-rule._children = [
              { match._props.app-id = "^org\\.pulseaudio\\.pavucontrol$"; }
              { match._props.app-id = "^nm-connection-editor$"; }
              { match._props.app-id = "^\\.blueman-manager-wrapped$"; }
              { match._props.app-id = "^QEMU$"; }
              { match._props.app-id = "^com\\.wayle\\.settings$"; }
              { match._props.app-id = "^steam$"; }
              { match._props.title = "^Open Folder$"; }
              { open-floating = true; }
            ];
          }
          {
            window-rule._children = [
              { match._props.app-id = "^steam_app_\\d+$"; }
              { open-fullscreen = true; }
            ];
          }
          {
            # terminals open half-width so a second one can be stacked beside
            # or into the first without a resize; everything else opens at 1.0
            window-rule._children = [
              { match._props.app-id = "^kitty$"; }
              { match._props.title = "^Virtual Machine Manager$"; }
              { default-column-width.proportion = 0.5; }
            ];
          }
        ];
    };
  };
}
