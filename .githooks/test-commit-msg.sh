#!/bin/sh
# Tests for .githooks/commit-msg. Run: sh .githooks/test-commit-msg.sh
# Accept cases must exit 0. Reject cases must exit exactly 1 and explain why on stderr.

dir=$(cd "$(dirname "$0")" && pwd)
hook="$dir/commit-msg"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

# The hook reads the banned-words file of the repo it runs in, so run it in a scratch repo
# with fake words. The real list is never used here.
repo="$tmp/repo"
git init -q "$repo"
printf 'forbiddenword\nsecondword\n' > "$repo/.git/info/banned-words.txt"

run_hook() {
    printf '%s' "$1" > "$tmp/msg"
    (cd "$repo" && sh "$hook" "$tmp/msg" > /dev/null 2> "$tmp/err")
    code=$?
}

accepts() {
    run_hook "$2"
    if [ "$code" -eq 0 ]; then pass=$((pass + 1)); else
        fail=$((fail + 1)); echo "FAIL (should accept): $1 [exit $code]"; fi
}

rejects() {
    run_hook "$2"
    if [ "$code" -eq 1 ] && [ -s "$tmp/err" ]; then pass=$((pass + 1)); else
        fail=$((fail + 1)); echo "FAIL (should reject with a reason): $1 [exit $code]"; fi
}

pad() { # pad N -> N letter a's
    i=0; out=""
    while [ "$i" -lt "$1" ]; do out="${out}a"; i=$((i + 1)); done
    printf '%s' "$out"
}

# --- accepted messages
accepts "docs example"            "feat(engine): reject trades on a stale price
"
accepts "first commit"            "chore(repo): add .gitignore
"
accepts "every type"              "refactor(model): rename a field
"
accepts "subject of 72 chars"     "chore(repo): $(pad 59)
"
accepts "message with a body"     "fix(market): drop a bad tick

The tick had a negative price.
"
accepts "CLAUDE.md file name"     "docs(repo): add root CLAUDE.md
"
accepts "git comment lines"       "chore(repo): add a file
# Please enter the commit message
# Lines starting with '#' are ignored
"

# --- rejected messages
rejects "no type"                 "add stuff
"
rejects "unknown type"            "feature(engine): add a thing
"
rejects "uppercase type"          "Feat(engine): add a thing
"
rejects "unknown scope"           "feat(core): add a thing
"
rejects "missing scope"           "feat: add a thing
"
rejects "no space after colon"    "feat(engine):add a thing
"
rejects "empty subject"           "feat(engine): 
"
rejects "subject of 73 chars"     "chore(repo): $(pad 60)
"
rejects "Co-Authored-By trailer"  "feat(app): add a screen

Co-Authored-By: Someone <a@example.com>
"
rejects "co-authored-by lowercase" "feat(app): add a screen

co-authored-by: Someone <a@example.com>
"
rejects "Generated with line"     "feat(app): add a screen

Generated with a tool
"
rejects "word Claude in subject"  "feat(app): ask claude to help
"
rejects "Claude in body"          "feat(app): add a screen

Written with Claude.
"
rejects "claude.ai link"          "feat(app): add a screen

https://claude.ai/code/session_123
"
rejects "empty message"           ""

# --- banned words (fake list in the scratch repo)
rejects "banned word in subject"  "feat(app): add forbiddenword screen
"
rejects "banned word in body"     "feat(app): add a screen

This was copied from secondword.
"
rejects "banned word uppercase"   "feat(app): add FORBIDDENWORD screen
"
if grep -iq 'forbiddenword\|secondword' "$tmp/err"; then
    fail=$((fail + 1)); echo "FAIL: the error output repeats a banned word"
else pass=$((pass + 1)); fi

mv "$repo/.git/info/banned-words.txt" "$tmp/banned-saved"
accepts "no banned-words file"    "feat(app): add forbiddenword screen
"
: > "$repo/.git/info/banned-words.txt"
accepts "empty banned-words file" "feat(app): add forbiddenword screen
"
mv "$tmp/banned-saved" "$repo/.git/info/banned-words.txt"

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
