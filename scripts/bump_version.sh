#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSIONS_FILE="$ROOT_DIR/versions.json"

PLATFORM="${1:-macos}"
PART="${2:-patch}"

if [[ ! -f "$VERSIONS_FILE" ]]; then
  echo "Error: $VERSIONS_FILE not found." >&2
  exit 1
fi

python3 - "$VERSIONS_FILE" "$PLATFORM" "$PART" <<'PY'
import json
import sys

path, platform, part = sys.argv[1], sys.argv[2], sys.argv[3]

with open(path, "r", encoding="utf-8") as f:
    data = json.load(f)

if platform not in data:
    print(f"Error: unknown platform '{platform}'. Valid: {', '.join(data.keys())}", file=sys.stderr)
    sys.exit(1)

entry = data[platform]
major, minor, patch = [int(x) for x in entry["version"].split(".")]

if part == "major":
    major += 1
    minor = 0
    patch = 0
elif part == "minor":
    minor += 1
    patch = 0
elif part == "patch":
    patch += 1
else:
    print(f"Error: unknown bump part '{part}'. Use patch, minor, or major.", file=sys.stderr)
    sys.exit(1)

new_version = f"{major}.{minor}.{patch}"
new_build = int(entry.get("build", 0)) + 1
entry["version"] = new_version
entry["build"] = new_build

with open(path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")

prefix = entry.get("tagPrefix", f"{platform}-v")
print(f"{new_version} (build {new_build}, tag: {prefix}{new_version})")
PY
