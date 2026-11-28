{
  config,
  pkgs,
  lib,
  userInfo,
  ...
}: let
  cfg = config.custom.desktop.ddcci;
in {
  options.custom.desktop.ddcci = with lib; {
    enable = mkEnableOption "DDC/CI bindings for monitor backlight control";
  };

  config = lib.mkIf cfg.enable {
    boot = {
      kernelModules = [
        "ddcci_backlight"
        "i2c-dev"
      ];
      extraModulePackages = [
        config.boot.kernelPackages.ddcci-driver
      ];
    };

    hardware.i2c.enable = true;

    users.users.${userInfo.username}.extraGroups = ["i2c"];

    systemd.services.ddc-bind-displays = let
      ddcBindDisplays = pkgs.writeShellScriptBin "ddc-bind-displays" ''
        set -euo pipefail

        mapfile -t VALID_DISPLAY_BUS_NUMBERS < <(
          ${pkgs.ddcutil}/bin/ddcutil detect --brief 2>/dev/null | ${pkgs.gawk}/bin/awk '
        	  /^Display [0-9]+/   { IS_VALID_DISPLAY_BLOCK = 1; next }
        		/^Invalid display/  { IS_VALID_DISPLAY_BLOCK = 0; next }
        		IS_VALID_DISPLAY_BLOCK && /I2C bus:/ { sub(/.*i2c-/, ""); print }
          ' | ${pkgs.coreutils}/bin/sort -un
        )

        for BUS_NUMBER in "''${VALID_DISPLAY_BUS_NUMBERS[@]}"; do
        	BUS_SYSFS_PATH="/sys/bus/i2c/devices/i2c-''${BUS_NUMBER}"
          BACKLIGHT_BRIGHTNESS_SYSFS_PATH="/sys/class/backlight/ddcci''${BUS_NUMBER}/brightness"
        	DDC_CLIENT_PATH="''${BUS_SYSFS_PATH}/''${BUS_NUMBER}-0037"

          if [[ ! -d "$BUS_SYSFS_PATH" ]]; then
        		echo "i2c-''${BUS_NUMBER}: sysfs node missing, skipping" >&2
        		continue
        	fi

        	if [[ -e "$DDC_CLIENT_PATH" ]]; then
        		echo "i2c-''${BUS_NUMBER}: ddcci already bound at `0x37`"
        		continue
        	fi

          if echo ddcci 0x37 > "''${BUS_SYSFS_PATH}/new_device" 2>/dev/null; then
            # Set the permissions on the backlight devices' brightness controls so that they can be changed by the user
            # https://github.com/Hummer12007/brightnessctl/blob/master/90-brightnessctl.rules
            ${pkgs.coreutils}/bin/chgrp video "''${BACKLIGHT_BRIGHTNESS_SYSFS_PATH}"
            ${pkgs.coreutils}/bin/chmod g+w "''${BACKLIGHT_BRIGHTNESS_SYSFS_PATH}"

        		echo "i2c-''${BUS_NUMBER}: bound ddcci at `0x37`"
        	else
        		echo "i2c-''${BUS_NUMBER}: failed to bind ddcci" >&2
        	fi
        done
      '';
    in {
      description = "Bind ddcci driver to DDC-capable monitor i2c buses";
      wantedBy = ["multi-user.target"];
      after = ["systemd-udev-settle.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${ddcBindDisplays}/bin/ddc-bind-displays";
      };
    };
  };
}
