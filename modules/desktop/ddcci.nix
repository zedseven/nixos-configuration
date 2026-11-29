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
      # Based on https://github.com/kobe-koto/ddcci-probe with many changes
      ddcciProbeDisplays = pkgs.writeShellScriptBin "ddcci-probe-displays" ''
        # Treat unmatched patterns as empty strings
        shopt -s nullglob

        if [[ "$EUID" -ne 0 ]]; then
          echo "Must be run as root" >&2
          exit 1
        fi

        # Prevent concurrent runs
        exec 9>/run/ddcci-probe-displays.lock
        ${pkgs.util-linux}/bin/flock -n 9 || exit 0

        # Wait for displays to show up
        for ATTEMPT in $(seq 1 10); do
          if ${pkgs.coreutils}/bin/timeout 10 ${pkgs.ddcutil}/bin/ddcutil detect --brief 2>/dev/null | grep -q "Display"; then
            break
          fi
          sleep 1
        done

        DDC_DEVICE_ADDRESS="0x37"

        # Release all existing bindings
        for DDC_CLIENT_SYSFS_PATH in /sys/bus/i2c/devices/i2c-*/*-0037; do
          DDC_CLIENT_NAME="$(basename "$DDC_CLIENT_SYSFS_PATH")"
          I2C_BUS_NUMBER="''${DDC_CLIENT_NAME%%-*}"
          echo "i2c-$I2C_BUS_NUMBER: releasing existing ddcci client"
          if ! echo "$DDC_DEVICE_ADDRESS" > "/sys/bus/i2c/devices/i2c-$I2C_BUS_NUMBER/delete_device"; then
            echo "i2c-$I2C_BUS_NUMBER: failed to release ddcci client" >&2
          fi
        done

        # Map each valid display's DRM connector to its I2C bus
        declare -A DDC_BUS_BY_CONNECTOR=()
        I2C_BUS_NAME=""
        DRM_CONNECTOR_NAME=""
        IS_VALID_DISPLAY=0

        while IFS= read -r LINE; do
          if [[ "$LINE" =~ ^Display ]]; then
            I2C_BUS_NAME=""
            DRM_CONNECTOR_NAME=""
            IS_VALID_DISPLAY=1
          elif [[ "$LINE" =~ ^Invalid\ display ]]; then
            I2C_BUS_NAME=""
            DRM_CONNECTOR_NAME=""
            IS_VALID_DISPLAY=0
          elif [[ "$LINE" =~ I2C\ bus:[[:space:]]+/dev/(i2c-[0-9]+) ]]; then
            I2C_BUS_NAME="''${BASH_REMATCH[1]}"
          elif [[ "$LINE" =~ DRM\ connector:[[:space:]]+(card[0-9]+-[^[:space:]]+) ]]; then
            DRM_CONNECTOR_NAME="''${BASH_REMATCH[1]}"
          fi

          if [[ "$IS_VALID_DISPLAY" -eq 1 && -n "$I2C_BUS_NAME" && -n "$DRM_CONNECTOR_NAME" ]]; then
            DDC_BUS_BY_CONNECTOR["$DRM_CONNECTOR_NAME"]="$I2C_BUS_NAME"
          fi
        done < <(${pkgs.coreutils}/bin/timeout 10 ${pkgs.ddcutil}/bin/ddcutil detect --brief 2>/dev/null)

        if [[ "''${#DDC_BUS_BY_CONNECTOR[@]}" -eq 0 ]]; then
          echo "No valid DDC/CI displays found by ddcutil" >&2
        fi

        # Bind each connector only after a VCP read succeeds on its bus
        for DRM_CONNECTOR_NAME in "''${!DDC_BUS_BY_CONNECTOR[@]}"; do
          I2C_BUS_NAME="''${DDC_BUS_BY_CONNECTOR[$DRM_CONNECTOR_NAME]}"
          I2C_BUS_NUMBER="''${I2C_BUS_NAME#i2c-}"
          I2C_BUS_SYSFS_PATH="/sys/bus/i2c/devices/$I2C_BUS_NAME"
          CONNECTOR_STATUS="$(cat "/sys/class/drm/$DRM_CONNECTOR_NAME/status" 2>/dev/null || echo disconnected)"

          if [[ "$CONNECTOR_STATUS" != "connected" ]]; then
            continue
          fi

          # This step is required because, if we try to bind before the bus is ready, it creates broken symlinks in `/sys/class/backlight` that can't be removed unless the `ddcci_backlight` driver is reloaded
          VCP_READ_OK=0
          for ATTEMPT in $(seq 1 5); do
            if ${pkgs.coreutils}/bin/timeout 10 ${pkgs.ddcutil}/bin/ddcutil getvcp 10 -b "$I2C_BUS_NUMBER" >/dev/null 2>&1; then
              VCP_READ_OK=1
              break
            fi
            ${pkgs.coreutils}/bin/sleep 1
          done

          if [[ "$VCP_READ_OK" -eq 0 ]]; then
            echo "$I2C_BUS_NAME: VCP 10 read failed, not binding ddcci" >&2
            continue
          fi

          echo "$I2C_BUS_NAME: $DRM_CONNECTOR_NAME connected, binding ddcci"
          if ! echo "ddcci $DDC_DEVICE_ADDRESS" > "$I2C_BUS_SYSFS_PATH/new_device"; then
            echo "$I2C_BUS_NAME: failed to bind ddcci" >&2
          fi
        done

        ${pkgs.coreutils}/bin/sleep 0.5

        # Fix backlight permissions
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
          ACTION=="add|change", SUBSYSTEM=="drm", ENV{HOTPLUG}=="1", RUN+="${ddcciProbeDisplays}/bin/ddcci-probe-displays"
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
