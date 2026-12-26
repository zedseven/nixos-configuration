fetchFromGitHub: let
  colourSchemePalettes = import ../../../constants/colour-scheme-palettes.nix;
  catppuccinPalettes = colourSchemePalettes.catppuccin;
  catppuccin-st = fetchFromGitHub {
    owner = "catppuccin";
    repo = "st";
    rev = "37c73559b8ce3da2d7bbcd1538daddbbe45c289d";
    hash = "sha256-r+Dll1Ma3CS7CxwkU3L5gvIRM0BJTHhVeTa5iRsigo0=";
  };
  schemeForCatppuccinPalettes = schemeFromPalette: {
    frappe = schemeFromPalette "frappe";
    latte = schemeFromPalette "latte";
    macchiato = schemeFromPalette "macchiato";
    mocha = schemeFromPalette "mocha";
  };
in {
  dwm.catppuccin = let
    dwmFromPalette = palette: accent: {
      grey1 = catppuccinPalettes.${palette}.base;
      grey2 = catppuccinPalettes.${palette}.surface0;
      grey3 = catppuccinPalettes.${palette}.surface2;
      grey4 = catppuccinPalettes.${palette}.text;
      active = catppuccinPalettes.${palette}.${accent};
    };
  in
    schemeForCatppuccinPalettes dwmFromPalette;

  dmenu.catppuccin = let
    # Based on https://github.com/catppuccin/dmenu
    dmenuFromPalette = palette: accent: {
      normalForeground = catppuccinPalettes.${palette}.text;
      normalBackground = catppuccinPalettes.${palette}.base;
      selectedForeground = catppuccinPalettes.${palette}.base;
      selectedBackground = catppuccinPalettes.${palette}.${accent};
      outForeground = catppuccinPalettes.${palette}.crust;
      outBackground = catppuccinPalettes.${palette}.${accent};
      highlightForeground = catppuccinPalettes.${palette}.red;
      highPriorityForeground = catppuccinPalettes.${palette}.text;
      highPriorityBackground = catppuccinPalettes.${palette}.surface0;
    };
  in
    schemeForCatppuccinPalettes dmenuFromPalette;

  slock.catppuccin = let
    slockFromPalette = palette: {
      initialisation = catppuccinPalettes.${palette}.crust;
      input = catppuccinPalettes.${palette}.blue;
      failed = catppuccinPalettes.${palette}.red;
      capsLock = catppuccinPalettes.${palette}.green;
    };
  in
    schemeForCatppuccinPalettes slockFromPalette;

  st.catppuccin = let
    stFromPalette = palette: builtins.readFile "${catppuccin-st}/themes/${palette}.h";
  in
    schemeForCatppuccinPalettes stFromPalette;
}
