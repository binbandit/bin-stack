#!/usr/bin/env bash
# Install the named codex/rules/<name>.rules into Codex's rules folder as
# bin-stack-<name>.rules, and refresh every bin-stack rule already there. Codex
# loads every *.rules file there at startup but skips symlinks, so these are
# copies: re-run after pulling rule changes. Rules removed from this repo are
# removed from Codex too. These rules let Codex run matching commands outside its
# sandbox without asking: read them before installing.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && /bin/pwd -P)"
RULES_DIR="$ROOT/codex/rules"
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
TARGET="$CODEX_HOME/rules"
PREFIX="bin-stack-"

usage() {
  echo "Usage: $0 [RULE...]"
  echo "       $0 --list"
  echo "Installs each named rule and refreshes the bin-stack rules already installed."
  echo "Example: $0 rex"
}

shopt -s nullglob

case "${1:-}" in
  --list)
    for rule in "$RULES_DIR"/*.rules; do basename "$rule" .rules; done
    exit 0
    ;;
  --help | -h)
    usage
    exit 0
    ;;
esac

for name in "$@"; do
  if [[ ! -f "$RULES_DIR/$name.rules" ]]; then
    echo "error: no rule named $name (see $0 --list)" >&2
    exit 1
  fi
done

# Never invent a harness home the user does not have.
if [[ ! -d "$CODEX_HOME" ]]; then
  echo "skip: no Codex home at $CODEX_HOME" >&2
  exit 0
fi

mkdir -p "$TARGET"

install_rule() {
  local rule="$RULES_DIR/$1.rules"
  local dest="$TARGET/$PREFIX$1.rules"
  if [[ -f "$dest" && ! -L "$dest" ]] && cmp -s "$rule" "$dest"; then
    echo "ok     $dest"
    return
  fi
  rm -f "$dest"
  cp "$rule" "$dest"
  echo "copy   $dest"
}

wanted=("$@")
for installed in "$TARGET/$PREFIX"*.rules; do
  name="$(basename "$installed" .rules)"
  name="${name#"$PREFIX"}"
  if [[ ! -f "$RULES_DIR/$name.rules" ]]; then
    rm -f "$installed"
    echo "remove $installed"
  elif [[ " ${wanted[*]-} " != *" $name "* ]]; then
    wanted+=("$name")
  fi
done

if [[ ${#wanted[@]} -eq 0 ]]; then
  echo "No bin-stack rules installed. Name one to install it (see $0 --list)."
  exit 0
fi

for name in "${wanted[@]}"; do
  install_rule "$name"
done
