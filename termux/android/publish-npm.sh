#!/usr/bin/env bash
# Publish the Android/Bionic node-pty tarball to the eduardo191labs npm org.
#
# The build produces one tarball whose package name is `node-pty`. npm cannot
# publish a name the account does not own, so the tarball is repacked as
# `@eduardo191labs/node-pty`. The addon path inside the package is unchanged
# (prebuilds/android-arm64/pty.node), so the org package is a drop-in for the
# upstream one and @lydell/node-pty's android variant can depend on it.
#
# Requires NODE_AUTH_TOKEN (the org token) in the environment.

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC="$ROOT/artifacts"
STAGE="$ROOT/artifacts/npm"
REGISTRY="${NPM_REGISTRY:-https://registry.npmjs.org/}"

: "${NODE_AUTH_TOKEN:?NODE_AUTH_TOKEN is required to publish}"
test -d "$SRC" || { echo "error: $SRC missing; build the artifacts first" >&2; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE"

shopt -s nullglob

for tgz in "$SRC"/*.tgz; do
  name="$(tar xzOf "$tgz" package/package.json | python3 -c 'import json,sys;print(json.load(sys.stdin)["name"])')"
  case "$name" in
    node-pty) target="@eduardo191labs/node-pty" ;;
    *) echo "skip $name (not this fork's package)"; continue ;;
  esac

  work="$STAGE/work-$(basename "$tgz" .tgz)"
  rm -rf "$work"
  mkdir -p "$work"
  tar xzf "$tgz" -C "$work"

  python3 - "$work/package/package.json" "$target" <<'PY'
import json, sys
path, target = sys.argv[1], sys.argv[2]
pkg = json.load(open(path))
pkg["name"] = target
pkg["publishConfig"] = {"access": "public"}
json.dump(pkg, open(path, "w"), indent=2)
print(f"  {pkg['name']} {pkg['version']}")
PY

  # npm rejects a version that already exists with E403, and re-running a
  # workflow for the same commit is routine here. Skip instead of failing.
  ver="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$work/package/package.json")"
  if npm view "$target@$ver" version --registry "$REGISTRY" >/dev/null 2>&1; then
    echo "already published $target@$ver, skipping"
    continue
  fi

  out="$STAGE/$(basename "$tgz")"
  ( cd "$work/package" && npm pack --pack-destination "$STAGE" >/dev/null )
  packed="$(ls -t "$STAGE"/*.tgz | head -1)"
  [ "$packed" = "$out" ] || mv "$packed" "$out"

  echo "publishing $target@$ver"
  npm publish "$out" --registry "$REGISTRY" --access public
done

echo "→ published to $REGISTRY under @eduardo191labs"
