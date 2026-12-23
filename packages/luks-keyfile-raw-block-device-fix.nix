# Fixes a stupid issue caused by NixOS' removal of support for raw block devices used as keyfiles for LUKS devices in 26.05
# - https://discourse.nixos.org/t/bumping-to-26-05-system-boot-fails-to-boot-my-system/78348/2
# - https://discourse.nixos.org/t/boot-initrd-luks-dependent-devices-not-working/79623/2
# - https://ipetkov.dev/blog/installing-nixos-and-zfs-on-my-desktop/#luks-setup
# - https://ipetkov.dev/blog/correcting-my-nixos-luks-mistakes/
{
  lib,
  writeTextFile,
}:
writeTextFile {
  # This needs to be after `99-systemd.rules`, so it uses `A0-*`
  name = "A0-luks-keyfile-raw-block-device-fix.rules";
  destination = "/etc/udev/rules.d/A0-luks-keyfile-raw-block-device-fix.rules";
  text = ''
    SUBSYSTEM=="block", ENV{DM_UUID}=="CRYPT-*", ENV{ID_PART_TABLE_TYPE}=="", ENV{ID_FS_USAGE}=="", ENV{SYSTEMD_READY}="1"
  '';
  meta = {
    description = "Fix for the support for raw block devices used as keyfiles for LUKS devices";
    maintainers = with lib.maintainers; [zedseven];
    platforms = lib.platforms.unix;
  };
}
