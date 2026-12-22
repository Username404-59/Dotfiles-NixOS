{ config, pkgs, nixtamal, functions, hyprlandOverlay, localPackagesOverlay, steam_env, lib, importFlake, ... }:

{
  home.username = "doggo";
  home.homeDirectory = "/home/doggo";
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    desktop     = "${config.home.homeDirectory}/Bureau";
    documents   = "${config.home.homeDirectory}/Documents";
    download    = "${config.home.homeDirectory}/Téléchargements";
    music       = "${config.home.homeDirectory}/Musique";
    pictures    = "${config.home.homeDirectory}/Images";
    videos      = "${config.home.homeDirectory}/Vidéos";
    templates   = "${config.home.homeDirectory}/Modèles";
    publicShare = "${config.home.homeDirectory}/Public";
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.android_sdk.accept_license = true;
  nixpkgs.overlays = [
    (import nixtamal.dolphin-overlay)
    (importFlake nixtamal.nix-citizen).overlays.default
    hyprlandOverlay
    localPackagesOverlay
  ];

  home.packages = with pkgs; [
    kdePackages.kate
    kdePackages.qtsvg # Needed for icons in KDE Dolphin
    kdePackages.dolphin
    kdePackages.ark zip unzip
    kdePackages.kio # For network shares
    kdePackages.kio-fuse
    kdePackages.kio-extras
    kdePackages.gwenview
    kdePackages.filelight
    kdePackages.kdenlive
    qalculate-qt
    mission-center
    ani-cli
    ((import nixtamal.nix-jetbrains-plugins).lib.buildIdeWithPlugins pkgs intellij-idea [
      #"org.jetbrains.plugins.clion.radler"
      #"com.intellij.cmake"
      "com.jetbrains.rust"
      "com.utopia-rise.godotjvmideaplugin"
      "io.github.salatmaster.direnv"
    ])
    clion # TODO Remove CLion and use the IntelliJ IDEA plugin instead when finally possible
    #androidStudioPackages.canary.full
    #androidStudioForPlatformPackages.canary # Android studio but better for AOSP dev
    #git-repo # Android dev tool
    lmms-full qpwgraph
    gnome-feeds
    vulkan-tools mesa-demos # vkcube & glxgears
    #spotifywm # Lets me make a hyprland window rule for spotify. Currently commented out because spicetify pulls it.
    libreoffice-qt
    libnotify # For the "notify-send" utility
    gimp-with-plugins
    qbittorrent-enhanced
    nixpkgs-review
    scrcpy qtscrcpy
    ascii-draw
    orca-slicer
    kcc # alternative to calibre for comics / mangas. KindleGen has to be downloaded from here: https://archive.org/download/kindlegen2.9/kindlegen_linux_2.6_i386_v2_9.tar.gz

    # Gaming packages:
    (rsi-launcher.override { extraEnvVars = steam_env; })
    osu-lazer-bin
    godot
    wowup-cf
    dolphin-emu cemu azahar eden # Emulators
    (functions.wrapWithNoPreload_env mcpelauncher-ui-qt false {
      force_gl_renderer = "Adreno (TM) 740"; # Fixes vibrant visuals (https://github.com/minecraft-linux/mcpelauncher-manifest/issues/1827#issuecomment-4476906437)
    })
    moonlight-qt
    (import "${nixtamal.hytale-launcher}/package.nix" { inherit pkgs; }).hytale-launcher
    (epic-games-launcher.override {
      extraEnv = steam_env // {
        VKD3D_CONFIG = "no_descriptor_heap"; # TODO Remove when it doesn't break anymore with e.g fortnite
      };
    })
    (functions.wrapWithNoPreload r2modman true)

    # Virtualisation stuff
    #winboat # TODO Uncomment when winboat v1.0.0 is released
  ];

  imports = [
    ./catppuccin-config.nix
    ./hyprland-config.nix
    ./wayle-config.nix
    ./rofi-config.nix
    ./kitty-config.nix
    ./discord-config.nix
    ./firefox-config.nix
    ./chromium-config.nix
    ./mime-config.nix
    ./mpv-config.nix
    ./spicetify-config.nix
    ./minecraft-config.nix
    ./ableton-config.nix
    ./flatpak-packages.nix
  ];

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    style.name = "kvantum";
  };

  programs.bash.enable = true; # Needed for session variables
  home.sessionVariables = {
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
    QT_AUTO_SCREEN_SCALE_FACTOR = "1";

    PROTON_USE_NTSYNC = "1";
    PROTON_ENABLE_WAYLAND = "1";
    DISABLE_LAYER_MESA_ANTI_LAG = "1";
    LOW_LATENCY_LAYER = "1";
    # Note: set LOW_LATENCY_LAYER_REFLEX = "1" for games with nvidia reflex
    # (or some like cyberpunk 2077 where anti-lag 2 is supported but is worse than reflex and/or none)

    NIXOS_OZONE_WL = "1"; # Makes electron apps (e.g discord & spotify) use wayland
  };

  programs = {
    mangohud = {
      enable = true;
      settings = {
        no_display = true; # Hide by default
        gpu_stats = true;
        gpu_temp = true;
        gpu_junction_temp = true;
        gpu_core_clock = true;
        gpu_mem_temp = true;
        gpu_mem_clock = true;
        gpu_power = true;
        gpu_fan = true;
        gpu_voltage = true;
        cpu_stats = true;
        cpu_mhz = true;
        vram = true;
        fps = true;
        frametime = true;
        gpu_name = true;
        vulkan_driver = true;
        wine = true;
        winesync = true;
        frame_timing = true;
        text_outline = true;
      };
    };

    yt-dlp = {
      enable = true;
      settings = {
        embed-thumbnail = true;
        add-metadata = true;
        format = "bestvideo+bestaudio/best";
        merge-output-format = "mkv";
      };
    };

    obs-studio = {
      enable = true;

      plugins = with pkgs.obs-studio-plugins; [
        wlrobs
        obs-backgroundremoval
        obs-pipewire-audio-capture
        obs-vaapi
        obs-gstreamer
        obs-vkcapture
        distroav
        obs-move-transition
        advanced-scene-switcher
        obs-source-clone
        obs-aitum-multistream
        input-overlay
      ];
    };

    calibre.enable = true;

    # Useful for projects with a .envrc
    direnv.enable = true;

    # To show indications when a command is not found but exists in pkgs
    nix-index.enable = true;
  };

  xdg.autostart.enable = true;
  home.preferXdgDirectories = true;

  home.stateVersion = "26.11";
}
