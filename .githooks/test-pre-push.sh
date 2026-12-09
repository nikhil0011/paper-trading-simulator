#!/bin/bash
# Tests for .githooks/pre-push. Fake `swift` and `xcodebuild` commands stand in for the real
# tools, so the hook's control flow is tested quickly. Run: bash .githooks/test-pre-push.sh

dir=$(cd "$(dirname "$0")" && pwd)
hook="$dir/pre-push"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
pass=0
fail=0
count=0

mkdir "$root/bin"
cat > "$root/bin/swift" <<'FAKE'
#!/bin/sh
echo "swift $* @ $(basename "$PWD")" >> "$FAKE_LOG"
case " $FAKE_SWIFT_FAIL " in
    *" $(basename "$PWD") "*) echo "fake test failure in $(basename "$PWD")" >&2; exit 1 ;;
esac
exit 0
FAKE
cat > "$root/bin/xcodebuild" <<'FAKE'
#!/bin/sh
echo "xcodebuild $*" >> "$FAKE_LOG"
if [ -n "$FAKE_XCODEBUILD_FAIL" ]; then echo "fake build failure" >&2; exit 1; fi
exit 0
FAKE
chmod +x "$root/bin/swift" "$root/bin/xcodebuild"

# new_repo "PackageA PackageB" withproject
new_repo() {
    count=$((count + 1))
    repo="$root/r$count"
    mkdir -p "$repo"
    git -C "$repo" init -q
    git -C "$repo" config user.name Test
    git -C "$repo" config user.email test@example.com
    for p in $1; do mkdir -p "$repo/Packages/$p"; : > "$repo/Packages/$p/Package.swift"; done
    [ "$2" = "withproject" ] && mkdir -p "$repo/PaperTrader.xcodeproj"
    echo x > "$repo/file.txt"
    git -C "$repo" add -A && git -C "$repo" -c core.hooksPath=/dev/null commit -q -m "chore(repo): start"
    : > "$root/log"
}

run_hook() { # env assignments are passed as arguments, e.g. FAKE_SWIFT_FAIL=B
    (cd "$repo" && env "$@" PATH="$root/bin:$PATH" FAKE_LOG="$root/log" \
        bash "$hook" origin url < /dev/null > "$root/out" 2>&1)
    code=$?
}

ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
expect_code() { [ "$code" -eq "$1" ] && ok || bad "$2 [exit $code, wanted $1]"; }
expect_out() { grep -q -- "$1" "$root/out" && ok || bad "$2 [output lacks '$1']"; }
expect_log() { grep -q -- "$1" "$root/log" && ok || bad "$2 [calls lack '$1']"; }
expect_no_log() { grep -q -- "$1" "$root/log" && bad "$2 [calls include '$1']" || ok; }

new_repo "A B" withproject; run_hook X=1
expect_code 0 "all steps pass"
expect_log "swift test @ A" "all pass: tests ran in A"
expect_log "swift test @ B" "all pass: tests ran in B"
expect_log "xcodebuild.*build" "all pass: app was built"
expect_log "generic/platform=iOS Simulator" "build targets a generic simulator"
expect_log "CODE_SIGNING_ALLOWED=NO" "build is unsigned"

new_repo "" ""; run_hook X=1
expect_code 0 "nothing to build or test"

new_repo "A B" withproject; run_hook FAKE_SWIFT_FAIL=B
expect_code 1 "a failing package blocks the push"
expect_out "B" "failure names the package"
expect_out "fake test failure" "failure shows the end of the output"
expect_no_log "xcodebuild" "fail fast: no app build after a failed test"

new_repo "A" withproject; run_hook FAKE_XCODEBUILD_FAIL=1
expect_code 1 "a failing app build blocks the push"
expect_out "fake build failure" "build failure shows its output"

new_repo "A B C" withproject; run_hook X=1
expect_log "swift test @ C" "a new package is found automatically"

new_repo "A" ""; mkdir "$repo/Packages/NotAPackage"; run_hook X=1
expect_no_log "NotAPackage" "folder without Package.swift is ignored"

new_repo "A" withproject; echo change >> "$repo/file.txt"; run_hook X=1
expect_code 0 "uncommitted changes only warn"
expect_out "uncommitted" "warning mentions uncommitted changes"

new_repo "A" ""; mkdir "$repo/.githooks"
printf '#!/bin/sh\nexit 1\n' > "$repo/.githooks/test-broken.sh"
git -C "$repo" add -A && git -C "$repo" -c core.hooksPath=/dev/null commit -q -m "chore(repo): add a test"
run_hook X=1
expect_code 1 "a failing hook test blocks the push"
expect_out "test-broken" "failure names the hook test"

new_repo "A" ""; mkdir "$repo/.githooks"
printf '#!/bin/sh\nexit 0\n' > "$repo/.githooks/test-fine.sh"
git -C "$repo" add -A && git -C "$repo" -c core.hooksPath=/dev/null commit -q -m "chore(repo): add a test"
run_hook X=1
expect_code 0 "a passing hook test allows the push"

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
