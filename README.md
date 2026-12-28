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
downloads the `main` branch to a temporary directory, and applies the configuration.
It does not leave a copy of the repo behind.

## Usage

Run these from a clone of this repo:

```sh
just build          # Rebuild personal (default)
just build work     # Rebuild work machine
just update         # Update all flake inputs
```

## What's configured

Applies to `personal` and `work` unless noted; `test` only installs `just`.
As much as possible is kept as code. The exceptions are 1Password and Google Chrome on `work`,
which are installed through company device management.

- **Shell**: zsh with Oh My Zsh, autosuggestions, syntax highlighting, and Starship prompt
- **Agents**: Claude Code inside the herdr desktop app
- **Display**: HiDPI modes for non-Retina external monitors via display override plists
- **Editor**: Helix (`hx`) set as `$EDITOR`, with a theme that follows the macOS appearance
- **System**: macOS defaults (Dock, Finder, key repeat), Cloudflare DNS (personal), Touch ID for sudo
- **Security**: SSH logins and commit signing through 1Password
- **Dev tools**: direnv + nix-direnv, git with per-machine identity, Colima for containers
- **Terminal code nav**: fuzzy file browsing, live code search, and syntax-highlighted git diffs
  via the [fuzzy module](./modules/fuzzy)

## Structure

```
machines/
  personal/
    users/         # Home Manager user config
    package-managers/  # Home Manager settings, 1Password GUI
  work/            # Same layout without 1Password GUI and Chrome, plus Claude Code skills
  test/            # Minimal CI config
modules/
  agents/          # Claude Code and herdr
  display/         # HiDPI display overrides
  editor/          # Helix
  fuzzy/           # File browsing, code search, git diffs
  keys/            # SSH and commit signing keys
  system/          # macOS system defaults
  terminal/        # zsh and Starship
flake.nix          # Flake inputs and darwinConfigurations
justfile           # Build commands
install.sh         # Bootstrap script
```
