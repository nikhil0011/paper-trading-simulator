#!/bin/sh
# Enables this repository's Git hooks. Run once after cloning:
#   sh scripts/setup-hooks.sh
# Safe to run again: it never overwrites an existing local banned-words file.

root=$(git rev-parse --show-toplevel 2>/dev/null) || {
    echo "setup-hooks: not inside a Git repository" >&2
    exit 1
}
cd "$root" || exit 1

if [ ! -d .githooks ]; then
    echo "setup-hooks: the .githooks folder was not found in $root" >&2
    exit 1
fi

git config core.hooksPath .githooks

for hook in commit-msg pre-commit pre-push; do
    if [ -f ".githooks/$hook" ]; then
        chmod +x ".githooks/$hook"
        echo "setup-hooks: enabled $hook"
    else
        echo "setup-hooks: warning: .githooks/$hook not found" >&2
    fi
done

# Local, untracked list of words that must never be committed. One word per line.
banned=$(git rev-parse --git-path info/banned-words.txt)
mkdir -p "$(dirname "$banned")"
if [ -f "$banned" ]; then
    echo "setup-hooks: kept the existing $banned"
else
    : > "$banned"
    echo "setup-hooks: created an empty $banned (add one word per line)"
fi
