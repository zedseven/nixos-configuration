{
  lib,
  stdenv,
  fetchFromGitHub,
  pkg-config,
  fontconfig,
  libx11,
  libxinerama,
  libxft,
  zlib,
  bash,
  nix,
  conf ? {
    prompt = null;
    displayOnScreenTop = true;
    listLinesCount = 0;
    wordDelimiters = " ";
    font = {
      family = "monospace";
      pixelSize = 10;
    };
    colours = {
      normalForeground = "#bbbbbb";
      normalBackground = "#222222";
      selectedForeground = "#eeeeee";
      selectedBackground = "#005577";
      outForeground = "#000000";
      outBackground = "#00ffff";
      highlightForeground = "#ffc978";
      highPriorityForeground = "#bbbbbb";
      highPriorityBackground = "#333333";
    };
  },
  extraConfigText ? "",
  extraLibs ? [],
}:
stdenv.mkDerivation {
  pname = "dmenu";
  version = "5.4-custom";

  src = fetchFromGitHub {
    owner = "zedseven";
    repo = "dmenu";
    rev = "e66fc01ffe534f7fc1972ac6edea6ebf35df57f4";
    hash = "sha256-0lG0Pvy9LfbwFVkC0hQ8y8/BGwTVVwoVb+keX1S/YXc=";
  };

  strictDeps = true;

  makeFlags = ["PKG_CONFIG=${stdenv.cc.targetPrefix}pkg-config"];

  nativeBuildInputs = [pkg-config];

  buildInputs =
    [
      fontconfig
      libx11
      libxinerama
      libxft
      zlib
    ]
    ++ extraLibs;

  patches = [
    ./nix-run.patch
    ./configurable.patch
  ];

  postPatch = let
    codeStringOrNull = value:
      if value == null
      then "NULL"
      else "\"${value}\"";
    boolAsIntString = value:
      if value
      then "1"
      else "0";
  in ''
    substituteInPlace dmenu_run \
      --replace-fail "/usr/bin/env bash" "${bash}/bin/bash" \
      --replace-fail "nix " "${nix}/bin/nix "
    sed -ri -e 's!\<(dmenu|dmenu_path|stest)\>!'"$out/bin"'/&!g' dmenu_run
    sed -ri -e 's!\<stest\>!'"$out/bin"'/&!g' dmenu_path

    cp config.def.h config.h

    substituteInPlace config.h \
      --replace-fail "@PROMPT@" '${(codeStringOrNull conf.prompt)}' \
      --replace-fail "@DISPLAY_ON_SCREEN_TOP@" "${(boolAsIntString conf.displayOnScreenTop)}" \
      --replace-fail "@LIST_LINES_COUNT@" "${(builtins.toString conf.listLinesCount)}" \
      --replace-fail "@WORD_DELIMITERS@" "${conf.wordDelimiters}" \
      --replace-fail "@FONT_FAMILY@" "${conf.font.family}" \
      --replace-fail "@FONT_PIXEL_SIZE@" "${(builtins.toString conf.font.pixelSize)}" \
      --replace-fail "@COLOUR_NORMAL_FOREGROUND@" "${conf.colours.normalForeground}" \
      --replace-fail "@COLOUR_NORMAL_BACKGROUND@" "${conf.colours.normalBackground}" \
      --replace-fail "@COLOUR_SELECTED_FOREGROUND@" "${conf.colours.selectedForeground}" \
      --replace-fail "@COLOUR_SELECTED_BACKGROUND@" "${conf.colours.selectedBackground}" \
      --replace-fail "@COLOUR_OUT_FOREGROUND@" "${conf.colours.outForeground}" \
      --replace-fail "@COLOUR_OUT_BACKGROUND@" "${conf.colours.outBackground}" \
      --replace-fail "@COLOUR_HIGHLIGHT_FOREGROUND@" "${conf.colours.highlightForeground}" \
      --replace-fail "@COLOUR_HIGH_PRIORITY_FOREGROUND@" "${conf.colours.highPriorityForeground}" \
      --replace-fail "@COLOUR_HIGH_PRIORITY_BACKGROUND@" "${conf.colours.highPriorityBackground}"

    echo "" >> config.h
    echo '''${extraConfigText}''' >> config.h
  '';

  preConfigure = ''
    makeFlagsArray+=(
      PREFIX="$out"
      CC="$CC"
      # default config.mk hardcodes dependent libraries and include paths
      INCS="`$PKG_CONFIG --cflags fontconfig x11 xft xinerama`"
      LIBS="`$PKG_CONFIG --libs   fontconfig x11 xft xinerama`"
    )
  '';

  meta = {
    homepage = "https://github.com/zedseven/dmenu";
    description = "zedseven's custom fork of dmenu";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [zedseven];
    mainProgram = "dmenu";
    platforms = lib.platforms.unix;
  };
}
