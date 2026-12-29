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
just update claude-desktop  # Update one package not covered by nixpkgs
```

## What's configured

Applies to `personal` and `work` unless noted; `test` only installs `just`.
As much as possible is kept as code. The exceptions are 1Password and Google Chrome on `work`,
which are installed through company device management.

- **Shell**: zsh with Oh My Zsh, autosuggestions, syntax highlighting, and Starship prompt
- **Agents**: the Claude desktop app, with Claude Code settings and skills
- **Display**: HiDPI modes for non-Retina external monitors via display override plists
- **Editor**: Vim set as `$EDITOR`
- **System**: macOS defaults (Dock, Finder, key repeat), Cloudflare DNS (personal), Touch ID for sudo
- **Security**: SSH logins and commit signing through 1Password
- **Dev tools**: direnv + nix-direnv, git with per-machine identity, Colima for containers

## Structure

```
machines/
  personal/
    users/         # Home Manager user config
  work/            # Same layout, plus Claude Code skills
  test/            # Minimal CI config
modules/
  agents/          # Claude desktop app and Claude Code
  core/            # Shared command-line tools, git, direnv and Colima
  display/         # HiDPI display overrides
  keys/            # SSH and commit signing keys
  system/          # macOS system defaults and Home Manager settings
  terminal/        # zsh, Starship and the Terminal.app profile
flake.nix          # Flake inputs and darwinConfigurations
justfile           # Build commands
install.sh         # Bootstrap script
```
