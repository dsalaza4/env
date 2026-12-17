# env

Declarative macOS configuration using [nix-darwin](https://github.com/nix-darwin/nix-darwin)
and [Home Manager](https://github.com/nix-community/home-manager).

## Machines

| Name | Description |
|------|-------------|
| `personal` | Personal machine (default) |
| `work` | Work machine |
| `test` | CI test configuration |

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/dsalaza4/env/main/install.sh | zsh -s -- <machine>
```

Omit `<machine>` to default to `personal`.
The script installs [Determinate Nix](https://determinate.systems/nix/) if needed,
clones this repo, and applies the configuration.

## Usage

```sh
just build          # Rebuild personal (default)
just build work     # Rebuild work machine
just update         # Update all flake inputs
```

## What's configured

- **Shell**: zsh with Oh My Zsh, autosuggestions, syntax highlighting, and Starship prompt
- **Agents**: Claude Code inside the herdr desktop app
- **Display**: HiDPI modes for non-Retina external monitors via display override plists
- **Editor**: Zed set as default for plain text and source code
- **System**: macOS defaults (Dock, Finder, key repeat), Cloudflare DNS (personal), Touch ID for sudo
- **Security**: 1Password GUI
- **Dev tools**: direnv + nix-direnv, git with per-machine identity, Colima for containers
- **Terminal code nav**: fuzzy file browsing, live code search, and syntax-highlighted git diffs
  via the [fuzzy module](./modules/fuzzy)

## Structure

```
machines/
  personal/
    system/        # macOS system defaults
    users/         # Home Manager user config
    package-managers/
  work/            # Same layout, work identity
  test/            # Minimal CI config
modules/
  fuzzy/           # Reusable HM module — file browsing, code search, git diffs
flake.nix          # Flake inputs and darwinConfigurations
justfile           # Build commands
install.sh         # Bootstrap script
```
