{
  config,
  pkgs,
  lib,
  inputs,
  userInfo,
  system,
  ...
}: let
  cfg = config.custom.desktop.photography;
in {
  options.custom.desktop.photography = with lib; {
    enable = mkEnableOption "the photography processing setup";
  };

  config = lib.mkIf cfg.enable (
    let
      unftpControlPort = 2121;
      unftpDataPort = 2122;

      exportsDirectoryPath = "/home/${userInfo.username}/pictures/camera/exports";

      # https://stackoverflow.com/questions/10956668/run-a-shell-command-when-a-file-is-added
      convertCameraRawExports = pkgs.writeShellScriptBin "convert-camera-raw-exports" ''
        ${pkgs.inotify-tools}/bin/inotifywait \
          --monitor \
          --recursive \
          --quiet \
          --event close_write \
          --format '%w%f' "${exportsDirectoryPath}" \
        | while IFS= read -r UPLOADED_FILE; do
            case "$UPLOADED_FILE" in
              *.RAW|*.raw|*.ARW|*.arw) ;;
              *) continue ;;
            esac

            # The file path is provided twice because `dnglab convert` replaces the file extension on its own (which is undocumented with no way to turn it off, for some reason)
            ${pkgs.dnglab}/bin/dnglab convert --embed-raw false --keep-mtime true --compression lossless "$UPLOADED_FILE" "$UPLOADED_FILE"
          done
      '';

      serveCameraExportsDir = pkgs.writeShellScriptBin "serve-camera-exports-dir" ''
        ${convertCameraRawExports}/bin/convert-camera-raw-exports &
        trap 'kill 0' EXIT

        ${pkgs.unftp}/bin/unftp \
          -v \
          --auth-type anonymous \
          --bind-address 0.0.0.0:${builtins.toString unftpControlPort} \
          --passive-ports ${builtins.toString unftpDataPort}-${builtins.toString unftpDataPort} \
          --root-dir ${exportsDirectoryPath}
      '';
    in {
      networking.firewall.allowedTCPPorts = [
        unftpControlPort
        unftpDataPort
      ];

      users.users.${userInfo.username}.packages = with pkgs; [
        inputs.self.packages.${system}.rawtherapee
        (darktable.override {
          # https://www.darktable.org/2026/06/meet-darktable-5.6-ai-tools/
          withAi = true;
        })
        dnglab
        exiftool
        serveCameraExportsDir
        unftp
      ];

      # Add the programs as high-priority
      custom.desktop.suckless.dwm.highPriorityPrograms = [
        "darktable"
        "rawtherapee"
      ];
    }
  );
}
