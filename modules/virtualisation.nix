{
  config,
  pkgs,
  lib,
  userInfo,
  ...
}: let
  cfg = config.custom;
in {
  options.custom.virtualisation = with lib; {
    enable = mkEnableOption "virtualisation support";
  };

  config = lib.mkIf cfg.virtualisation.enable (
    lib.mkMerge [
      {
        hardware.nvidia-container-toolkit.enable = true;

        virtualisation = {
          libvirtd.enable = true; # Also installs `qemu`

          oci-containers.backend = "podman";
          podman = {
            enable = true;
            extraPackages = lib.optionals (config.boot.supportedFilesystems.zfs or false) [pkgs.zfs]; # Required because the host uses ZFS
          };
        };

        users.groups.libvirtd.members = [userInfo.username];
        #security.polkit.enable = true;
      }
      (lib.mkIf cfg.desktop.enable {
        programs.virt-manager.enable = true;
      })
    ]
  );
}
