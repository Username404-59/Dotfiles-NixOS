{ ... }:

{
  # Enable networking
  networking = {
    useNetworkd = true;
    hostName = "stronk-lizard";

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
        7777 7778 27016
        8080 # Dev test port
        30309 # Port for torrents
      ];
      allowedUDPPorts = [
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

  # This makes booting faster:
  systemd.network.wait-online.enable = false;

  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSSEC = true;
      DNSOverTLS = "opportunistic";
      Domains = [ "~." ]; # Matches everything to avoid router nameserver
    };
  };
}
