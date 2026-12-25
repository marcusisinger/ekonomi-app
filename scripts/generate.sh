#!/usr/bin/env bash
# Generate Riksdaler.xcodeproj from project.yml.
#
# Always use this instead of bare `xcodegen generate`: it stamps
# CURRENT_PROJECT_VERSION in project.yml from the git commit count
# before generating, so every build gets a unique, increasing build
# number. Xcode's own "increment build number" only edits the
# generated .xcodeproj, which the next `xcodegen generate` wipes
# back to whatever project.yml says — that is why the build number
# used to stay at 1. MARKETING_VERSION stays manual (user-facing).
#
# The stamp dirties project.yml; commit it with your change.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "generate.sh: not inside a git work tree" >&2
  exit 1
fi
BUILD_NUMBER="$(git rev-list --count HEAD)"

python3 - "$BUILD_NUMBER" <<'PY'
import re, sys
build = sys.argv[1]
path = "project.yml"
text = open(path).read()
new, n = re.subn(r'^(\s*CURRENT_PROJECT_VERSION:\s*")[^"]*(")',
                 lambda m: m.group(1) + build + m.group(2), text, flags=re.M)
if n != 1:
    sys.exit(f"generate.sh: expected 1 CURRENT_PROJECT_VERSION in {path}, found {n}")
if new != text:
    open(path, "w").write(new)
    print(f"generate.sh: stamped CURRENT_PROJECT_VERSION = {build} in project.yml")
else:
    print(f"generate.sh: CURRENT_PROJECT_VERSION already {build}")
PY

XCODEGEN="$(command -v xcodegen || true)"
if [ -z "$XCODEGEN" ]; then
  for candidate in /opt/homebrew/bin/xcodegen /usr/local/bin/xcodegen; do
    if [ -x "$candidate" ]; then XCODEGEN="$candidate"; break; fi
  done
fi
if [ -z "$XCODEGEN" ]; then
  echo "generate.sh: xcodegen not found (install with: brew install xcodegen)" >&2
  exit 1
fi
exec "$XCODEGEN" generate
