#!/usr/bin/env bash
set -euo pipefail

file="$(dirname "$0")/claude-desktop.nix"
latest="https://claude.ai/api/desktop/darwin/universal/zip/latest/redirect"

url=$(curl -fsS -o /dev/null -w '%{redirect_url}' "$latest")
if [[ ! "$url" =~ ^https://downloads\.claude\.ai/releases/darwin/universal/([0-9.]+)/Claude-([0-9a-f]{40})\.zip$ ]]; then
  echo "[ERROR] unexpected download URL: $url" >&2
  exit 1
fi
version=${BASH_REMATCH[1]}
build=${BASH_REMATCH[2]}

if grep -q "version = \"$version\"" "$file" && grep -q "build = \"$build\"" "$file"; then
  echo "[INFO] claude-desktop is up to date ($version)"
  exit 0
fi

echo "[INFO] Downloading claude-desktop $version..."
hash=$(nix store prefetch-file --json "$url" | sed -E 's/.*"hash":"([^"]+)".*/\1/')
if [[ "$hash" != sha256-* ]]; then
  echo "[ERROR] could not read the hash of $url" >&2
  exit 1
fi

VERSION=$version BUILD=$build HASH=$hash perl -pi -e '
  s/(version = ")[^"]+/$1$ENV{VERSION}/;
  s/(build = ")[^"]+/$1$ENV{BUILD}/;
  s/(hash = ")[^"]+/$1$ENV{HASH}/;
' "$file"
echo "[INFO] claude-desktop updated to $version"
