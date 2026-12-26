{ config, pkgs, lib, ... }:

{
  boot.kernelParams = [
    "sysrq_always_enabled=1"
    "mitigations=off"
    "split_lock_detect=off"
    "intel_pstate=active"
  ];

  powerManagement.cpuFreqGovernor = "powersave"; # powersave scales dynamically with intel_pstate=active
  systemd.services.set-epp = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      for f in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
        echo balance_power > "$f"
      done
    '';
  };

  boot.zswap = {
    enable = true;
    compressor = "zstd";
    shrinkerEnabled = true;
  };

  boot.kernel.sysfs.boot.kernel.mm.transparent_hugepage = {
    enabled = "always";
    defrag = "defer+madvise";
    shmem_enabled = "within_size";
  };

  hardware = {
    enableAllFirmware = true;
  };

  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-server;

  boot.kernelPatches = [ ];

  boot.extraModulePackages = [];

  boot.kernelModules = [];

  boot.blacklistedKernelModules = [];

  boot.kernel.sysctl = {
    #"vm.swappiness" = 30; # Already set by cachyos settings
    "vm.max_map_count" = 16777216;
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.core.default_qdisc" = "cake"; # / "cake_mq"
  };
}
