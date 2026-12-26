{
  config,
  pkgs,
  lib,
  inputs,
  userInfo,
  system,
  ...
}: let
  cfg = config.custom.user;
in {
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.catppuccin.nixosModules.catppuccin
    inputs.schizofox.nixosModules.schizofox
    ./symlinks.nix
  ];

  options.custom.user = with lib; {
    type = mkOption {
      description = "The type of user configuration.";
      type = types.enum [
        "minimal"
        "full"
      ];
      default = "minimal";
    };
    shellPromptCharacter = mkOption {
      description = "The prompt character for the shell.";
      type = types.str;
      default =
        {
          "minimal" = "μ";
          "full" = "λ";
        }
        ."${cfg.type}";
    };
    hashedPasswordFile = mkOption {
      description = "The file that contains the hash of the user's password.";
      type = types.nullOr types.str;
      default = config.age.secrets."user-password-hash".path;
    };
  };

  config = let
    homeDirectory = "/home/${userInfo.username}";
    colourSchemePalettes = import ../constants/colour-scheme-palettes.nix;
    catppuccinFlavour = "mocha";
    catppuccinAccent = "sapphire";
  in
    lib.mkMerge [
      # Minimal
      {
        users.users.${userInfo.username} = {
          isNormalUser = true;
          extraGroups = [
            "wheel" # Enable `sudo`
          ];
          autoSubUidGidRange = true; # Required for rootless containers

          # CLI packages
          packages = with pkgs; [
            inputs.self.packages.${system}.neovim
            bottom
            dust
            eza
            fastfetch
            fd
            file
            fzf
            libtree
            nix-tree
            procs
            ripgrep
            sd
          ];
          inherit (cfg) hashedPasswordFile;
          shell = pkgs.fish;

          # Set the user key as an authorised key
          openssh.authorizedKeys.keys = [
            inputs.private.unencryptedValues.users.${userInfo.username}.publicKey
          ];
        };

        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
          users.${userInfo.username} = {
            home = {
              inherit (userInfo) username;
              inherit homeDirectory;
              stateVersion = "22.11"; # Don't touch this, ever
              language.base = config.i18n.defaultLocale;
            };

            programs = {
              home-manager.enable = true;

              fish = {
                enable = true;
                shellAbbrs = {
                  bottom = "btm --regex --free_arc";
                  btm = "btm --regex --free_arc";
                  cp = "cp --interactive";
                  du = "dust";
                  e = "exit";
                  hibernate = "systemctl hibernate";
                  ifconfig = "ip addr";
                  ipconfig = "ip addr";
                  kill = "kill -9";
                  killall = "killall -9";
                  ldd = "libtree -v --path";
                  less = "less --raw-control-chars";
                  libtree = "libtree -v --path";
                  ll = "eza -lag --group-directories-first --mounts --git";
                  llt = "eza -lag --group-directories-first --mounts --git --tree";
                  ls = "eza --group-directories-first --mounts --git";
                  lt = "eza -lg --group-directories-first --mounts --git --tree";
                  mv = "mv --interactive";
                  n = {
                    expansion = "nix run nixpkgs#%";
                    setCursor = true;
                  };
                  nflu = "nix flake update";
                  nfluo = "nix flake update --offline";
                  nfu = "nix flake update";
                  nfuo = "nix flake update --offline";
                  npf = {
                    expansion = "nix hash convert --hash-algo sha256 --to sri (nix-prefetch-url --type sha256 %)";
                    setCursor = true;
                  };
                  npl = "nh os repl";
                  nrb = "git diff --quiet && nh os boot --ask -- --keep-going"; # `git diff --quiet` is to prevent switching to a dirty configuration
                  nrs = "git diff --quiet && nh os switch --ask -- --keep-going";
                  nrt = "nh os test --verbose -- --keep-going --show-trace";
                  nrta = "nh os test --verbose --ask -- --keep-going --show-trace";
                  nrtd = "nh os test --verbose --dry -- --keep-going --show-trace";
                  ns = {
                    expansion = "nix shell nixpkgs#%";
                    setCursor = true;
                  };
                  poweroff = "systemctl poweroff";
                  procs = "procs --tree";
                  ps = "procs --tree";
                  reboot = "systemctl reboot";
                  rg = "rg --pretty --smart-case --stats";
                  s = "sudo";
                  shutdown = "shutdown -h now";
                  top = "btm --regex --free_arc";
                  v = "nvim";
                  "v." = "nvim .";
                  vi = "nvim";
                  vim = "nvim";
                  w = "clear";
                };
                interactiveShellInit = ''
                  set fish_greeting
                '';
              };

              starship = {
                enable = true;
                settings = {
                  format = lib.concatStrings [
                    "$username"
                    "$hostname"
                    "$directory"
                    "$git_branch"
                    "$time"
                    "$rust"
                    "$nodejs"
                    "$dotnet"
                    "$nix_shell"
                    "$sudo"
                    "$fill"
                    "$cmd_duration"
                    "$os"
                    "$line_break"
                    "$character"
                  ];
                  character = {
                    success_symbol = "[${cfg.shellPromptCharacter}](bold green)";
                    error_symbol = "[${cfg.shellPromptCharacter}](bold red)";
                    vimcmd_symbol = "[ν](bold green)";
                    vimcmd_replace_one_symbol = "[ν](bold purple)";
                    vimcmd_replace_symbol = "[ν](bold purple)";
                    vimcmd_visual_symbol = "[ν](bold yellow)";
                  };
                  directory = {
                    fish_style_pwd_dir_length = 1;
                  };
                  time = {
                    disabled = false;
                  };
                  sudo = {
                    disabled = false;
                    symbol = "🥄";
                  };
                  fill = {
                    symbol = " ";
                  };
                  os = {
                    disabled = false;
                    style = "bold blue";
                    symbols = {
                      "NixOS" = "  "; # Use the Unicode Private Use character of the NixOS logo - PragmataPro supports this
                    };
                  };
                };
              };

              zoxide.enable = true;
            };
          };
        };
      }

      # Full
      (lib.mkIf (cfg.type == "full") {
        users.users.${userInfo.username} = {
          # CLI packages
          packages = with pkgs; [
            inputs.deploy-rs.packages.${system}.default
            inputs.self.packages.${system}.purefmt
            inputs.self.packages.${system}.wireguard-vanity-address
            deadnix
            dnsutils
            endlines
            gcc
            gnumake
            libfaketime
            nixpkgs-fmt
            nmap
            openssh
            p7zip
            plantuml
            rclone
            restic
            statix
            tealdeer
            traceroute
            viu
            yt-dlp
          ];
        };

        catppuccin = {
          autoEnable = true;
          enable = true;
          flavor = catppuccinFlavour;
          accent = catppuccinAccent;
        };

        programs.schizofox = {
          settings = {
            "browser.aboutConfig.showWarning" = false;
            "browser.firefox-view.feature-tour" = {
              "screen" = "";
              "complete" = true;
            };
            "browser.tabs.tabMinWidth" = 0;
            "browser.urlbar.update2.engineAliasRefresh" = true;
            "devtools.chrome.enabled" = true;
            "devtools.debugger.remote-enabled" = true;
            "devtools.theme" = "dark";
            "extensions.activeThemeID" = "firefox-compact-dark@mozilla.org";
            "extensions.pocket.enabled" = false;
            "font.name.monospace.x-western" = "Intel One Mono"; # `intel-one-mono`
            "general.autoScroll" = true;
            "general.smoothScroll" = true;
            "reader.color_scheme" = "dark";
            "ui.systemUsesDarkTheme" = true;
          };

          security = {
            sandbox = {
              enable = true;
              allowFontPaths = true;
            };
            sanitizeOnShutdown.enable = false;
            userAgent = "Mozilla/5.0 (X11; Fedora; Linux x86_64; rv:110.0) Gecko/20100101 Firefox/110.0";
            webRTC.disable = true;
          };

          misc = {
            contextMenu.enable = true;
            disableWebgl = false;
            drm.enable = true;
            firefoxSync = true;
          };

          extensions = {
            enableDefaultExtensions = false;
            enableExtraExtensions = true;
            darkreader.enable = true;
            simplefox = {
              enable = true;
              showUrlBar = true;
            };
            # Get the IDs from `extensions.webextensions.uuids` in `about:config`
            extraExtensions = {
              "uBlock0@raymondhill.net".install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi"; # uBlock Origin
              "jid1-MnnxcxisBPnSXQ@jetpack".install_url = "https://addons.mozilla.org/firefox/downloads/latest/privacy-badger17/latest.xpi"; # Privacy Badger
              "{74145f27-f039-47ce-a470-a662b129930a}".install_url = "https://addons.mozilla.org/firefox/downloads/latest/clearurls/latest.xpi"; # Clear URLs
              "sponsorBlockerBETA@ajay.app".install_url = "https://github.com/ajayyy/SponsorBlock/releases/latest/download/FirefoxSignedInstaller.xpi"; # SponsorBlock Beta
              "keefox@chris.tomlinson".install_url = "https://addons.mozilla.org/firefox/downloads/latest/keefox/latest.xpi"; # Kee
              "{aecec67f-0d10-4fa7-b7c7-609a2db280cf}".install_url = "https://addons.mozilla.org/firefox/downloads/latest/violentmonkey/latest.xpi"; # ViolentMonkey
              "{58204f8b-01c2-4bbc-98f8-9a90458fd9ef}".install_url = "https://addons.mozilla.org/firefox/downloads/latest/blocktube/latest.xpi"; # BlockTube
            };
          };

          # Restore a few things that simplefox removes, and customise the look a bit
          theme = let
            withoutHexTag = colourHex: lib.removePrefix "#" colourHex;
            fromCatppuccinPalette = colourName: withoutHexTag colourSchemePalettes.catppuccin.${catppuccinFlavour}.${colourName};
            dimColour = colourHex: dimPercentage: let
              readColourChannel = channelIndex:
                lib.trivial.fromHexString (builtins.substring (channelIndex * 2) 2 (withoutHexTag colourHex));
              scaleChannel = channelValue: (channelValue * (100 - dimPercentage)) / 100;
              toHexByte = value: lib.strings.fixedWidthString 2 "0" (lib.trivial.toHexString value);
            in
              "#"
              + toHexByte (scaleChannel (readColourChannel 0))
              + toHexByte (scaleChannel (readColourChannel 1))
              + toHexByte (scaleChannel (readColourChannel 2));
          in {
            colors = {
              primary = fromCatppuccinPalette config.catppuccin.accent;
              foreground = fromCatppuccinPalette "text";
              background = fromCatppuccinPalette "base";
              background-darker = fromCatppuccinPalette "mantle";
            };

            extraUserChrome = ''
              /* Restore the New Tab button */
              #tabs-newtab-button {
                display: flex !important;
              }

              /* Show the Close Tab button only on hover */
              .tabbrowser-tab:not([pinned]):hover .tab-close-button {
                display: flex !important;
              }

              /* Restore the URL bar search/history dropdown */
              #urlbar[open] > .urlbarView {
                display: block !important;
              }

              /* Restore the Back and Forward buttons */
              #back-button, #forward-button {
                display: flex !important;
              }

              /* Restore the hamburger menu button */
              #PanelUI-button {
                display: flex !important;
              }

              /* Restore tab favicons */
              .tabbrowser-tab:not([pinned]) .tab-icon-image {
                display: flex !important;
                width: 13.6px !important; /* 85% of the default, 16px */
                height: 13.6px !important;
              }

              /* Reduce horizontal padding inside tabs to show more title text */
              .tabbrowser-tab:not([pinned]) .tab-content {
                padding-left: 4px !important; /* the default is 8px */
                padding-right: 6px !important;
              }

              /* Restore the "Close Multiple Tabs" context menu options */
              #context_closeTabOptions {
                display: flex !important;
              }

              /* Dim the URL bar popup colour */
              .urlbarView-row[selected] {
                background-color: ${(dimColour (fromCatppuccinPalette config.catppuccin.accent) 60)} !important;
              }
            '';
          };

          search = {
            defaultSearchEngine = "DuckDuckGo";
            addEngines = [
              {
                Name = "NixOS Packages";
                Description = "";
                Alias = "np";
                Method = "GET";
                URLTemplate = "https://search.nixos.org/packages?query={searchTerms}";
              }
              {
                Name = "NixOS Options";
                Description = "";
                Alias = "no";
                Method = "GET";
                URLTemplate = "https://search.nixos.org/options?query={searchTerms}";
              }
              {
                Name = "Noogle";
                Description = "";
                Alias = "nf";
                Method = "GET";
                URLTemplate = "https://noogle.dev/q?term={searchTerms}";
              }
            ];
          };
        };

        home-manager.users.${userInfo.username} = {
          imports = [inputs.catppuccin.homeModules.catppuccin];

          catppuccin = {
            autoEnable = true;
            enable = true;
            flavor = catppuccinFlavour;
            accent = catppuccinAccent;
          };

          programs = {
            fish.shellAbbrs = {
              alejandra = "purefmt";
              b = "bat --plain";
              batw = {
                expansion = "bat --plain (which %)";
                setCursor = true;
              };
              bm = "batman";
              c = "cargo";
              cat = "bat --plain";
              catw = {
                expansion = "bat --plain (which %)";
                setCursor = true;
              };
              cb = "cargo build";
              cbr = "cargo build --release";
              cc = "cargo clippy";
              cd = "z";
              cdd = "cargo doc";
              cdda = "cargo doc --all-features";
              cddar = "cargo doc --all-features --release";
              cddars = "cargo doc --all-features --release --open";
              cddas = "cargo doc --all-features --open";
              cddr = "cargo doc --release";
              cddrs = "cargo doc --release --open";
              cdds = "cargo doc --open";
              ce = "cargo expand --color=always --theme=OneHalfDark";
              cf = "cargo fmt --all";
              cfc = "cargo fmt --all --check";
              cl = "cargo clean";
              cm = "cargo miri";
              cmr = "cargo miri run";
              cmrr = "cargo miri ruh --release";
              cmt = "cargo miri test";
              cmtr = "cargo miri test --release";
              cn = "cargo generate";
              cng = "cargo generate general --define username=zedseven --name";
              cql = "cargo license --color=always";
              cqla = "cargo license --color=always --authors";
              cqo = "cargo outdated --color=always --root-deps-only";
              cqof = "cargo outdated --color=always";
              cqu = "cargo update --color=always";
              cr = "cargo run";
              crr = "cargo run --release";
              ct = "cargo test";
              ctd = "cargo test --doc";
              ctns = "cargo nono check && cargo build --target wasm32-unknown-unknown";
              ctr = "cargo test --release";
              ctt = "cargo tree";
              cttd = "cargo tree --duplicates";
              deadnix = "deadnix --hidden --fail";
              fmt = "purefmt";
              g = "git";
              ga = "git add";
              gap = "git add --patch";
              gb = "git branch";
              gc = "git commit --gpg-sign --message";
              gd = "git diff";
              gds = "git diff --staged";
              ge = "git checkout";
              geb = "git checkout -b";
              gf = "git fetch --all";
              gg = "git merge --no-ff";
              gh = "git cherry-pick -x --edit";
              git-chmod = "git update-index --chmod=+x";
              gl = "git log --show-signature --graph";
              gm = "git remote";
              go = "git clone";
              gp = "git push";
              gpu = "git push --set-upstream";
              gr = "git reset";
              grao = "git remote add origin";
              gs = "git status";
              gsd = "git diff && git status";
              gu = "git pull";
              gx = "git update-index --chmod=+x";
              gy = "git apply";
              m = "miniserve --verbose";
              "m." = "miniserve --verbose .";
              mu = "miniserve --verbose --upload-files .";
              "mu." = "miniserve --verbose --upload-files . .";
              man = "batman";
              rg-non-ascii = "rg --pretty --stats '[^\\x00-\\x7f]+'";
              sc = "maim";
              scs = "maim --select";
              t = "tldr";
              tealdeer = "tldr";
              tracert = "traceroute";
              whichr = {
                expansion = "realpath (which %)";
                setCursor = true;
              };
              youtube-dl = "yt-dlp --format bestvideo+bestaudio/best --live-from-start --embed-metadata --embed-chapters --embed-subs --sub-langs all --embed-thumbnail --no-embed-info-json";
              yt-dlp = "yt-dlp --format bestvideo+bestaudio/best --live-from-start --embed-metadata --embed-chapters --embed-subs --sub-langs all --embed-thumbnail --no-embed-info-json";
              ytd = "yt-dlp --format bestvideo+bestaudio/best --live-from-start --embed-metadata --embed-chapters --embed-subs --sub-langs all --embed-thumbnail --no-embed-info-json";
            };

            bat = {
              enable = true;
              extraPackages = with pkgs.bat-extras; [batman];
            };

            direnv = {
              enable = true;
              nix-direnv.enable = true;
            };

            yazi = {
              enable = true;
              enableFishIntegration = true;
              settings = {
                manager = {
                  show_hidden = true;
                  sort_dir_first = true;
                };
              };
              shellWrapperName = "y";
            };

            gpg.enable = true;

            git = let
              exitWithConflicts = pkgs.writeShellScriptBin "git-merge-exit-with-conflicts" ''
                # https://stackoverflow.com/questions/5074452/git-how-to-force-merge-conflict-and-manual-merge-on-selected-file
                # https://git-scm.com/docs/gitattributes#_defining_a_custom_merge_driver
                ANCESTOR="$1"
                CURRENT="$2"
                OTHER="$3"
                CONFLICT_MARKER_SIZE="$4"
                RESULT_PATH="$5"
                ${pkgs.git}/bin/git merge-file "$CURRENT" "$ANCESTOR" "$OTHER"
                exit 1 # Always exit indicating a conflict
              '';
            in {
              enable = true;
              settings = {
                # https://git-scm.com/docs/git-config
                advice.detachedHead = false;
                checkout.defaultRemote = "origin";
                commit.gpgSign = true;
                core = {
                  abbrev = 8;
                  autocrlf = "input";
                  fileMode = false;
                  editor = "nvim";
                };
                credential.helper = "store";
                init.defaultBranch = "main";
                merge = {
                  conflictStyle = "diff3";
                  "exit-with-conflicts" = {
                    name = "Exit With Conflicts";
                    driver = "${exitWithConflicts}/bin/git-merge-exit-with-conflicts %O %A %B %L %P";
                  };
                };
                push.gpgSign = "if-asked";
                tag.gpgSign = true;
                user = {
                  inherit (userInfo) name email;
                };
              };
              signing = {
                format = "openpgp";
                key = userInfo.gpgKeyId;
                signByDefault = true;
              };
            };

            delta = {
              enable = true;
              enableGitIntegration = true;
            };

            git-cliff.enable = true;

            tealdeer = {
              enable = true;
              settings = {
                display = {
                  compact = true;
                  use_pager = false;
                };
                updates = {
                  auto_update = true;
                  auto_update_interval_hours = 720;
                };
                directories = {
                  custom_pages_dir = "${homeDirectory}/tealdeer";
                };
              };
            };
          };
        };

        custom = {
          desktop.suckless = let
            fontFamily = "PragmataPro Mono Liga";
            colourSchemes = (import ./desktop/suckless/colour-schemes.nix) pkgs.fetchFromGitHub;
          in
            lib.mkDefault {
              dwm = {
                rules = [
                  {
                    class = "steam";
                    instance = "steamwebhelper";
                    tagIndices = [0];
                    monitorIndex = 0;
                  }
                  {
                    class = "steam_app_";
                    instance = "steam_app_";
                    tagIndices = [1];
                    monitorIndex = 0;
                  }
                  {
                    class = "Mullvad VPN";
                    tagIndices = [2];
                    monitorIndex = 1;
                  }
                  {
                    class = "obsidian";
                    tagIndices = [5];
                    monitorIndex = 1;
                  }
                  {
                    class = "KeePass";
                    tagIndices = [6];
                    monitorIndex = 1;
                  }
                  {
                    class = "firefox";
                    tagIndices = [7];
                    monitorIndex = 1;
                  }
                  {
                    class = "discord";
                    tagIndices = [8];
                    monitorIndex = 1;
                  }
                ];
                masterAreaSizePercentage = 0.5;
                respectResizeHints = true;
                # Maximum display rate in use
                refreshRate = lib.foldl' lib.max 0 (
                  map (display: display.rate) (builtins.attrValues config.custom.desktop.displays.config)
                );
                font = {
                  family = fontFamily;
                  pixelSize = 14;
                };
                colours = colourSchemes.dwm.catppuccin.${catppuccinFlavour} config.catppuccin.accent;
              };
              dmenu = {
                prompt = "launch ";
                font = {
                  family = fontFamily;
                  pixelSize = 14;
                };
                colours = colourSchemes.dmenu.catppuccin.${catppuccinFlavour} config.catppuccin.accent;
              };
              slock = {
                failOnClear = true;
                controlKeyClear = true;
                quickCancelEnabledByDefault = false;
                commands = {
                  "shutdown" = "${pkgs.systemd}/bin/systemctl poweroff -i";
                  "reboot" = "${pkgs.systemd}/bin/systemctl reboot -i";
                  "hibernate" = "${pkgs.systemd}/bin/systemctl hibernate -i";
                  "autorandr" = "autorandr-change";
                };
                colours = colourSchemes.slock.catppuccin.${catppuccinFlavour};
              };
              slstatus = {
                unknownValueString = "∅";
                argumentSeparator = "  ";
              };
              st = {
                selectionWordDelimiters = " /\\#.";
                font = {
                  family = fontFamily;
                  pixelSize = 28;
                  characterTweaks = {
                    heightScale = 14.0 / 15.0;
                    yOffset = -1;
                  };
                };
                colourSchemeText = colourSchemes.st.catppuccin.${catppuccinFlavour};
              };
            };

          symlinks."${homeDirectory}/.sqliterc".source = pkgs.writeTextFile {
            name = ".sqliterc";
            text = ''
              .headers on
              .mode columns
            '';
          };
        };
      })
    ];
}
