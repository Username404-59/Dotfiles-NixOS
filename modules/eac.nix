{ pkgs, lib, config, isLaptop, nixtamal, ... }:

{
  imports = [
    "${nixtamal.nix-cachyos-kernel}/eac/modules/cachyos-eac.nix"
    "${nixtamal.nix-cachyos-kernel}/eac/modules/epic-eac.nix"
  ];

  # For signed systemd
  cachyos-eac.enableBootloader = true;

  /*
  * sudo sbctl create-keys
  * sudo sbctl enroll-keys --microsoft --firmware-builtin --custom --ignore-immutable
  * sudo nixos-rebuild boot --install-bootloader
  */
  systemd.tmpfiles.rules = [
    "C ${config.boot.loader.efi.efiSysMountPoint}/cachyos-eac-ca.der 0644 root root - ${pkgs.cachyosKernels.cachyos-eac-signing-key}/cachyos-eac-ca.der"
    "C /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der 0400 root root - ${pkgs.cachyosKernels.cachyos-eac-signing-key}/cachyos-eac-ca.der"
  ];

  specialisation.easy-anti-cheat.configuration = let # TODO Include in default config when NixOS finally supports secureboot with its own keys
    kernel_packages = pkgs.cachyosKernels.linuxPackages-cachyos-eac;

    nvidia_package = config.boot.kernelPackages.nvidiaPackages.latest;
    nvidia_module = kernel_packages.nvidiaPackages.latest.open;
  in {
    services.epic-eac.enable = true;
    cachyos-eac.enable = true;

    boot.kernelPackages = lib.mkOverride 49 kernel_packages;
    boot.extraModulePackages = lib.mkForce ([
      nvidia_module
    ] ++ lib.optional (!isLaptop) kernel_packages.r8125); # Just in case; I use it in machines/desktop/local.nix as of writing

    boot.kernelParams = lib.mkAfter [
      #"amd_iommu=force_isolation" # Unneeded as of writing because EAC lets amd gpu bypass it
      "cpufreq.default_governor=${if isLaptop then "schedutil" else "performance"}"
    ];
    powerManagement.cpuFreqGovernor = lib.mkForce null;
  };

  # To sign my other kernels
  boot.loader.systemd-boot.extraInstallCommands = lib.mkAfter ''
    for entry in "${config.boot.loader.efi.efiSysMountPoint}"/loader/entries/nixos*.conf; do
      [ -f "$entry" ] || continue
      if ${pkgs.gnugrep}/bin/grep -Fq ' (easy-anti-cheat)' "$entry"; then
        continue
      fi

      kernel="$(${pkgs.gawk}/bin/awk '$1 == "linux" { print $2; exit }' "$entry")"
      [ -n "$kernel" ] || continue
      ${pkgs.sbctl}/bin/sbctl sign --save "${config.boot.loader.efi.efiSysMountPoint}$kernel"
    done
  '';
}
