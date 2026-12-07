{
  config,
  pkgs,
  lib,
  inputs,
  userInfo,
  ...
}: let
  cfg = config.custom.desktop.discord;
in {
  imports = [inputs.home-manager.nixosModules.home-manager];

  options.custom.desktop.discord = {
    enable = lib.mkEnableOption "Discord";
    wrapDiscord = lib.mkEnableOption "a wrapped version of Discord with several customisations";
  };

  config = lib.mkIf cfg.enable (
    let
      # The bin name must be something other than `discord` because `betterdiscordctl` will kill all processes
      # by that name as part of the `uninstall` command
      wrappedDiscordName = "discord-better";

      discordBinary = pkgs.discord.override {
        enableAutoscroll = true;
        withOpenASAR = true;
      };

      # Mainly sourced from https://github.com/NixOS/nixpkgs/issues/195512#issuecomment-1814318443
      # and https://github.com/sersorrel/sys/blob/main/hm/discord/default.nix
      krispPatcher = pkgs.writers.writePython3Bin "discord-krisp-patcher" {
        libraries = with pkgs.python3Packages; [
          pyelftools
          capstone
        ];
        flakeIgnore = [
          "E265" # from nix-shell shebang
          "E501" # line too long (82 > 79 characters)
          "F403" # `from module import *` used; unable to detect undefined names
          "F405" # name may be undefined, or defined from star imports: module
        ];
      } (builtins.readFile ./krisp-patcher.py);

      openh264Library = "${pkgs.openh264}/lib/libopenh264.so";
      openh264CacheDirectory = "$HOME/.config/discord/discord_asset_cache/openh264";
      expectedOpenh264Name = "libopenh264-2.5.1-linux64.7.so";

      restoreOpenh264 = pkgs.writeShellScriptBin "restore-openh264" ''
        DESTINATION="$1"

        echo "Restoring OpenH264 library \"$DESTINATION\"..."
        ln --symbolic --no-dereference --force "${openh264Library}" "$DESTINATION"
      '';

      discordWrapped = pkgs.writeShellScriptBin wrappedDiscordName ''
        # BetterDiscord
        ${pkgs.betterdiscordctl}/bin/betterdiscordctl uninstall
        ${pkgs.betterdiscordctl}/bin/betterdiscordctl install

        # Patch Krisp
        ${pkgs.findutils}/bin/find -L $HOME/.config/discord -name 'discord_krisp.node' -exec ${krispPatcher}/bin/discord-krisp-patcher {} +

        # Restore OpenH264 and put it back if Discord deletes it while running - fixes an issue with video playback not working
        # Mostly sourced from https://github.com/NixOS/nixpkgs/issues/597743#issuecomment-7428879170
        ${restoreOpenh264}/bin/restore-openh264 "${openh264CacheDirectory}/${expectedOpenh264Name}"

        for LIBRARY in "${openh264CacheDirectory}"/libopenh264-*-linux64.*.so; do
          [ -e "$LIBRARY" ] || [ -L "$LIBRARY" ] || continue
          ${restoreOpenh264}/bin/restore-openh264 "$LIBRARY"
        done

        ${pkgs.inotify-tools}/bin/inotifywait -m -q -e delete,moved_from --format '%f' "${openh264CacheDirectory}" |
          while read -r name; do
            case "$name" in
              libopenh264-*-linux64.*.so)
                ${restoreOpenh264}/bin/restore-openh264 "${openh264CacheDirectory}/$name"
                ;;
            esac
          done &
        trap 'pkill -f "inotifywait.*${openh264CacheDirectory}" 2>/dev/null' EXIT

        # Run Discord
        ${discordBinary}/bin/discord "$@"
      '';
    in {
      home-manager.users.${userInfo.username}.home.packages = [
        (
          if cfg.wrapDiscord
          then discordWrapped
          else discordBinary
        )
      ];

      # Add Discord as a high-priority program
      custom.desktop.suckless.dwm.highPriorityPrograms = [
        (
          if cfg.wrapDiscord
          then wrappedDiscordName
          else "discord"
        )
      ];
    }
  );
}
