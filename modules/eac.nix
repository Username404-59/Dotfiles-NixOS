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

  specialisation.easy-anti-cheat.configuration = let # TODO Include in default config when NixOS finally supports secureboot with its own keys
    kernel_packages = pkgs.cachyosKernels.linuxPackages-cachyos-eac;

    nvidia_branch = "latest";
    nvidia_package = config.boot.kernelPackages.nvidiaPackages.latest;
    nvidia_module = kernel_packages.nvidiaPackages.latest.open;

    service_name = "easyanticheat_eos";
    service_binary = "/usr/local/bin/${service_name}";
    service_libraries = [
      config.systemd.package
      pkgs.stdenv.cc.cc.lib
    ];
  in {
    boot.kernelPackages = lib.mkOverride 49 kernel_packages;
    hardware.nvidia.package = lib.mkForce nvidia_package;
    hardware.nvidia.branch = lib.mkForce nvidia_branch;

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
    # Removes out-of-tree modules except nvidia
    boot.extraModulePackages = lib.mkForce [ nvidia_module ];

    # Other stuff broken by binary repackage
    powerManagement.cpuFreqGovernor = lib.mkForce null; # non-null values pull in cpupower which is broken

    # --- EAC service ---

    # Needed by EAC installer
    security.polkit.enablePkexecWrapper = true;

    programs.nix-ld.libraries = service_libraries;

    # Directories the installer writes into
    systemd.tmpfiles.rules = [
      "d /usr/local/bin 0755 root root -"
      "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
    ];

    systemd.sockets.${service_name} = {
      wantedBy = [ "sockets.target" ];
      socketConfig.ListenSequentialPacket = "@${service_name}";
    };

    systemd.services.${service_name} = {
      description = "Easy Anti-Cheat (Epic Online Services)";
      requires = [ "${service_name}.socket" ];
      startLimitIntervalSec = 10;
      startLimitBurst = 20;
      # Does nothing until the launcher has installed the binary
      unitConfig.ConditionPathExists = service_binary;
      environment = {
        EAC_MODE_SERVICE = "1";
        NIX_LD = pkgs.stdenv.cc.bintools.dynamicLinker;
        NIX_LD_LIBRARY_PATH = lib.makeLibraryPath service_libraries;
      };
      serviceConfig = {
        ExecStart = service_binary;
        Type = "notify";
        NonBlocking = true;
        TimeoutStartSec = 10;
      };
    };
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