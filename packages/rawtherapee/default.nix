{
  rawtherapee,
  lib,
  autoconf,
  automake,
  fetchFromGitHub,
  fmt,
  libtool,
  pkg-config,
  ...
}:
rawtherapee.overrideAttrs (
  let
    overrideVersion = "5.13";
  in
    oldAttrs: {
      version = overrideVersion;

      src = fetchFromGitHub {
        owner = "RawTherapee";
        repo = "RawTherapee";
        rev = overrideVersion;
        hash = "sha256-/TzU4jIap9LxnAeW5S17xq43Qq0c/5qWDlR4T+xGEcI=";
      };

      patches = (oldAttrs.patches or []) ++ [./sony-ilce-7cm2.patch];

      nativeBuildInputs =
        (oldAttrs.nativeBuildInputs or [])
        ++ [
          autoconf
          automake
          libtool
          pkg-config
        ];

      buildInputs =
        (builtins.filter (package: (package.pname or "") != "libraw") (oldAttrs.buildInputs or []))
        ++ [fmt];

      cmakeFlags =
        (builtins.filter (flag: flag != "-DWITH_SYSTEM_LIBRAW=\"ON\"") (oldAttrs.cmakeFlags or []))
        ++ ["-DWITH_SYSTEM_FMT=\"ON\""];

      meta.maintainers = with lib.maintainers; oldAttrs.meta.maintainers ++ [zedseven];
    }
)
