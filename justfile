machine := "personal"

build MACHINE=machine:
	@echo "[INFO] Rebuilding system for {{MACHINE}}..."
	sudo nix run .#darwin-rebuild -- switch --flake .#{{MACHINE}}

# Updates all flake inputs, or one package that has a <package>.update.sh
update PACKAGE="":
  #!/usr/bin/env bash
  set -euo pipefail
  if [ -z "{{PACKAGE}}" ]; then
    echo "[INFO] Updating flake..."
    exec nix flake update
  fi
  script=$(find modules -name "{{PACKAGE}}.update.sh")
  if [ -z "$script" ]; then
    echo "[ERROR] No update script for {{PACKAGE}}. Available:" >&2
    find modules -name '*.update.sh' -exec basename {} .update.sh \; >&2
    exit 1
  fi
  "$script"

default: build

alias b := build
alias u := update
