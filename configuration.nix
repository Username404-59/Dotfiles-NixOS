{ config, lib, functions, nixtamal, importFlake, ... }:

/*
  This should be in /srv/nixos/.

  To install git before first install:
  sudo nix-env --install git

  To install stuff using nix-env with my setup:
  nix-env -f '<nixpkgs>' --install package

  To rebuild for the first time:
  sudo NIX_CONFIG="$(cat /srv/nixos/binary-cache.conf)" nixos-rebuild boot --file /srv/nixos/system.nix --option extra-experimental-features "blake3-hashes auto-allocate-uids fetch-tree cgroups flakes"

  To force nixtamal lock on specific input:
  sudo nixtamal lock --force specific_input

  To make an ISO: (https://nixos.org/manual/nixos/stable/#sec-image-nixos-rebuild-build-image)
  sudo nixos-rebuild build-image --image-variant iso-installer

  To make a clean update:
  tput reset && sudo su - root
  nix-collect-garbage && nix-collect-garbage -d && nixos-rebuild switch
*/
let
  # self = final package set, super = pre-overlay nixpkgs
  # super.lib: avoids circular dependencies
  # self.callPackage: local packages can see each other and other overlays
  localPackagesOverlay = self: super: super.lib.packagesFromDirectoryRecursive {
    callPackage = self.callPackage;
    directory   = ./local_packages;
  };

  hyprlandOverlay = lib.composeManyExtensions [
    (importFlake nixtamal.hyprland).overlays.hyprland-packages
    (importFlake nixtamal.hyprland).overlays.hyprland-extras
    (final: prev: {
      hyprlandPlugins.hypr-darkwindow = functions.mkUnstable prev.hyprlandPlugins.hypr-darkwindow;
    })
  ];

  pkgs = import nixtamal.nixpkgs {
    config.allowUnfree = true;
    overlays = with nixtamal; [
      # CachyOS kernels repo
      (importFlake nix-cachyos-kernel).overlays.pinned
      # Nix-gaming overlay (for low_latency_layer)
      (importFlake nix-gaming).overlays.default
      # Nix-Citizen tools overlay (for dw-proton-bin notably)
      (importFlake nix-citizen).overlays.steamcompattools
      # AMD AI overlay
      (importFlake nix-amd-ai).overlays.default
      # Hyprland-git
      hyprlandOverlay
      # Local packages
      localPackagesOverlay
    ];
  };

  isLaptop =
    let
      powerSupplyDir = /sys/class/power_supply;
    in
      builtins.pathExists powerSupplyDir && lib.any (name: lib.hasPrefix "BAT" name) (builtins.attrNames (builtins.readDir powerSupplyDir));
