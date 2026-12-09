#!/bin/bash
# Tests for scripts/setup-hooks.sh. Run: bash .githooks/test-setup-hooks.sh
# Each case uses a scratch repo that holds a copy of the hooks, like a fresh clone.

dir=$(cd "$(dirname "$0")" && pwd)
script="$dir/../scripts/setup-hooks.sh"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
pass=0
fail=0
count=0

ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }

new_clone() {
    count=$((count + 1))
    repo="$root/r$count"
    mkdir -p "$repo/scripts"
    git -C "$repo" init -q
    git -C "$repo" config user.name Test
    git -C "$repo" config user.email test@example.com
    cp -R "$dir" "$repo/.githooks"
    [ -f "$script" ] && cp "$script" "$repo/scripts/setup-hooks.sh"
    chmod -x "$repo"/.githooks/commit-msg "$repo"/.githooks/pre-commit "$repo"/.githooks/pre-push 2>/dev/null
    rm -f "$repo/.git/info/banned-words.txt"
}

run_setup() { # run_setup [subdir]
    (cd "$repo/${1:-.}" && sh "$repo/scripts/setup-hooks.sh" > "$root/out" 2>&1)
    code=$?
}

# --- a fresh clone is unprotected until the script runs
new_clone; echo x > "$repo/a.txt"; git -C "$repo" add -A
(cd "$repo" && git commit -q -m "bad message" > /dev/null 2>&1) && ok || bad "before setup a bad message goes through"

# --- main run
new_clone; run_setup
[ "$code" -eq 0 ] && ok || bad "setup exits 0 [exit $code]"
[ "$(git -C "$repo" config --get core.hooksPath)" = ".githooks" ] && ok || bad "hooksPath is .githooks"
[ -f "$repo/.git/info/banned-words.txt" ] && ok || bad "banned-words template exists"
[ ! -s "$repo/.git/info/banned-words.txt" ] && ok || bad "banned-words template is empty"
for h in commit-msg pre-commit pre-push; do
    [ -x "$repo/.githooks/$h" ] && ok || bad "$h is executable"
    grep -q "$h" "$root/out" && ok || bad "output mentions $h"
done

# --- after setup, hooks work end to end
echo x > "$repo/a.txt"; git -C "$repo" add -A
(cd "$repo" && git commit -q -m "bad message" > /dev/null 2>&1) && bad "after setup a bad message is refused" || ok
(cd "$repo" && git commit -q -m "chore(repo): first file" > /dev/null 2>&1) && ok || bad "after setup a good message is accepted"

# --- running it again keeps the existing banned-words file
new_clone; run_setup
printf 'fakeword\n' > "$repo/.git/info/banned-words.txt"
run_setup
[ "$code" -eq 0 ] && ok || bad "second run exits 0"
grep -q fakeword "$repo/.git/info/banned-words.txt" && ok || bad "second run keeps the existing words"
grep -q fakeword "$root/out" && bad "output repeats a banned word" || ok

# --- works from a subfolder
new_clone; mkdir "$repo/sub"; run_setup sub
[ "$code" -eq 0 ] && [ "$(git -C "$repo" config --get core.hooksPath)" = ".githooks" ] && ok || bad "works from a subfolder"

# --- clear failures
plain="$root/plain"; mkdir "$plain"
(cd "$plain" && sh "$script" > "$root/out" 2>&1); code=$?
[ "$code" -eq 1 ] && grep -qi "git repository" "$root/out" && ok || bad "outside a repo: exit 1 with a clear message [exit $code]"

new_clone; rm -rf "$repo/.githooks"; run_setup
[ "$code" -eq 1 ] && grep -q "githooks" "$root/out" && ok || bad "missing .githooks: exit 1 with a clear message [exit $code]"

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
