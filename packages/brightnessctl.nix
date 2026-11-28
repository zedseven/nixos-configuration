{
  brightnessctl,
  lib,
  fetchFromGitHub,
  coreutils,
  ...
}:
brightnessctl.overrideAttrs (oldAttrs: {
  version = "0.5.1";

  src = fetchFromGitHub {
    owner = "Hummer12007";
    repo = "brightnessctl";
    rev = "e70bc55cf053caa285695ac77507e009b5508ee3";
    hash = "sha256-agteP/YPlTlH8RwJ9P08pwVYY+xbHApv9CpUKL4K0U0=";
  };

  # Removes a `pkg-config` patch that is no longer necessary
  postPatch = ''
    substituteInPlace 90-brightnessctl.rules \
      --replace-fail /bin/ ${coreutils}/bin/
  '';

  nativeBuildInputs = builtins.filter (package: (package.pname or "") != "pkg-config") (
    oldAttrs.nativeBuildInputs or []
  );

  meta.maintainers = with lib.maintainers; oldAttrs.meta.maintainers ++ [zedseven];
})
