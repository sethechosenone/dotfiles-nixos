# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ lib, pkgs, config, inputs, ... }: {
  nix = {
   package = pkgs.nixVersions.stable;
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      trusted-users = [ "root" "@wheel" ];
      allowed-users = [ "root" "@wheel" ];
      substituters = [ "https://cache.nixos.org" "https://hyprland.cachix.org" ];
      trusted-public-keys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" ];
      builders-use-substitutes = true;
    };
    buildMachines = [{
      hostName = "arm-builder";
      system = "aarch64-linux";
      sshKey = "/root/.ssh/id_ed25519";
      maxJobs = 4;
      speedFactor = 10;
      supportedFeatures = [ "nixos-test" "benchmark" "big-parallel" "kvm" ];
      mandatoryFeatures = [];
    }];
    distributedBuilds = true;
    gc = {
      automatic = true;
      dates = [ "0 1 * * 0" ];
    };
  };

  # Automatic monthly system updates for desktop machines
  system = {
    autoUpgrade = let
      desktopHosts = [ "SA-Framework12" "SA-Framework16" "SA-PowerTower" ];
      isDesktop = builtins.elem config.networking.hostName desktopHosts;
    in lib.mkIf isDesktop {
      enable = true;
      flake = inputs.self.outPath;
      flags = [
        "--update-input" "nixpkgs"
        "--update-input" "home-manager"
        "--update-input" "nixos-hardware"
        "--update-input" "stylix"
        "--update-input" "sops-nix"
        "--update-input" "nixcord"
        "--update-input" "firefox-addons"
        "--update-input" "led-matrix-sysinfo"
        "--update-input" "openrgb-effects"
        "--commit-lock-file"
        "-L"
      ];
      dates = "monthly";
      allowReboot = false;
      operation = "switch";
      persistent = true;
    };
    activationScripts.sign-memtest = "${pkgs.sbctl}/bin/sbctl sign /boot/efi/memtest86plus/memtest86plus.efi || true";
  };

  nixpkgs = {
    overlays = [ (final: prev: { sudo = prev.sudo.override { withInsults = true; }; }) ];
    config = {
      allowUnfree = true;
      permittedInsecurePackages = [ "python3.14-ecdsa-0.19.2" ]; # remove once fixed upstream
    };
  };

  boot = {
    enableContainers = true;
    loader = {
      limine = {
        enable = true;
        secureBoot.enable = true;
        maxGenerations = 20;
        additionalFiles."efi/memtest86plus/memtest86plus.efi" = pkgs.memtest86plus.efi;
        extraEntries = ''
          /+Utilities
          //MemTest86+
          protocol: efi
          comment: Diagnose system memory issues and stress-test RAM modules
          image_path: boot():/efi/memtest86plus/memtest86plus.efi
          //UEFI Shell
          protocol: efi
          comment: Command-line shell for running UEFI applications (requires secure boot)
          image_path: boot():/efi/shell/shell.efi
        '';
      };
      efi.canTouchEfiVariables = true;
    };
    kernel.sysctl."kernel.sysrq" = 1;
    kernelPackages = pkgs.linuxPackages_latest;
    kernelParams = [
      "drm.panic_screen=qr_code"
      "init_on_free=1"
      "init_on_alloc=1"
      "rd.systemd.show_status=true"
    ];
    secure-efi-shell = {
      enable = true;
      addBootEntry = false; # we're doing it ourselves
    };
    plymouth.enable = true;
    extraModprobeConfig = "options cfg80211 ieee80211_regdom=\"US\"";
  };

  networking = {
    networkmanager = {
      enable = true;
      plugins = with pkgs; [ networkmanager-openvpn ];
    };
    nat = {
      enable = true;
      internalInterfaces = [ "enp193s0f3u2u2" "wlp193s0f3u2u2" ];
      externalInterface = "wlp1s0";
    };
    firewall = {
      trustedInterfaces = [ "enp193s0f3u2u2" ];
      interfaces."wlp193s0f3u2u2" = {
        allowedUDPPorts = [ 53 67 ];
        allowedTCPPorts = [ 53 ];
      };
    };
  };

  time.timeZone = "America/New_York";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  console = {
    packages = [ pkgs.powerline-fonts ];
    font = "ter-powerline-v24b";
    earlySetup = true;
    keyMap = lib.mkDefault "us";
    useXkbConfig = true; # use xkb.options in tty.
  };

  # systemd-vconsole-setup loses the race against plymouthd for control of
  # the VT ("All allocated virtual consoles are busy, will not configure
  # key mapping and font"), so our console font never actually gets applied.
  # Re-run it once Plymouth releases the console.
  systemd.services.restore-console-font-after-plymouth = {
    description = "Restore console font after Plymouth releases the VT";
    after = [ "plymouth-quit.service" ];
    wants = [ "plymouth-quit.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${config.systemd.package}/bin/systemctl restart systemd-vconsole-setup.service";
    };
  };

  hardware = {
    flipperzero.enable = builtins.elem config.networking.hostName [ "SA-Framework16" "SA-PowerTower" ];
    wirelessRegulatoryDatabase = true;
    graphics.enable = true;
    bluetooth.enable = true;
    sane = {
      enable = true;
      extraBackends = with pkgs; [ hplipWithPlugin ];
    };
    onlykey.enable = true;
  };
  
  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users = {
    seth = {
      isNormalUser = true;
      initialPassword = "change-me-after-install!"; # change this after first login!
      extraGroups = [
        "wheel"  "video"  "audio"  "networkmanager"
        "lp"  "scanner"  "libvirtd"  "dialout"
        "adbusers"  "wireshark"  "kvm"  "tss"  "input"
      ] ++ lib.optionals (config.networking.hostName == "SA-PowerTower") [
        "i2c"
      ];
      packages = with pkgs; [
        tree  hyprpicker  hyprsysteminfo  dconf  nixpkgs-fmt
        nmap  metasploit  onlykey  onlykey-cli  onlykey-agent
        protonmail-desktop proton-vpn  libreoffice  signal-desktop
      ];
      shell = pkgs.zsh;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH9xlfU47R64W8FucsZ+kRq4nTmptXXomUkz4bFJyBE8 seth@SA-Framework16"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPNh0st4w3qchaLTrRHKdI5W2omWKZ+9nUNBgO9e69E4 seth@SA-PowerTower"
      ];
    };
    root.shell = pkgs.zsh;
  };
  
  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment = {
    defaultPackages = with pkgs; [
      nil
      rsync
      strace
    ];
    systemPackages = with pkgs; [
      wget  meson  wayland-protocols  wayland-utils  wl-clipboard  wlroots  #wf-recorder
      pavucontrol  pamixer  man-pages  man-pages-posix  brightnessctl  glib  sl  sbctl
      file  usbutils  mpv  imv  ripgrep  rdap  dig  nautilus  android-tools  tio  jq
      dmidecode  i2c-tools  zip  unzip  tpm2-tools  sops  age  comma  libguestfs-with-appliance
      iw
    ];
    sessionVariables = {
      NIXOS_OZONE_WL = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "wayland";
    };
    etc."hosts".mode = "0644";
  };

  security = {
    tpm2 = {
      enable = true;
      pkcs11.enable = true;
      tctiEnvironment.enable = true;
    };
    apparmor = {
      enable = true;
      killUnconfinedConfinables = true;
    };
    protectKernelImage = true;
    rtkit.enable = true;
    sudo = {
      package = pkgs.sudo.override { withInsults = true; };
      execWheelOnly = true;
    };
    pam = {
      services = {
        hyprlock.text = ''
          auth sufficient ${pkgs.linux-pam}/lib/security/pam_unix.so try_first_pass likeauth nullok
          auth sufficient ${pkgs.linux-pam}/lib/security/pam_fprintd.so
          auth include login
        '';
        polkit-1.fprintAuth = false; # really wonky with hyprpolkitagent unfortunately :(
        # greetd.fprintAuth = false; # fscrpyt decryption will not take place if fingerprint is used
        fscrypt.fprintAuth = false; # will break passphrase encryption otherwise, learned that the hard way :/
      };
      enableFscrypt = true;
    };
    polkit.enable = true;
  };

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "23.11"; # Did you read the comment?

}
