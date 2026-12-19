{ config, pkgs, lib, isLaptop, functions, ... }:

let
  menu_name = "rofi";
  menu = "${menu_name} -show drun -run-command 'app2unit -- {cmd}'";
  uwsm = "uwsm app --";
  terminal = "kitty";
  fileManager = "dolphin";
  mpv_options = "volume=0";
  mainMod = "SUPER_L";

  mocha = {
    peach = "rgb(fab387)";
  };

  hyprctl = "${pkgs.hyprland}/bin/hyprctl";

  find_monitor = id: "$(${hyprctl} monitors -j | jq -r \".[] | select(.id==${toString id}) | .name\")";

  mkVideoWallpaper = id:
    let
      name = "doggo-video-wallpaper-${id}";
      format = "mkv";
    in
    "$(${pkgs.writeShellApplication {
      inherit name;

      runtimeInputs = [ pkgs.yt-dlp ];

      text = ''
        file="${config.xdg.dataHome}/wallpapers/${id}.${format}"
        if [[ ! -f "$file" ]]; then
          mkdir -p "$(dirname "$file")"
          yt-dlp \
            -f "bestvideo+bestaudio/best" \
            --no-playlist \
            --audio-quality 0 \
            --merge-output-format ${format} \
            --no-embed-thumbnail \
            -o "$file" \
            "https://www.youtube.com/watch?v=${id}" >&2
        fi

        echo $file
      '';
    }}/bin/${name})";

  backgrounds_commands = [
    "swaybg -i ${./backgrounds/ubuntu_budgie_wallpaper1.jpg} -o ${find_monitor 0}"
  ] ++ lib.optionals (!isLaptop) [
    "murale ${mkVideoWallpaper "ketQTGwA4Lo"} -o ${find_monitor 1} --mpv-options \"${mpv_options}\""
  ];

  battery_check = lib.getExe (pkgs.writeShellScriptBin "battery_check" ''
    busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery | grep -q true
  '');

  border_animation = { leaf = "borderangle"; enabled = true; speed = 20.0; bezier = "linear"; style = "loop"; };
  border_animation_lua = "hl.animation(${lib.generators.toLua { multiline = false; } border_animation})";
  border_no_loop_lua = "hl.animation(${lib.generators.toLua { multiline = false; } (border_animation // {
    # Avoids consuming a lot of my laptop's battery:
    # https://wiki.hypr.land/0.55.0/Configuring/Advanced-and-Cool/Animations/#:~:text=Warning
    enabled = false; style = "";
  })})";

  # Start(/stop) my backgrounds on (un)plug
  watch-ac-plug = pkgs.writeShellScriptBin "watch-ac-plug" ''
    dbus-monitor --system "type='signal',interface='org.freedesktop.DBus.Properties',path='/org/freedesktop/UPower'" |
    while read -r line; do
      if echo "$line" | grep -q "OnBattery"; then
        read -r _ state
        if echo "$state" | grep -q "true"; then
          ${hyprctl} eval '${border_no_loop_lua}'
          ${builtins.concatStringsSep " && " (builtins.map (cmd: "pkill -f \".*${cmd}\"") backgrounds_commands)}
        else
          ${hyprctl} eval '${border_animation_lua}'
          ${builtins.concatStringsSep "\n" (builtins.map (cmd: ''
            nohup ${uwsm} ${cmd} >/dev/null 2>&1 &
          '') backgrounds_commands)}
        fi
      fi
    done
  '';
