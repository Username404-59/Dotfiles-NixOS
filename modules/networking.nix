{ isLaptop, config, pkgs, ... }:

{
  # Enable networking
  networking = {
    networkmanager = {
      enable = true;
      wifi.backend = "iwd";
      plugins = with pkgs; [
        networkmanager-openvpn
      ];

      dispatcherScripts = [
        { # Alternative to 'services.resolved.settings.Resolve.Domains = [ "~." ]', to use VPN DNS when available
          source = pkgs.writeShellScript "ignore-dhcp-dns" ''
            IFACE="$1"
            ACTION="$2"
            UUID="$CONNECTION_UUID"

            # Skip VPN connections so they keep their pushed DNS/domains
            case "$CONNECTION_TYPE" in
              vpn|wireguard|tun)
                exit 0
                ;;
            esac

            case "$ACTION" in
              up|dhcp4-change|dhcp6-change)
                if [ -n "$UUID" ]; then
                  ${config.networking.networkmanager.package}/bin/nmcli connection modify uuid "$UUID" \
                    ipv4.ignore-auto-dns yes \
                    ipv6.ignore-auto-dns yes || true
                fi
                ;;
            esac
          '';
        }
        { # Fixes my VPN tunnels persisting & breaking DNS
          source = pkgs.writeShellScript "cleanup-tun" ''
            IFACE="$1"
            ACTION="$2"
            NMCLI="${config.networking.networkmanager.package}/bin/nmcli"
            IP="${pkgs.iproute2}/bin/ip"
            AWK="${pkgs.gawk}/bin/awk"
            LOGGER="${pkgs.util-linux}/bin/logger"

            case "$ACTION" in
              vpn-down)
                for TUN in $($IP -o link show | $AWK -F': ' '/: tun[0-9]+:/ {print $2}'); do
                  $LOGGER -t cleanup-tun-nmcli "Deleting tunnel device via nmcli: $TUN"
                  $NMCLI device delete "$TUN" 2>/dev/null || true
                done
                ;;
              down)
                case "$IFACE" in
                   tun[0-9]*)
                     $LOGGER -t cleanup-tun-nmcli "Deleting tunnel device via nmcli: $IFACE"
                     $NMCLI device delete "$IFACE" 2>/dev/null || true
                    ;;
                esac
                ;;
            esac
          '';
        }
      ];
    };

    wireless.iwd.settings = {
      General = {
        AddressRandomization = "once";
      };
      Network = {
        EnableIPv6 = true;
      };
      Settings = {
        AutoConnect = true;
      };
      Rank = {
        BandModifier2_4GHZ = 1.0;
        BandModifier5GHZ = 1.1;
        BandModifier6GHZ = 2.0;
      };
    };

    nameservers = [
      # FDN DNS addresses
      "80.67.169.12#ns0.fdn.fr" "2001:910:800::12#ns0.fdn.fr"
      "80.67.169.40#ns1.fdn.fr" "2001:910:800::40#ns1.fdn.fr"
      # Cloudflare DNS addresses
      "1.1.1.2#security.cloudflare-dns.com" "2606:4700:4700::1112#security.cloudflare-dns.com"
      "1.0.0.2#security.cloudflare-dns.com" "2606:4700:4700::1002#security.cloudflare-dns.com"
    ];

    firewall = {
      allowedTCPPorts = [
        57621 # Spotify discovery port
        25565 25569 # Minecraft
        7777 7778 27016
        8080 # Dev test port
        8100 # Minecraft Bluemap port
        30309 # Port for torrents
      ];
      allowedUDPPorts = [
        5353 # Spotify discovery port
        24454 # Minecraft: Simple Voice
        7777 7778 27016 # Satisfactory dedicated server (etc) ports
        8080
        30309 # Port for torrents
      ];
    };

    stevenblack.enable = true;

    # Configure network proxy if necessary
    # proxy.default = "http://user:password@proxy:port/";
    # proxy.noProxy = "127.0.0.1,localhost,internal.domain";
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  services.joycond.enable = config.hardware.bluetooth.enable;

  # This makes booting faster:
  systemd.services.NetworkManager-wait-online.enable = false;

  services.blueman.enable = true;

  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSSEC = true;
      DNSOverTLS = "opportunistic";
    };
  };
}
