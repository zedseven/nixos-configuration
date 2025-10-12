{
  config,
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
        virtualisation.libvirtd.enable = true; # Also installs `qemu`

        users.groups.libvirtd.members = [userInfo.username];
        #security.polkit.enable = true;
      }
      (lib.mkIf cfg.desktop.enable {
        programs.virt-manager.enable = true;
      })
    ]
  );
}
