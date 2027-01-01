{
  writeShellScriptBin,
  coreutils,
  nix,
  ...
}:
writeShellScriptBin "list-all-nix-closure-components" ''
  # Exit early if any command is unsuccessful
  set -o errexit
  set -o pipefail

  # Input arguments
  OUTPUT_FILE="$1"
  NIX_CLOSURE_PATH="$2"
  INCLUDE_DERIVERS="$3"

  # Input validation
  if [[ -z "$OUTPUT_FILE" ]]; then
    echo "USAGE: ''${BASH_SOURCE[0]} <OUTPUT_FILE> [<NIX_CLOSURE_PATH> <INCLUDE_DERIVERS>]"
    >&2 echo "ERROR: Please provide the output file path."
    exit 1
  fi
  if [[ -z "$NIX_CLOSURE_PATH" ]]; then
    NIX_CLOSURE_PATH="/run/current-system"
  fi
  if [[ -z "$INCLUDE_DERIVERS" ]]; then
    INCLUDE_DERIVERS=1
  fi

  CLOSURE=$(${coreutils}/bin/readlink -f "$NIX_CLOSURE_PATH")
  DERIVER=$(${nix}/bin/nix-store --query --deriver "$CLOSURE")

  # To keep the sorting below consistent
  export LC_ALL=C

  {
    ${nix}/bin/nix-store --query --requisites "$CLOSURE"
    if [[ $INCLUDE_DERIVERS == 1 && "$DERIVER" != "unknown-deriver" ]]; then
      ${nix}/bin/nix-store --query --requisites --include-outputs "$DERIVER"
    fi
  } | ${coreutils}/bin/sort --unique > "$OUTPUT_FILE"
''
