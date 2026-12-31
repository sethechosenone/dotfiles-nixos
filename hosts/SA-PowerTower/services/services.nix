{ pkgs, config, lib, ... }: {
  nixpkgs.overlays = [
    (final: prev: {
#      openrgb-unstable = prev.openrgb.overrideAttrs (oldAttrs: {
#        version = "unstable-git";
#        src = prev.fetchFromGitHub {
#          owner = "CalcProgrammer1";
#          repo = "OpenRGB";
#          rev = "master";
#          hash = "sha256-XhDDQODuuwo6aDPWEhXMd1fF9Y3MRodGwX70bXwiA78=";
#        };
#        patches = [];
#        postPatch = "patchShebangs scripts/build-udev-rules.sh";
#        postInstall = (oldAttrs.postInstall or "") + ''
#          if [ -f $out/lib/udev/rules.d/60-openrgb.rules ]; then
#            substituteInPlace $out/lib/udev/rules.d/60-openrgb.rules \
#              --replace-fail '/usr/bin/env' '${pkgs.coreutils}/bin/env' \
#              --replace-quiet '/bin/sh' '${pkgs.bash}/bin/sh'
#          fi
#        '';
#      });
    })
    # Build CUDA kernels only for the RTX 4080 (sm_89) instead of every arch;
    # the default builds all of them and gets OOM killed.
    (final: prev: {
      ollama-cuda = prev.ollama-cuda.override { cudaArches = [ "sm_89" ]; };
    })
  ];
  services = {
    openrgb-effects.enable = true;
    hardware = {
      deepcool-digital-linux.enable = true;
      openrgb = {
        enable = true;
        motherboard = "amd";
      };
    };
    udev.extraRules = ''
      SUBSYSTEM=="kvmfr", OWNER="root", GROUP="kvm", MODE="0660"
      ACTION=="add", SUBSYSTEM=="usb", ATTRS{idVendor}=="0b05", ATTRS{idProduct}=="1aae", ATTR{power/autosuspend_delay_ms}="-1"
    '';
    openssh = {
      enable = true;
      openFirewall = true;
      settings = {
        PasswordAuthentication = false;
        PermitRootLogin = "no";
      };
    };
    ollama = {
      enable = true;
      package = pkgs.ollama-cuda;
      loadModels = [ "gemma4:26b-a4b-it-qat" ];
      openFirewall = true;
      host = "172.30.0.1";
      environmentVariables = {
        OLLAMA_CONTEXT_LENGTH = "131072";
        OLLAMA_FLASH_ATTENTION = "1";
        OLLAMA_KV_CACHE_TYPE = "q8_0";
      };
    };
  };
  systemd.services.cloudflared = {
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token $TUNNEL_TOKEN";
      EnvironmentFile = config.sops.secrets.cloudflare-token.path;
      Restart = "always";
    };
  };
  systemd = {
    tmpfiles.rules = [ "f /dev/shm/looking-glass 0660 seth qemu-libvirtd -" ];
    services = {
      deepcool-digital-linux.environment.LD_LIBRARY_PATH = "${config.hardware.nvidia.package}/lib";
      systemd-suspend.serviceConfig.Environment = "SYSTEMD_SLEEP_FREEZE_USER_SESSIONS=false";
      reload-systemd-vconsole-setup.serviceConfig.ExecStart = lib.mkForce (pkgs.writeShellScript "reset-console" ''
        until test -c /dev/dri/card1; do sleep 1; done
        ${pkgs.systemd}/lib/systemd/systemd-vconsole-setup
      '');
      # CHAIN OF COMMANDS NEEDED TO SLEEP:
      # -- before suspend --
      # sleep 1; hyprctl dispatch dpms off; sleep 3
      # -- after suspend --
      # hyprctl dispatch dpms on; sleep [some amount of time]; hyprctl reload
      hyprland-pre-suspend = {
        description = "Turn off monitors before suspend";
        before = [ "sleep.target" ];
        wantedBy = [ "sleep.target" ];
        serviceConfig = {
          Type = "oneshot";
          User = "seth";
          ExecStart = "${pkgs.writeShellScript "hyprland-pre-suspend" ''
            export HYPRLAND_INSTANCE_SIGNATURE=$(${pkgs.coreutils}/bin/ls /run/user/$UID/hypr/ 2>/dev/null | ${pkgs.coreutils}/bin/head -n1)
            sleep 1
            ${pkgs.hyprland}/bin/hyprctl dispatch dpms off
            sleep 3
          ''}";
        };
      };
      hyprland-post-resume = {
        description = "Fix monitors after suspend on hybrid GPU setup";
        after = [ "suspend.target" ];
        wantedBy = [ "suspend.target" ];
        serviceConfig = {
          Type = "oneshot";
          User = "seth";
          ExecStart = "${pkgs.writeShellScript "hyprland-post-resume" ''
            export HYPRLAND_INSTANCE_SIGNATURE=$(${pkgs.coreutils}/bin/ls /run/user/$UID/hypr/ 2>/dev/null | ${pkgs.coreutils}/bin/head -n1)
            ${pkgs.hyprland}/bin/hyprctl dispatch dpms on
            sleep 1
            ${pkgs.hyprland}/bin/hyprctl reload
          ''}";
        };
      };
    };
  };
}