in
{
  xdg.portal = {
    enable = true;
    config.common.default = "*";
    xdgOpenUsePortal = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
    ];
  };

  services.hyprpolkitagent.enable = true;

  wayland.windowManager.hyprland = {
    enable = true;
    systemd = {
      enable = false; # Conflicts with UWSM
    };
    plugins = with pkgs.hyprlandPlugins; [
      hypr-darkwindow
      hypr-dynamic-cursors
    ];
    settings.config.plugin = {
      darkwindow.load_shaders = "chromakey";
      dynamic_cursors = {
        enabled = true;
        mode = "stretch";
        shake.enabled = true;
      };
    };

    extraConfig = ''
      local windows_scrolled = false
    ''; # See keybinds

    settings = {
      monitor = [
        ({
          # Desktop settings
          output = "DP-3";
          mode = "3440x1440@360.00Hz";
          position = "0x0"; scale = 1; vrr = 2;
          cm = "hdredid"; bitdepth = 10;
          min_luminance = 0.0;
          sdr_min_luminance = 0.005; sdr_max_luminance = 300;

          # monitor-specific
          max_luminance = 519; max_avg_luminance = 315;
        } // lib.optionalAttrs isLaptop {
          # Laptop settings
          output = "eDP-1";
          mode = "highres";
          scale = 1.5;

          # monitor-specific
          max_luminance = 600; max_avg_luminance = 400;
          sdr_max_luminance = 350;
        })
        { output = ""; mode = "highres"; position = if isLaptop then "auto-right" else "auto-left"; scale = 1; }
      ];

      # AUTOSTART #
      on = {
        _args = [
          "hyprland.start"
          (lib.generators.mkLuaInline ''
            function()
              ${lib.optionalString isLaptop ''
                hl.exec_cmd('${battery_check} && ${hyprctl} eval ' .. [['${border_no_loop_lua}']])
              ''}
              ${builtins.concatStringsSep "\n  " (builtins.map (cmd:
                "hl.exec_cmd('${lib.optionalString isLaptop "${battery_check} || "}${uwsm} ${cmd}')") backgrounds_commands)
              }
              hl.exec_cmd("${uwsm} ${lib.getExe watch-ac-plug}")
              hl.exec_cmd("${uwsm} hyprproxlock")
              hl.exec_cmd("${uwsm} wl-paste --type text --watch cliphist store")
              hl.exec_cmd("${uwsm} wl-paste --type image --watch cliphist store")
            end
          '')
        ];
      };

      # LOOK & FEEL #
      config = {
        general = {
          gaps_in = 5;
          gaps_out = 20;
          border_size = 3;

          col.active_border = {
            colors = [
              "rgba(33ccffee)"
              mocha.peach
              "rgba(00ff99ee)"
            ];
            angle = 45;
          };
          col.inactive_border = { colors = [ "rgba(171727b0)" ]; };
          resize_on_border = false;
          allow_tearing = true;
          layout = "scrolling";
        };

        render = {
          direct_scanout = 1;
          new_render_scheduling = true;
          async_commit = true;

          use_shader_blur_blend = true;

          cm_auto_hdr = 2;
          non_shader_cm = 2;
          non_shader_cm_interop = 1;
        };

        quirks.skip_non_kms_dmabuf_formats = true; # Fixes some issues with direct_scanout

        cursor = {
          no_hardware_cursors = 2;
          no_break_fs_vrr = 2;
          min_refresh_rate = 48;
        };

        decoration = {
          rounding = 10;
          rounding_power = 2;

          active_opacity = 1.0;
          inactive_opacity = 1.0;

          shadow = {
            enabled = true;
            range = 4;
            render_power = 3;
            color = "rgba(1a1a1aee)";
          };

          blur = {
            enabled = true;
            popups = true;
            proportional = false; # TODO Change to this when fixed for firefox: config.wayland.windowManager.hyprland.settings.config.render.use_shader_blur_blend; # Needed as of writing: https://wiki.hypr.land/0.57.0/configuring/core/config-options/#:~:text=proportional
            size = 5;
            passes = 4;
            new_optimizations = true;
            vibrancy = 0.75;
            vibrancy_darkness = 1.0;
            contrast = 0.8916;
            brightness = 1.0;
          };

          motion_blur.enabled = true;
        };

        animations = {
          enabled = true;
          workspace_wraparound = true;
        };

        dwindle.preserve_split = true;
        master.new_status = "master";

        scrolling = {
          focus_fit_method = 0; # TODO Set to 2 if https://github.com/hyprwm/Hyprland/pull/13345 ever gets merged
        };
        binds.scroll_event_delay = 0;

        # INPUT #
        input = {
          kb_layout = "fr,us";
          follow_mouse = 1;
          focus_on_close = 1;
          sensitivity = 0;

          touchpad = {
            natural_scroll = false;
            disable_while_typing = false;
          };
        };

        misc = {
          middle_click_paste = false;
          force_default_wallpaper = 0;
          disable_hyprland_logo = true;
          background_color = "rgb(000000)";
          disable_splash_rendering = true;
        };

        ecosystem.no_donation_nag = true;
      };

      curve = [
        { _args = ["easeOutQuint"     { type = "bezier"; points = [ [0.23 1]    [0.32 1]  ]; } ]; }
        { _args = ["easeInOutCubic"   { type = "bezier"; points = [ [0.65 0.05] [0.36 1]  ]; } ]; }
        { _args = ["linear"           { type = "bezier"; points = [ [0 0]       [1    1]  ]; } ]; }
        { _args = ["almostLinear"     { type = "bezier"; points = [ [0.5 0.5]   [0.75 1]  ]; } ]; }
        { _args = ["quick"            { type = "bezier"; points = [ [0.15 0]    [0.1  1]  ]; } ]; }
        { _args = ["easy"             { type = "spring"; mass = 1; stiffness = 878.5; dampening = 59.29; } ]; }
      ];

      animation = [
        { leaf = "global";        enabled = true;  speed = 10;   bezier = "default";                            }
        { leaf = "border";        enabled = true;  speed = 5.39; bezier = "easeOutQuint";                       }
        { leaf = "windows";       enabled = true;  speed = 4.79; spring = "easy";                               }
        { leaf = "windowsIn";     enabled = true;  speed = 4.1;  spring = "easy";          style = "popin 87%"; }
        { leaf = "windowsOut";    enabled = true;  speed = 1.49; bezier = "linear";        style = "popin 87%"; }
        { leaf = "fadeIn";        enabled = true;  speed = 1.73; bezier = "almostLinear";                       }
        { leaf = "fadeOut";       enabled = true;  speed = 1.46; bezier = "almostLinear";                       }
        { leaf = "fade";          enabled = true;  speed = 3.03; bezier = "quick";                              }
        { leaf = "layers";        enabled = true;  speed = 3.81; bezier = "easeOutQuint";                       }
        { leaf = "layersIn";      enabled = true;  speed = 4;    bezier = "easeOutQuint";  style = "fade";      }
        { leaf = "layersOut";     enabled = true;  speed = 1.5;  bezier = "linear";        style = "fade";      }
        { leaf = "fadeLayersIn";  enabled = true;  speed = 1.79; bezier = "almostLinear";                       }
        { leaf = "fadeLayersOut"; enabled = true;  speed = 1.39; bezier = "almostLinear";                       }
        { leaf = "workspaces";    enabled = true;  speed = 1.94; bezier = "almostLinear";  style = "fade";      }
        { leaf = "workspacesIn";  enabled = true;  speed = 1.21; bezier = "almostLinear";  style = "fade";      }
        { leaf = "workspacesOut"; enabled = true;  speed = 1.94; bezier = "almostLinear";  style = "fade";      }
        # Animated border
        border_animation
      ];

      device = {
        name = "epic-mouse-v1";
        sensitivity = -0.5;
      };

      # KEYBINDINGS #
      bind = let
        mkBind = key: lua: opts:
          { _args = [ key (lib.generators.mkLuaInline lua) ] ++ lib.optional (opts != {}) opts; };
        exec = cmd: "hl.dsp.exec_cmd(\"${cmd}\")";
      in [
        (mkBind "${mainMod} + A" (exec terminal) {})
        (mkBind "${mainMod} + C" "hl.dsp.window.close()" { locked = true; })
        (mkBind "${mainMod} + E" (exec fileManager) {})
        (mkBind "${mainMod} + V" "hl.dsp.window.float({ action = \"toggle\" })" {})
        (mkBind "${mainMod} + P" "hl.dsp.window.pseudo()" {})
        (mkBind "${mainMod} + J" "hl.dsp.layout(\"togglesplit\")" {})
        (mkBind "${mainMod} + F" "hl.dsp.window.fullscreen({ mode = 0, action = \"toggle\" })" {})
        (mkBind "${mainMod} + R" "hl.dsp.window.fullscreen({ mode = 1, action = \"toggle\" })" {})

        (mkBind "${mainMod} + left"  "hl.dsp.focus({ direction = \"left\" })"  {})
        (mkBind "${mainMod} + right" "hl.dsp.focus({ direction = \"right\" })" {})
        (mkBind "${mainMod} + up"    "hl.dsp.focus({ direction = \"up\" })"    {})
        (mkBind "${mainMod} + down"  "hl.dsp.focus({ direction = \"down\" })"  {})

        (mkBind "${mainMod} + S"         "hl.dsp.workspace.toggle_special(\"magic\")" {})
        (mkBind "${mainMod} + SHIFT + S" "hl.dsp.window.move({ workspace = \"special:magic\" })" {})

        (mkBind "${mainMod} + mouse_down" ''
          function()
            windows_scrolled = true
            hl.dispatch(hl.dsp.layout("move +col"))
          end
        '' {})
        (mkBind "${mainMod} + mouse_up" ''
          function()
            windows_scrolled = true
            hl.dispatch(hl.dsp.layout("move -col"))
          end
        '' {})

        (mkBind "${mainMod}" ''
          function()
            if not windows_scrolled then
              hl.dispatch(${exec "pkill ${menu_name} || ${menu}"})
            end
            windows_scrolled = false
          end
        '' { release = true; })

        (mkBind "${mainMod} + W"       (exec "cliphist list | rofi -dmenu | cliphist decode | wl-copy") {})
        (mkBind "CTRL + ALT + A"       (exec "pkill ${menu_name} || ${uwsm} ani-cli --${menu_name}") { long_press = true; })

        (mkBind "${mainMod} + mouse:272" "hl.dsp.window.drag()"   { mouse = true; })
        (mkBind "${mainMod} + mouse:273" "hl.dsp.window.resize()" { mouse = true; })

        (mkBind "XF86AudioRaiseVolume"  (exec "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+")  { locked = true; repeating = true; })
        (mkBind "XF86AudioLowerVolume"  (exec "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-")       { locked = true; repeating = true; })
        (mkBind "XF86AudioMute"         (exec "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")      { locked = true; repeating = true; })
        (mkBind "XF86AudioMicMute"      (exec "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")    { locked = true; repeating = true; })
        (mkBind "XF86MonBrightnessUp"   (exec config.services.wayle.settings.modules.hyprsunset.scroll-up)   { locked = true; repeating = true; })
        (mkBind "XF86MonBrightnessDown" (exec config.services.wayle.settings.modules.hyprsunset.scroll-down) { locked = true; repeating = true; })

        (mkBind "XF86AudioNext"  (exec "playerctl next")       { locked = true; })
        (mkBind "XF86AudioPause" (exec "playerctl play-pause") { locked = true; })
        (mkBind "XF86AudioPlay"  (exec "playerctl play-pause") { locked = true; })
        (mkBind "XF86AudioPrev"  (exec "playerctl previous")   { locked = true; })

        (mkBind "${mainMod} + PRINT" (exec "hyprshot -m window") {})
        (mkBind "PRINT"              (exec "hyprshot -m output") { locked = true; })
        (mkBind "SHIFT + PRINT"      (exec "hyprshot -m region") {})
      ] ++ lib.concatMap (i:
        let
          ws   = toString i;
          code = toString (i + 9);
        in [
          (mkBind "${mainMod} + code:${code}"         "hl.dsp.focus({ workspace = ${ws} })"       {})
          (mkBind "${mainMod} + SHIFT + code:${code}" "hl.dsp.window.move({ workspace = ${ws} })" {})
        ]
      ) (lib.range 1 9);

      # TOUCHPAD GESTURES #
      gesture = let
        mkGesture = args: { _args = [ args ]; };
      in [
        (mkGesture { fingers = 3; direction = "horizontal"; action = "scroll_move"; })
      ];

      # WINDOW RULES #
      window_rule = let
        match_list = list: "^(${builtins.concatStringsSep "|" list})$";
      in [
        {
          name = "suppress-maximize-events";
          match.class = ".*";
          suppress_event = "maximize";
        }
        {
          name = "fix-xwayland-drags";
          match = {
            class      = "^$";
            title      = "^$";
            xwayland   = true;
            float      = true;
            fullscreen = false;
            pin        = false;
          };
        }
        {
          name = "cm_workaround";
          match.class = match_list [
            "org.vinegarhq.Sober"
          ];
          no_auto_hdr = true;
        }
        # Chromakey with Catppuccin Mocha Base (the hex values each divided by 255 -> 0.1176, 0.1176, 0.1804)
        {
          name = "transparency";
          match.class = match_list [ # To check app classes: "hyprctl clients"
            "spotify" "jetbrains-.*"
            "io.github.ilya_zlobintsev.LACT"
            "org.prismlauncher.PrismLauncher"
            "com.obsproject.Studio"
            "${builtins.baseNameOf (lib.getExe config.programs.chromium.package)}"
            "libreoffice-.*"
            "io.missioncenter.MissionCenter"
            "moe.launcher.*"
            "VirtualBox Manager"
            "org.gabmus.gfeeds"
            "app.eduroam.geteduroam"
            "io.github.thetumultuousunicornofdarkness.cpu-x"
            "ableton.*.exe"
            "org.qbittorrent.qBittorrent"
            "io.github.nokse22.asciidraw"
            "com.github.tchx84.Flatseal"
            "org.kde.*|qt.*|.*qt.*|.*Qt.*"
          ];

          match.title = "negative:" + match_list [
            "Phone-.*" # QtScrcpy phone windows
          ];

          "darkwindow:shade" = lib.generators.mkLuaInline ''
            hl.plugin.darkwindow.build_window_rule({
              shader = "chromakey",
              args = {
                bkg = { 0.1176, 0.1176, 0.1804 },
                targetOpacity = 0.78,
                similarity = 0.20,
                amount = 0.7
              }
            })
          '';
        }
        # Chromakey for Steam; https://www.color-hex.com/color-palette/1050902
        {
          name = "steam-transparency";
          match.class = "steam";
          "darkwindow:shade" = lib.generators.mkLuaInline ''
            hl.plugin.darkwindow.build_window_rule({
              shader = "chromakey",
              args = {
                bkg = { 0.1607, 0.1803, 0.2156 },
                targetOpacity = 0.78,
                similarity = 0.1185,
                amount = 0.7
              }
            })
          '';
        }
      ];

      # Layer rules
      layer_rule = [
        {
          match.namespace = "^rofi$";
          blur = true;
          ignore_alpha = 0.3;
        }
      ];
    };
  };

  services.hyprsunset = {
    enable = true;
    settings.profile = [
      { time = "06:30"; temperature = 4600; }
      { time = "07:00"; temperature = 5200; }
      { time = "07:30"; temperature = 5900; }
      { time = "08:00"; temperature = 6500; }

      { time = "17:30"; temperature = 6200; }
      { time = "18:00"; temperature = 5900; }
      { time = "18:30"; temperature = 5700; }
      { time = "19:00"; temperature = 5450; }
      { time = "19:30"; temperature = 5200; }
      { time = "20:00"; temperature = 5000; }
      { time = "20:30"; temperature = 4750; }
      { time = "21:00"; temperature = 4500; }
      { time = "21:30"; temperature = 4300; }
      { time = "22:00"; temperature = 4150; }
    ];
  };

  programs.hyprlock.enable = true;
  services.hypridle = let
    dpms_command = action: "hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
  in {
    enable = true;
    settings = {
      general = {
        after_sleep_cmd = dpms_command "on";
        ignore_dbus_inhibit = false;
        lock_cmd = "hyprlock";
      };
      listener = [
        {
          on-timeout = "hyprctl hyprsunset gamma_max 10";
          on-resume = "hyprctl hyprsunset gamma_max 100";
          timeout = 150;
        }
        {
          on-timeout = "hyprlock";
          timeout = 600;
        }
        {
          # Turns screen off/on
          on-resume = dpms_command "on";
          on-timeout = dpms_command "off";
          timeout = 660;
        }
      ] ++ lib.optional isLaptop {
        on-timeout = "suspend";
        timeout = 900;
      };
    };
  };

  # Hyprproxlock configuration
  home.packages = [ pkgs.hyprproxlock ];
  xdg.configFile."hypr/hyprproxlock.conf".text = ''
    # Earbuds
    device {
      mac_address = "B8:20:8E:F0:A6:39"
      name = "Technics EAH-AZ100"
      enabled = true
      auto_connect = true
    }

    thresholds {
      lock_threshold = -2
      unlock_threshold = -1
    }

    timings {
      lock_hold_seconds = 6
      unlock_hold_seconds = 3
      poll_interval = 1
      reconnect_interval = 20
    }

    notifications {
      enabled = false
    }
  '';
  # Puts hyprproxlock logs in /tmp
  systemd.user.tmpfiles.rules = [
    "d ${config.xdg.stateHome}/hyprproxlock - - - -"
    "d %t/hyprproxlock-logs 0700 - - - -"
    "L ${config.xdg.stateHome}/hyprproxlock/logs - - - - %t/hyprproxlock-logs"
  ];
}
