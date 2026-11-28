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

  config = lib.mkIf cfg.enable (
    let
      # Based on https://github.com/kobe-koto/ddcci-probe
      ddcciProbeDisplays = pkgs.writeShellScriptBin "ddcci-probe-displays" ''
        shopt -s nullglob

        if [[ "$EUID" -ne 0 ]]; then
          echo "Must be run as root" >&2
          exit 1
        fi

        DDC_DEVICE_ADDRESS="0x37"

        for DRM_CONNECTOR_PATH in /sys/class/drm/card*-*; do
          DDC_LINK_PATH="$DRM_CONNECTOR_PATH/ddc"
          [ -e "$DDC_LINK_PATH" ] || continue

          I2C_BUS_NAME="$(basename "$(readlink -f "$DDC_LINK_PATH")")"
          I2C_BUS_NUMBER="''${I2C_BUS_NAME#i2c-}"
          I2C_BUS_SYSFS_PATH="/sys/bus/i2c/devices/$I2C_BUS_NAME"
          DDC_CLIENT_SYSFS_PATH="$I2C_BUS_SYSFS_PATH/$I2C_BUS_NUMBER-0037"
          CONNECTOR_STATUS="$(cat "$DRM_CONNECTOR_PATH/status" 2>/dev/null || echo disconnected)"

          if [[ "$CONNECTOR_STATUS" = "connected" ]]; then
            if [[ ! -e "$DDC_CLIENT_SYSFS_PATH" ]]; then
              echo "$I2C_BUS_NAME: monitor connected, binding ddcci"
              if ! echo "ddcci $DDC_DEVICE_ADDRESS" > "$I2C_BUS_SYSFS_PATH/new_device"; then
                echo "$I2C_BUS_NAME: failed to bind ddcci" >&2
              fi
            fi
          else
            if [[ -e "$DDC_CLIENT_SYSFS_PATH" ]]; then
              echo "$I2C_BUS_NAME: monitor disconnected, unbinding ddcci"
              if ! echo "$DDC_DEVICE_ADDRESS" > "$I2C_BUS_SYSFS_PATH/delete_device"; then
                echo "$I2C_BUS_NAME: failed to unbind ddcci" >&2
              fi
            fi
          fi
        done

        ${pkgs.coreutils}/bin/sleep 0.5

        for BRIGHTNESS_PATH in /sys/class/backlight/ddcci*/brightness; do
          # https://github.com/Hummer12007/brightnessctl/blob/master/90-brightnessctl.rules
          echo "Fixing permissions for $BRIGHTNESS_PATH"
          ${pkgs.coreutils}/bin/chgrp video "$BRIGHTNESS_PATH"
          ${pkgs.coreutils}/bin/chmod g+w "$BRIGHTNESS_PATH"
        done
      '';

      udevRule = pkgs.writeTextFile {
        name = "99-ddcci-hotplug.rules";
        destination = "/etc/udev/rules.d/99-ddcci-hotplug.rules";
        text = ''
          ACTION=="change", SUBSYSTEM=="drm", ENV{HOTPLUG}=="1", RUN+="${ddcciProbeDisplays}/bin/ddcci-probe-displays"
        '';
      };
    in {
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

      environment.systemPackages = [ddcciProbeDisplays];
      services.udev.packages = [udevRule];
    }
  );
}
