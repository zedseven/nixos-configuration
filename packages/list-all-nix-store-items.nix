{
  writeShellScriptBin,
  coreutils,
  nix,
  ...
}:
writeShellScriptBin "list-all-nix-store-items" ''
  # Exit early if any command is unsuccessful
  set -o errexit
  set -o pipefail

  # Input arguments
  OUTPUT_FILE="$1"

  # Input validation
  if [[ -z "$OUTPUT_FILE" ]]; then
    echo "USAGE: ''${BASH_SOURCE[0]} <OUTPUT_FILE>"
    >&2 echo "ERROR: Please provide the output file path."
    exit 1
  fi

  # It uses `current-system` instead of `booted-system` because the latter may not change
  # when servers are updated without rebooting
  CURRENT_SYSTEM=$(${coreutils}/bin/readlink -f /run/current-system)
  DERIVATION=$(${nix}/bin/nix-store --query --deriver "$CURRENT_SYSTEM")

  export LC_ALL=C

  {
    ${nix}/bin/nix-store --query --requisites "$CURRENT_SYSTEM"
    if [ "$DERIVATION" != "unknown-deriver" ]; then
      ${nix}/bin/nix-store --query --requisites --include-outputs "$DERIVATION"
    fi
  } | ${coreutils}/bin/sort --unique > "$OUTPUT_FILE"
''
