#!/bin/bash
# Tests for .githooks/pre-commit. Run: bash .githooks/test-pre-commit.sh
# Every case runs a real "git commit" in a scratch repo with fake banned words,
# never the real list. Fake secrets are built from pieces, so this file
# contains no complete secret and can itself be committed.

dir=$(cd "$(dirname "$0")" && pwd)
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
pass=0
fail=0
count=0

new_repo() {
    count=$((count + 1))
    repo="$root/r$count"
    mkdir -p "$repo"
    git -C "$repo" init -q
    git -C "$repo" config user.name Test
    git -C "$repo" config user.email test@example.com
    git -C "$repo" config core.hooksPath "$dir"
    printf 'forbiddenword\nsecondword\n' > "$repo/.git/info/banned-words.txt"
}

stage() { git -C "$repo" add -A; }

commit() {
    out=$(cd "$repo" && git commit -q -m "chore(repo): test" 2>&1)
    code=$?
}

accepts() {
    commit
    if [ "$code" -eq 0 ]; then pass=$((pass + 1)); else
        fail=$((fail + 1)); echo "FAIL (should accept): $1 [exit $code] $out"; fi
}

rejects() {
    commit
    if [ "$code" -ne 0 ] && [ -n "$out" ]; then pass=$((pass + 1)); else
        fail=$((fail + 1)); echo "FAIL (should reject with a reason): $1 [exit $code]"; fi
}

never_prints_word() {
    if printf '%s' "$out" | grep -iq 'forbiddenword\|secondword'; then
        fail=$((fail + 1)); echo "FAIL (output repeats a banned word): $1"
    else pass=$((pass + 1)); fi
}

# --- accepted commits
new_repo; echo "let total = 1" > a.swift; mv a.swift "$repo/"; stage
accepts "clean file"

new_repo; echo "ok" > "$repo/my file.txt"; stage
accepts "clean file with a space in its name"

new_repo; echo "ok" > "$repo/a.txt"; stage; echo "forbiddenword" >> "$repo/a.txt"
accepts "banned word only in an unstaged edit"

new_repo; echo "ok" > "$repo/a.txt"; stage; commit; git -C "$repo" rm -q a.txt
accepts "deleting a file"

new_repo; printf 'x\0forbiddenword' > "$repo/data.bin"; stage
accepts "banned word inside a binary file is skipped"

new_repo; rm "$repo/.git/info/banned-words.txt"; echo "ok" > "$repo/a.txt"; stage
accepts "missing banned-words file"
if printf '%s' "$out" | grep -q 'banned-words'; then pass=$((pass + 1)); else
    fail=$((fail + 1)); echo "FAIL: missing banned-words file should print a warning"; fi

new_repo; : > "$repo/.git/info/banned-words.txt"; echo "ok" > "$repo/a.txt"; stage
accepts "empty banned-words file"

new_repo; printf 'let token = viewModel.token\nlet name = "short"\nvar password: String\n' > "$repo/b.swift"; stage
accepts "code that mentions token and password without a secret"

# --- rejected commits: banned words
new_repo; echo "text forbiddenword text" > "$repo/a.txt"; stage
rejects "banned word in content"; never_prints_word "banned word in content"

new_repo; echo "text FORBIDDENWORD text" > "$repo/a.txt"; stage
rejects "banned word in uppercase"

new_repo; printf 'fine\nline two secondword\n' > "$repo/a.txt"; stage
rejects "second word in the list"

new_repo; echo "ok" > "$repo/forbiddenword.txt"; stage
rejects "banned word in a file path"

new_repo; mkdir "$repo/my dir"; echo "ok" > "$repo/my dir/secondword notes.txt"; stage
rejects "banned word in a path with spaces"

# --- rejected commits: secrets, built from pieces
new_repo; printf 'key = %s\n' "AKIA""IOSFODNN7EXAMPLE" > "$repo/a.txt"; stage
rejects "AWS access key"

new_repo; printf '%s\nabc\n' "-----BEGIN RSA ""PRIVATE KEY-----" > "$repo/a.txt"; stage
rejects "private key header"

new_repo; printf 'x=%s\n' "ghp_""abcdefghijklmnopqrstuvwxyz0123456789" > "$repo/a.txt"; stage
rejects "GitHub token"

new_repo; printf 'x=%s\n' "xoxb-""1234567890-abcdefghij" > "$repo/a.txt"; stage
rejects "Slack token"

new_repo; printf 'x=%s\n' "sk-""abcdefghijklmnopqrstuvwx" > "$repo/a.txt"; stage
rejects "sk- style key"

new_repo; printf 'x=%s\n' "AIza""SyA1234567890abcdefghijklmnopqrstuv" > "$repo/a.txt"; stage
rejects "Google API key"

new_repo; value="abcdefgh12345678"; printf 'api_key = "%s"\n' "$value" > "$repo/a.swift"; stage
rejects "api_key assignment"

new_repo; value="abcdefgh12345678"; printf 'password: "%s"\n' "$value" > "$repo/a.yml"; stage
rejects "password assignment"

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