in
{
  nixpkgs.pkgs = pkgs; # Uses the nixtamal nixpkgs
  _module.args.isLaptop = isLaptop;

  imports =
    [
      ./workarounds.nix
      ./hardware-configuration.nix # Results of the hardware scan ("nixos-generate-config" command; Note: I have to remove swapDevices from there and put "swap" partlabel on the partition)
      ./modules/filesystems.nix
      "${nixtamal.home-manager}/nixos"
      "${nixtamal.catppuccin}/modules/nixos"
      "${nixtamal.nix-cachyos-settings}/module.nix"
      ./modules/bootloader.nix
      ./modules/encryption.nix
      ./modules/system-packages.nix
      ./modules/steam.nix
      ./modules/security.nix
      ./modules/fonts.nix
      ./modules/hyprland.nix
      ./modules/kernel.nix
      ./modules/ccache.nix
      ./modules/networking.nix
      ./modules/mesa.nix
      ./modules/audio.nix
      ./modules/ananicy.nix
      ./modules/printing.nix
      ./modules/virtualisation.nix
      ./modules/eac.nix

      ./common/amd-ai-config.nix
      ./common/neovim-config.nix

      ./machines/${
        if isLaptop then "laptop" else "desktop"
      }/local.nix

      # ISO installer building stuff:
      ./ISO/iso.nix
    ];

  home-manager.useUserPackages = true; # Puts user packages in /etc/profiles
  home-manager.useGlobalPkgs = false; # Home-manager inherits the pkgs path since NixOS 20.09 (unlike what the docs seem to say), meaning it uses my pinned nixpkgs source already

  nix.package =
  # Upstream:
  /*with pkgs;
    if lib.versionOlder nixVersions.latest.version nixVersions.git.version
    then nixVersions.git
    else nixVersions.latest;
  */
  # Determinate Nix:
  functions.flakePackage nixtamal.determinate-nix;

  nix.channel.enable = false; # Channels are not needed / useless with nixtamal
  nix.nixPath = [
    "nixpkgs=${nixtamal.nixpkgs}" # Fixes <nixpkgs> (which nixtamal uses for some reason when fetching patches as of writing)
    "nixos-system=${toString ./system.nix}"
    "nixos-config=${toString ./configuration.nix}"
  ];
  nix.settings = {
    auto-optimise-store = true;
    fallback = true;
    experimental-features = [
      "nix-command"
      "blake3-hashes"
      "auto-allocate-uids"
      "fetch-tree"
      "cgroups"
      "flakes"
    ]; # blake3 is for nixtamal. https://nix.dev/manual/nix/stable/development/experimental-features
    auto-allocate-uids = true;
    use-cgroups = true;

    trusted-users = [ "@wheel" ];
  };
  environment.variables.NIX_CONFIG = builtins.readFile ./binary-cache.conf; # This way I use a file instead of nix.settings.substituters etc

  # Makes nix chill
  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";

  catppuccin = {
    autoEnable = true;
    enable = true;
    accent = "red";
    flavor = "mocha";
  };

  # Set your time zone.
  time.timeZone = "Europe/Paris";

  # Select internationalisation properties.
  i18n.defaultLocale = "fr_FR.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fr_FR.UTF-8";
    LC_IDENTIFICATION = "fr_FR.UTF-8";
    LC_MEASUREMENT = "fr_FR.UTF-8";
    LC_MONETARY = "fr_FR.UTF-8";
    LC_NAME = "fr_FR.UTF-8";
    LC_NUMERIC = "fr_FR.UTF-8";
    LC_PAPER = "fr_FR.UTF-8";
    LC_TELEPHONE = "fr_FR.UTF-8";
    LC_TIME = "fr_FR.UTF-8";
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "fr";
    variant = "";
  };

  environment.sessionVariables.XKB_DEFAULT_LAYOUT = config.services.xserver.xkb.layout;

  # Configure console keymap
  console.keyMap = "fr";

  # To manage my users from here:
  services.userborn.enable = true;

  # User account(s)
  users.mutableUsers = false;
  users.users = {
    "doggo" = {
      isNormalUser = true;
      description = "Charlie Quinet";
      extraGroups = [ "networkmanager" "wheel" "networkmanager" "video" "input" "audio" "kvm" "uinput" "vboxusers" "cdrom" ];
      hashedPassword = "$y$jFT$K3p0rTNfwdG/AoPZ3ztMT.$nrjgumjA5CNQKp/ZZNGk0Swj.D/ThEKswBIuwiKs9C2"; # mkpasswd -m yescrypt --rounds 11
    };
  };

  home-manager.extraSpecialArgs = {
    inherit nixtamal importFlake hyprlandOverlay localPackagesOverlay isLaptop;
  };
  home-manager.users.doggo = import ./home/doggo/doggo.nix;

  cachyos.settings = {
    enable = true;
    zram.enable = false;
    sysctl.enable = true;
    ioSchedulers.enable = true;
    audio.enable = true;
    storage.enable = true;
    thp.enable = true;
    ntsync.enable = true;
    nvidia.enable = true;
    watchdogBlacklist.enable = true;
    oomd.enable = true;
  };

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = true;
      AllowUsers = null;
      UseDns = true;
      X11Forwarding = true;
      PermitRootLogin = "prohibit-password";
    };
  };

  # journalctl configuration
  services.journald.settings.Journal.MaxRetentionSec = "1day";

  # To disable the firewall altogether.
  # networking.firewall.enable = false;

  # Replaces /bin/sh with dash (which is faster than bash)
  environment.binsh = "${
    (functions.mkWithCFlags pkgs.dash "-Ofast -flto -fwhole-program -fno-unroll-loops")
  }/bin/dash";

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "26.11"; # Did you read the comment?
}
