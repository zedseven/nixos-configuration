{
  config,
  lib,
  ...
}: let
  cfg = config.custom.symlinks;
in {
  # This is mostly based on the implementation of `environment.etc` in the main NixOS source
  # This allows use of symlinks anywhere on the system, but it has a limitation - systemd-tmpfiles refuses to create symlinks under a directory owned by a non-root user
  options.custom.symlinks = with lib;
    mkOption {
      description = "The symlinks to create.";
      type = types.attrsOf (
        types.submodule (
          {name, ...}: {
            options = {
              target = mkOption {
                description = "Path of the symlink. Defaults to the name of the module.";
                type = types.path;
                default = name;
              };

              source = mkOption {
                description = "Path of the symlink source.";
                type = types.path;
              };

              user = mkOption {
                description = "Owner of the symlink.";
                type = types.str;
                default = "-";
              };

              group = mkOption {
                description = "Group of the symlink.";
                type = types.str;
                default = "-";
              };

              override = mkOption {
                description = "If a file or directory already exists at the destination, it will be removed.";
                type = types.bool;
                default = true;
              };

              onlyOnBoot = mkOption {
                description = "Only create the symlink during boot. Only required if touching the symlink could break a running system.";
                type = types.bool;
                default = false;
              };
            };
          }
        )
      );
      default = {};
    };

  config = {
    # Disable any `environment.etc` entries that may be set up by default if there are defined symlinks for those same locations
    environment.etc = lib.pipe (lib.attrValues cfg) [
      (map (link: (builtins.toString link.target)))
      (builtins.filter (linkTarget: lib.hasPrefix "/etc" linkTarget))
      (map (linkTarget: {
        name = lib.removePrefix "/etc/" linkTarget;
        value.enable = lib.mkDefault false;
      }))
      builtins.listToAttrs
    ];

    # https://www.freedesktop.org/software/systemd/man/latest/tmpfiles.d.html
    systemd.tmpfiles.rules =
      lib.attrsets.mapAttrsToList (
        _: link: let
          type = lib.concatStrings [
            "L"
            (lib.optionalString link.override "+")
            (lib.optionalString link.onlyOnBoot "!")
          ];
          escapeSpaces = text: lib.strings.escapeC [" "] text;
          escapedTarget = escapeSpaces (builtins.toString link.target);
          escapedSource = escapeSpaces (builtins.toString link.source);
        in "${type} ${escapedTarget} - ${link.user} ${link.group} - ${escapedSource}"
      )
      cfg;
  };
}
