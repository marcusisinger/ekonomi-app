#!/usr/bin/env bash
# Pre-push checks for the public repo. Run on the Mac before pushing:
#   scripts/check-before-push.sh
# Fails (non-zero exit) on any problem.
set -u
fail=0
say() { printf "%s\n" "$*"; }
bad() { fail=1; printf "FAIL: %s\n" "$*"; }
ok()  { printf "ok:   %s\n" "$*"; }

cd "$(git rev-parse --show-toplevel)"

# 1. Working tree: only known generated/untracked paths may be dirty.
dirty=$(git status --porcelain | grep -vE "^\?\? (App/Info\.plist|Riksdaler\.xcodeproj/|build/)$" || true)
if [ -n "$dirty" ]; then
  say "Untracked/uncommitted changes beyond known generated files:"
  say "$dirty"
  bad "commit or stash these before pushing"
else
  ok "working tree clean (except known generated files)"
fi

# 2. StoreKit config: valid JSON, local-only, product present.
python3 - <<'PY' || fail=1
import json, sys
try:
    d = json.load(open("Configuration/Riksdaler.storekit"))
except Exception as e:
    print(f"FAIL: Riksdaler.storekit is not valid JSON: {e}"); sys.exit(1)
s = d.get("settings", {})
for key in ("_developerTeamID", "_applicationInternalID"):
    if key in s:
        print(f"FAIL: synced StoreKit file (contains {key}); this public repo must use the local file only"); sys.exit(1)
prods = d.get("products", [])
if not any(p.get("productID") == "com.isinger.Riksdaler.pro" and p.get("type") == "NonConsumable"
           and p.get("displayPrice") and p.get("localizations")
           for p in prods):
    print("FAIL: Riksdaler Pro product missing, mistyped, or without price/localizations"); sys.exit(1)
print("ok:   Riksdaler.storekit valid, local-only, product present")
PY

# 3. No credential/secret files in the diff to push.
bad_files=$(git diff --name-only origin/main...HEAD 2>/dev/null | grep -Ei "\.(p8|key|pem|asc)$|(^|/)\.env|credentials|secret" || true)
if [ -n "$bad_files" ]; then
  say "$bad_files"; bad "sensitive-looking files in diff to push"
else
  ok "no credential/secret files in diff"
fi

# 4. Secret patterns in added lines of the diff to push.
added=$(git diff origin/main...HEAD -- . ":(exclude)scripts/check-before-push.sh" 2>/dev/null | grep "^+" | grep -v "^+++" || true)
if printf "%s" "$added" | grep -Eq "ghp_|github_pat_|gho_|xox[baprs]-|AKIA[0-9A-Z]{16}|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|Bearer [A-Za-z0-9._-]{20,}"; then
  bad "secret-like pattern found in diff to push"
else
  ok "no secret-like patterns in diff"
fi

# 5. Report what will be pushed.
ahead=$(git rev-list --count origin/main..HEAD 2>/dev/null || echo "?")
say "Commits ahead of origin/main: $ahead"

if [ "$fail" -ne 0 ]; then
  say "Do not push yet — fix the failures above."
  exit 1
fi
say "All pre-push checks passed. Safe to push."
