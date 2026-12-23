{
  config,
  lib,
  inputs,
  modulesPath,
  system,
  ...
}: let
  swapDevice = "/dev/disk/by-uuid/3433d9c0-ebca-4967-88d9-5669d188728c";
in {
  imports = [(modulesPath + "/installer/scan/not-detected.nix")];

  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "nvme"
        "usb_storage"
        "sd_mod"
        "rtsx_pci_sdmmc"
      ];
      kernelModules = [];

      luks.devices = {
        crypt-key.device = "/dev/disk/by-uuid/5a87fc40-0e29-4575-b229-9c6186bea0d1";

        crypt-swap = {
          device = "/dev/disk/by-uuid/76e7e000-376d-4710-a05f-5e1e0df787b2";
          keyFile = "/dev/mapper/crypt-key";
        };

        crypt-root = {
          device = "/dev/disk/by-uuid/07e0d6c0-3452-4151-878b-55fa71078654";
          keyFile = "/dev/mapper/crypt-key";
        };
      };

      # Defines the dependency of the ZFS `rpool` on `crypt-root`
      # The old way was setting `preLVM = true` on the LUKS devices, but that is now deprecated
      # The names of the services are `zfs-import-<ZFS_POOL>` and `systemd-cryptsetup@<LUKS_DEVICE>`, respectively
      # systemd escapes hyphens in instance names with `\x2d`
      systemd.services."zfs-import-rpool" = {
        after = [
          "systemd-cryptsetup@crypt\\x2droot.service"
          "dev-mapper-crypt\\x2droot.device"
        ];
        requires = ["dev-mapper-crypt\\x2droot.device"];
      };

      services.udev.packages = [
        inputs.self.packages.${system}.luks-keyfile-raw-block-device-fix
      ];
    };

    loader.grub.enableCryptodisk = true;
    supportedFilesystems = ["zfs"];

    kernelModules = ["kvm-intel"];
    extraModulePackages = [];
    kernelParams = [
      "debug"
      "rd.systemd.show_status=true"
      "rd.udev.log_level=info"
      "systemd.journald.forward_to_console=1"
      "systemd.log_target=console"
      "systemd.log_level=debug"
    ];
    consoleLogLevel = 7;

    resumeDevice = swapDevice;
  };

  fileSystems = {
    "/" = {
      device = "none";
      fsType = "tmpfs";
      options = [
        "defaults"
        "size=16G"
        "mode=755"
      ];
    };

    "/boot" = {
      device = "/dev/disk/by-uuid/8844-033D";
      fsType = "vfat";
    };

    "/nix" = {
      device = "rpool/local/nix";
      fsType = "zfs";
    };

    "/home" = {
      device = "rpool/safe/home";
      fsType = "zfs";
    };

    "/persist" = {
      device = "rpool/safe/persist";
      fsType = "zfs";
      neededForBoot = true; # Required because this is where the secret decryption key is stored
    };
  };

  swapDevices = [{device = swapDevice;}];

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = system;
  powerManagement.cpuFreqGovernor = lib.mkDefault "powersave";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
