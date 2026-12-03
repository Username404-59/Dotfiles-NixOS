{ pkgs, lib, config, isLaptop, nixtamal, ... }:

{
  systemd.package = pkgs.cachyosKernels.systemd-with-signed-bootloader;

  /*
  * sudo sbctl create-keys
  * sudo sbctl enroll-keys --microsoft --firmware-builtin --custom --ignore-immutable
  * sudo nixos-rebuild boot --install-bootloader
  */
  systemd.tmpfiles.rules = let
    cachyos-eac-signing-key = pkgs.callPackage "${nixtamal.nix-cachyos-kernel}/eac/cachyos-key.nix" {};
  in [
    "C ${config.boot.loader.efi.efiSysMountPoint}/cachyos-eac-ca.der 0644 root root - ${cachyos-eac-signing-key}/cachyos-eac-ca.der"
    "C /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der 0400 root root - ${cachyos-eac-signing-key}/cachyos-eac-ca.der"
  ];

  specialisation.easy-anti-cheat.configuration = { # TODO Include in default config when NixOS finally supports secureboot with its own keys
    boot.kernelPackages = lib.mkOverride 49 pkgs.cachyosKernels.linuxPackages-cachyos-eac;
    hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.latest;

    boot.kernelParams = lib.mkAfter [
      "lockdown=integrity"
      "iommu.passthrough=0"
      "intel_iommu=on"
      "amd_iommu=force_isolation"
      "module.sig_enforce=1"
      "sysctl.kernel.kexec_load_disabled=1"

      "cpufreq.default_governor=${if isLaptop then "schedutil" else "performance"}" # See below
    ];
    security.lsm = lib.mkForce [
      "landlock"
      "lockdown"
      "yama"
      "integrity"
      "bpf"
    ];
    boot.kexec.enable = false;

    # Can't build anything since this is a repackaged binary kernel
    boot.kernelPatches = lib.mkForce [ ];
    boot.extraModulePackages = lib.mkForce [ ];

    # Other stuff broken by binary repackage
    powerManagement.cpuFreqGovernor = lib.mkForce null; # non-null values pull in cpupower which is broken
  };
}