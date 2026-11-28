{
  config,
  pkgs,
  lib,
  inputs,
  userInfo,
  system,
  ...
}: let
  cfg = config.custom.desktop;
in {
  imports = [
    inputs.schizofox.nixosModules.schizofox
    ./display-drivers
    ./suckless
    ./4k.nix
    ./audio.nix
    ./bluetooth.nix
    ./ddcci.nix
    ./printing.nix
    ./discord
    ./games
    ./android.nix
    ./blender.nix
    ./calibre.nix
    ./stenography.nix
  ];

  options.custom.desktop = with lib; {
    enable = mkEnableOption "customisations for desktop devices";
    plymouth = {
      enable = mkEnableOption "the Plymouth custom boot screen";
    };
    displays = {
      fingerprints = mkOption {
        description = ''
          Output name to EDID mapping.
          The easiest way to obtain the fingerprints is to run `autorandr --fingerprint`.
        '';
        type = types.attrsOf types.str;
      };

      config = let
        # Mostly ripped from https://github.com/nix-community/home-manager/blob/b3d5ea65d88d67d4ec578ed11d4d2d51e3de525e/modules/programs/autorandr.nix#L50
        configModule = types.submodule {
          options = {
            enable = mkOption {
              type = types.bool;
              description = "Whether to enable the output.";
              default = true;
            };

            crtc = mkOption {
              type = types.nullOr types.ints.unsigned;
              description = "Output video display controller.";
              default = null;
              example = 0;
            };

            primary = mkOption {
              type = types.bool;
              description = "Whether output should be marked as primary.";
              default = false;
            };

            positionX = mkOption {
              type = types.int;
              description = "Output position on the X-axis.";
              example = "5760";
            };

            positionY = mkOption {
              type = types.int;
              description = "Output position on the Y-axis.";
              example = "0";
            };

            resolutionX = mkOption {
              type = types.ints.unsigned;
              description = "Output resolution on the X-axis.";
              example = "3840";
            };

            resolutionY = mkOption {
              type = types.ints.unsigned;
              description = "Output resolution on the Y-axis.";
              example = "2160";
            };

            rate = mkOption {
              type = types.ints.unsigned;
              description = "Output framerate.";
              example = "60";
            };

            gamma = mkOption {
              type = types.str;
              description = "Output gamma configuration.";
              default = "";
              example = "1.0:0.909:0.833";
            };

            rotate = mkOption {
              type = types.nullOr (
                types.enum [
                  "normal"
                  "left"
                  "right"
                  "inverted"
                ]
              );
              description = "Output rotate configuration.";
              default = null;
              example = "left";
            };

            dpi = mkOption {
              type = types.nullOr types.ints.positive;
              description = "Output DPI configuration.";
              default = null;
              example = 96;
            };

            scale = mkOption {
              type = types.nullOr (
                types.submodule {
                  options = {
                    method = mkOption {
                      type = types.enum [
                        "factor"
                        "pixel"
                      ];
                      description = "Output scaling method.";
                      default = "factor";
                      example = "pixel";
                    };

                    x = mkOption {
                      type = types.either types.float types.ints.positive;
                      description = "Horizontal scaling factor/pixels.";
                    };

                    y = mkOption {
                      type = types.either types.float types.ints.positive;
                      description = "Vertical scaling factor/pixels.";
                    };
                  };
                }
              );
              description = ''
                Output scale configuration.

                Either configure by pixels or a scaling factor. When using pixel method the
                {manpage}`xrandr(1)`
                option
                `--scale-from`
                will be used; when using factor method the option
                `--scale`
                will be used.

                This option is a shortcut version of the transform option and they are mutually
                exclusive.
              '';
              default = null;
              example = literalExpression ''
                {
                  x = 1.25;
                  y = 1.25;
                }
              '';
            };

            adaptiveSync = mkOption {
              type = types.bool;
              description = "Whether Adaptive Sync (G-Sync or FreeSync) should be enabled for the display.";
              default = false;
            };
          };
        };
      in
        mkOption {
          description = "Per-output profile configuration.";
          type = types.attrsOf configModule;
        };
    };
  };

  config = let
    autorandrProfileName = "home";

    unftpControlPort = 2121;
    unftpDataPort = 2122;

    forAllDisplays = command: ''
      for SOCK in /tmp/.X11-unix/X*; do
        [[ -S "$SOCK" ]] || continue
        export DISPLAY=":''${SOCK##*X}"

        ${command}
      done
    '';

    autorandrChange = pkgs.writeShellScriptBin "autorandr-change" (
      forAllDisplays "${pkgs.autorandr}/bin/autorandr --default \"${autorandrProfileName}\" --change --force"
    );
    brightnessctlMultiBacklightIncrement = pkgs.writeShellScriptBin "brightnessctl-multi-backlight-increment" ''
      # Exit early if there are any errors
      set -o errexit
      set -o pipefail

      # Input arguments
      BRIGHTNESS_STEP="$1"

      # Input validation
      if [[ -z "$BRIGHTNESS_STEP" ]]; then
        echo "USAGE: ''${BASH_SOURCE[0]} <BRIGHTNESS_STEP>"
        >&2 echo "ERROR: Please provide the brightness step percentage as an integer, which may be negative."
        exit 1
      fi
      if [[ ! "$BRIGHTNESS_STEP" =~ ^-?[0-9]+$ ]]; then
        >&2 echo "ERROR: The brightness step must be an integer, which may be negative."
        exit 1
      fi

      # Get the current brightness of one of the displays (it doesn't matter which one)
      FIRST_DISPLAY_BRIGHTNESS_PERCENT=$(${
        inputs.self.packages.${system}.brightnessctl
      }/bin/brightnessctl --class backlight get --percentage | ${pkgs.gnused}/bin/sed -n '1p' | ${pkgs.coreutils}/bin/tr -dc '0-9')

      # Increment the brightness value manually
      NEW_BRIGHTNESS_PERCENT=$(( FIRST_DISPLAY_BRIGHTNESS_PERCENT + BRIGHTNESS_STEP ))
      (( NEW_BRIGHTNESS_PERCENT < 0 )) && NEW_BRIGHTNESS_PERCENT=0
      (( NEW_BRIGHTNESS_PERCENT > 100 )) && NEW_BRIGHTNESS_PERCENT=100

      # Set the brightness on all displays directly so that they can't desynchronise
      ${
        inputs.self.packages.${system}.brightnessctl
      }/bin/brightnessctl --class backlight set "''${NEW_BRIGHTNESS_PERCENT}%"
    '';
    serveCameraExportsDir = pkgs.writeShellScriptBin "serve-camera-exports-dir" ''
      ${pkgs.unftp}/bin/unftp -v --auth-type anonymous --bind-address 0.0.0.0:${(builtins.toString unftpControlPort)} --passive-ports ${(builtins.toString unftpDataPort)}-${(builtins.toString unftpDataPort)} --root-dir /home/${userInfo.username}/pictures/camera/exports
    '';
    serveKeePassDir = pkgs.writeShellScriptBin "serve-keepass-dir" ''
      ${pkgs.miniserve}/bin/miniserve --verbose /home/${userInfo.username}/important/imp
    '';
    shutdownNow = pkgs.writeShellScriptBin "shutdown-now" ''
      ${pkgs.systemd}/bin/shutdown -h now
    '';
    sshot = pkgs.writeShellScriptBin "sshot" ''
      ${pkgs.flameshot}/bin/flameshot gui --path /home/${userInfo.username}/pictures/screenshots
    '';
    wakeXDisplays = pkgs.writeShellScriptBin "wake-x-displays" (
      forAllDisplays "${pkgs.xset}/bin/xset -display \"$DISPLAY\" dpms force on"
    );
  in
    lib.mkIf cfg.enable {
      boot = {
        initrd.systemd.enable = true;
        kernelParams = [
          "boot.shell_on_fail"
          "quiet"
          "splash"
        ];
        loader = {
          grub = let
            grubResolution = "1920x1080"; # Maximum mode supported, and at least it's 16:9
          in {
            gfxmodeBios = "${grubResolution}";
            gfxmodeEfi = "${grubResolution}";
            gfxpayloadBios = "keep";
          };
        };
        plymouth = let
          # https://github.com/adi1090x/plymouth-themes/blob/master/README.md
          # Themes I like:
          # - Angular Alt: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/5.gif
          # - Colourful Sliced: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/15.gif
          # - Cuts: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/19.gif
          # - Lone: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/53.gif
          # - Pixels: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/59.gif
          # - Rings 2: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/63.gif
          # - Sphere: https://raw.githubusercontent.com/adi1090x/files/master/plymouth-themes/previews/70.gif
          theme = "lone";
        in {
          inherit (cfg.plymouth) enable;

          theme = lib.mkForce theme;
          themePackages = [
            (pkgs.adi1090x-plymouth-themes.override {
              selected_themes = [theme];
            })
          ];
        };
      };

      security = {
        protectKernelImage = false; # To allow for hibernation
        rtkit.enable = true; # Used by PipeWire to acquire realtime priority
      };

      services = {
        xserver = {
          enable = true;
          windowManager.dwm.enable = true;
          desktopManager.wallpaper.mode = "fill";
          dpi = lib.mkDefault 96;
          extraConfig = ''
            # Security settings for `slock`
            # https://man.archlinux.org/man/slock.1.en#SECURITY_CONSIDERATIONS
            Section "ServerFlags"
            	#Option "DontVTSwitch" "True"
            	Option "DontZap"      "True"
            EndSection
          '';
        };

        libinput.enable = true;

        pipewire = {
          enable = true;
          alsa = {
            enable = true;
            support32Bit = true;
          };
          pulse.enable = true;
          jack.enable = true;
        };

        displayManager = {
          defaultSession = "none+dwm";
          autoLogin = {
            enable = true;
            user = userInfo.username;
          };
        };

        autorandr = {
          enable = true;
          matchEdid = true;
          profiles.${autorandrProfileName} = {
            fingerprint = cfg.displays.fingerprints;

            config =
              builtins.mapAttrs (_: config: {
                inherit
                  (config)
                  enable
                  crtc
                  primary
                  gamma
                  rotate
                  dpi
                  scale
                  ;

                position = "${(builtins.toString config.positionX)}x${(builtins.toString config.positionY)}";
                mode = "${(builtins.toString config.resolutionX)}x${(builtins.toString config.resolutionY)}";
                rate = "${(builtins.toString config.rate)}.00";
              })
              cfg.displays.config;
          };
        };

        pcscd.enable = true;
        logind = {
          settings.Login = {
            HandleLidSwitch = "hybrid-sleep";
            HandlePowerKey = "hybrid-sleep";
            IdleAction = "hybrid-sleep";
            IdleActionSec = "1m";
          };
        };

        gnome.gnome-keyring.enable = true;

        openssh.settings.X11Forwarding = true;

        udev.packages = let
          wakeXDisplaysUdevRule = pkgs.writeTextFile {
            name = "99-display-hotplug.rules";
            destination = "/etc/udev/rules.d/99-display-hotplug.rules";
            text = ''
              ACTION=="change", SUBSYSTEM=="drm", RUN+="${pkgs.systemd}/bin/systemctl --no-block start wake-x-displays-hotplug.service"
            '';
          };
        in [wakeXDisplaysUdevRule];
      };

      hardware.graphics = {
        enable = true;
        enable32Bit = true;
      };

      programs = {
        gnupg.agent = {
          enable = true;
          enableSSHSupport = true;
        };
        dconf.enable = lib.mkDefault config.home-manager.users.${userInfo.username}.gtk.enable; # https://github.com/nix-community/home-manager/issues/3113
        slock.enable = true;
        xss-lock = {
          enable = true;
          lockerCommand = "${config.security.wrapperDir}/slock -c";
        };
      };

      systemd = let
        wakeXDisplaysService = pkgs.writeShellScript "wake-x-displays-service" ''
          ${wakeXDisplays}/bin/wake-x-displays
          ${pkgs.coreutils}/bin/sleep 0.5
          ${autorandrChange}/bin/autorandr-change
        '';
      in {
        sleep.settings.Sleep = {
          AllowHibernation = "yes";
          HibernateMode = "platform shutdown";
          HibernateState = "disk";
          HybridSleepMode = "suspend platform shutdown";
          HybridSleepState = "disk";
        };

        services = {
          wake-x-displays-hotplug = {
            description = "Turn on X displays when something is hotplugged";
            environment = {
              XAUTHORITY = "/home/${userInfo.username}/.Xauthority";
            };
            serviceConfig = {
              Type = "oneshot";
              User = userInfo.username;
              ExecStartPre = "${pkgs.coreutils}/bin/sleep 2";
              ExecStart = "${wakeXDisplaysService}";
            };
          };

          wake-x-displays-resume = let
            targets = [
              "suspend.target"
              "hibernate.target"
              "hybrid-sleep.target"
              "suspend-then-hibernate.target"
            ];
          in {
            description = "Turn on X displays after resume";
            wantedBy = targets;
            before = targets;
            environment = {
              XAUTHORITY = "/home/${userInfo.username}/.Xauthority";
            };
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              User = userInfo.username;
              ExecStart = "${pkgs.coreutils}/bin/true";
              ExecStop = "${wakeXDisplaysService}";
            };
          };
        };

        user.services.wake-x-displays-startup = let
          targets = ["graphical-session.target"];
        in {
          description = "Turn on X displays at session startup";
          wantedBy = targets;
          after = targets;
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${wakeXDisplaysService}";
          };
        };
      };

      # To allow file sharing over HTTP via `miniserve`, and development testing
      networking.firewall.allowedTCPPorts = [
        8000
        8080
        unftpControlPort
        unftpDataPort
      ];

      fonts.packages = with pkgs;
        [intel-one-mono]
        ++ (builtins.attrValues {inherit (inputs.self.packages.${system}) dank-mono pragmatapro;});

      # Add the UI programs enabled through this module as high-priority programs
      custom.desktop.suckless.dwm.highPriorityPrograms = [
        "autorandr-change"
        "firefox"
        "keepass"
        "mullvad-vpn"
        "obsidian"
        "reboot"
        "shutdown-now"
        "slock"
        "sshot"
        "wake-x-displays"
      ];

      programs.schizofox.enable = true; # The rest is configured with the user settings

      users.users.${userInfo.username} = {
        extraGroups = [
          "audio"
          "video"
        ];
        packages = with pkgs;
          [
            inputs.self.packages.${system}.breeze
            inputs.self.packages.${system}.brightnessctl
            brightnessctlMultiBacklightIncrement
            dmenu
            flameshot # For taking screenshots
            (keepass.override {
              plugins =
                [
                  keepass-keepassrpc
                  keepass-keetraytotp
                ]
                ++ (builtins.attrValues {
                  inherit
                    (inputs.self.legacyPackages.${system}.keepassPlugins)
                    hibp-offline-check
                    keetheme
                    patternpass
                    yet-another-favicon-downloader
                    ;
                });
            })
            miniserve # For sharing files on the network easily
            mpv # Media player
            obsidian # Notetaking app
            pulseaudio # To get `pactl` despite using PipeWire
            seahorse # For GPG keystore management
            serveCameraExportsDir
            serveKeePassDir
            slstatus
            st
            unftp # For receiving exports from my digital camera
          ]
          ++ [
            autorandrChange
            shutdownNow
            sshot
            wakeXDisplays
          ];
      };

      home-manager.users.${userInfo.username} = {
        xsession = {
          enable = true;
          # These use the entries from `pkgs` despite existing as custom packages because
          # the ones in `pkgs` are overridden with the configuration for the system
          profileExtra =
            ''
              ${pkgs.slstatus}/bin/slstatus &
            ''
            # If there's no full-disk encryption, launch `slock` on startup
            + (lib.optionalString (builtins.length (builtins.attrNames config.boot.initrd.luks.devices) == 0) ''
              ${config.security.wrapperDir}/slock &
            '');
        };

        # Required so that cursor settings are applied for GTK applications
        gtk.enable = true;

        home.pointerCursor = {
          name = "phinger-cursors-light";
          package = pkgs.phinger-cursors;
          size = lib.mkDefault 32;
          x11.enable = true;
          gtk.enable = true;
        };

        xresources.properties = lib.mkDefault {"Xft.dpi" = 96;};

        services.sxhkd = {
          enable = true;
          keybindings = {
            "XF86AudioRaiseVolume" = "${pkgs.pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ +2%";
            "XF86AudioLowerVolume" = "${pkgs.pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ -2%";
            "XF86AudioMute" = "${pkgs.pulseaudio}/bin/pactl set-sink-mute @DEFAULT_SINK@ toggle";
            "XF86MonBrightnessUp" = "${brightnessctlMultiBacklightIncrement}/bin/brightnessctl-multi-backlight-increment 5";
            "XF86MonBrightnessDown" = "${brightnessctlMultiBacklightIncrement}/bin/brightnessctl-multi-backlight-increment -5";
          };
        };
      };
    };
}
