{ config, lib, pkgs, functions, ...}:

{

  boot.extraModulePackages = with config.boot.kernelPackages; [
    nct6687d
    r8125
  ];

  boot.kernelModules = [
    "nct6687" # d disappears in actual module name
    "r8125" # Replaces r8169
  ];

  # To give priority to r8125
  boot.extraModprobeConfig = ''
    softdep r8169 pre: r8125
  '';

  # TODO: Remove this if my laptop & desktop ever end up having the same microarchitecture
  boot.kernelPackages = lib.mkForce pkgs.cachyosKernels.linuxPackages-cachyos-bore-lto-x86_64-v3;

  # CRU screen overclocking
  hardware.firmware = [
    (pkgs.runCommandLocal "custom-edids" {} ''
      mkdir -p $out/lib/firmware/edid
      cp ${./PHL_243V5_OC_77HZ.bin} $out/lib/firmware/edid/PHL_243V5_OC_77HZ.bin
      cp ${./MO34WQC36_OC_365HZ.bin} $out/lib/firmware/edid/MO34WQC36_OC_365HZ.bin
    '')
  ];

  boot.kernelParams = [
    "drm.edid_firmware=HDMI-A-5:edid/PHL_243V5_OC_77HZ.bin,DP-3:edid/MO34WQC36_OC_365HZ.bin"
  ];

  programs.coolercontrol.enable = true;
  # To fix it with my immutable /etc setup
  environment.etc."coolercontrol".source = "/var/lib/coolercontrol";
  systemd.services.coolercontrold.serviceConfig.StateDirectory = "coolercontrol";

  powerManagement.cpuFreqGovernor = "performance";

  networking.hostName = "lizard";
}
