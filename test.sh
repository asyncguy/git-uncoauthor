#!/usr/bin/env bash
# Runs everything inside a throwaway HOME; your real git config is not touched.
set -uo pipefail

TOOL="$(cd "$(dirname "$0")" && pwd)/git-uncoauthor"
ROOT=$(mktemp -d "${TMPDIR:-/tmp}/uncoauthor-test.XXXXXX")
trap 'rm -rf "$ROOT"' EXIT
export HOME="$ROOT/home" XDG_CONFIG_HOME="$ROOT/home/.config" GIT_CONFIG_NOSYSTEM=1
unset GIT_CONFIG_GLOBAL GIT_DIR GIT_WORK_TREE
mkdir -p "$HOME"
git config --global user.name Tester
git config --global user.email tester@example.com
git config --global init.defaultBranch main

FAILED=0
check() { # check DESCRIPTION COMMAND...
  local what=$1
  shift
  if "$@" >/dev/null 2>&1; then echo "ok    $what"; else echo "FAIL  $what"; FAILED=1; fi
}
not() { ! "$@"; }
# One spelling per path: on Windows git stores C:/ where bash says /tmp.
norm() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else echo "$1"; fi; }
same_path() { [ "$(norm "$1")" = "$(norm "$2")" ]; }
last_has() { git log -1 --format=%B | grep -qF -- "$1"; }
new_repo() { git init -q "$ROOT/$1" && cd "$ROOT/$1"; }
hook() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$1" && chmod +x "$1"; }
commit() { git commit -q --allow-empty "$@"; }

MSG='feat: thing

Body text.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
Co-authored-by: Human <human@example.com>'

cd "$ROOT"
printf '%s\n# ------------------------ >8 ------------------------\n+Co-Authored-By: x <noreply@anthropic.com>\nCo-Authored-By: x <noreply@anthropic.com>\n' "$MSG" >msg
"$TOOL" filter msg --agent claude
check "filter keeps diff below scissors" test "$(grep -c 'x <noreply@anthropic.com>' msg)" = 2
check "filter drops the agent trailer" not grep -q 'Claude Opus 5' msg
printf 'x\n\nCo-authored-by: Copilot <198982749+Copilot@users.noreply.github.com>\n' >msg
"$TOOL" filter msg --agent copilot
check "filter matches a * email" not grep -qi copilot msg

new_repo local
hook .git/hooks/commit-msg 'echo "Old-Hook: ran" >>"$1"'
"$TOOL" install --agent claude >/dev/null 2>&1
commit -m "$MSG"
check "agent trailer removed" not last_has 'noreply@anthropic.com'
check "generated line removed" not last_has 'Generated with'
check "human co-author kept" last_has 'human@example.com'
check "body kept" last_has 'Body text.'
check "previous hook still runs" last_has 'Old-Hook: ran'
"$TOOL" install --agent claude >/dev/null 2>&1
commit -m "$MSG"
check "reinstall keeps previous hook" last_has 'Old-Hook: ran'
"$TOOL" uninstall >/dev/null 2>&1
commit -m "$MSG"
check "uninstall restores previous hook" last_has 'Old-Hook: ran'
check "uninstall stops filtering" last_has 'noreply@anthropic.com'
check "no leftovers" test ! -e .git/hooks/uncoauthor.d

check "scan labels the agent" sh -c "'$TOOL' scan | grep -q '\[claude\].*Claude Opus 5'"

new_repo husky
git config core.hooksPath .husky/_
check "husky repo is refused" not "$TOOL" install --agent claude
check "husky repo is untouched" test ! -e .husky

# global, no existing hooksPath
cd "$ROOT"
"$TOOL" install --agent claude >/dev/null 2>&1
check "global sets core.hooksPath" same_path "$(git config --global core.hooksPath)" "$XDG_CONFIG_HOME/git-uncoauthor/hooks"
check "git init stays quiet" not sh -c "git init -q '$ROOT/quiet' 2>&1 | grep -q fatal"
"$TOOL" install --global --agent claude >/dev/null 2>&1
new_repo global
hook .git/hooks/commit-msg 'echo "Local-Msg: ran" >>"$1"'
hook .git/hooks/pre-commit 'touch pre-commit-ran'
commit -m "$MSG"
check "global removes trailer" not last_has 'noreply@anthropic.com'
check "repo commit-msg still runs" last_has 'Local-Msg: ran'
check "repo pre-commit still runs" test -e pre-commit-ran
hook .git/hooks/pre-commit 'exit 1'
check "failing repo hook still blocks" not git commit -q --allow-empty -m x
rm .git/hooks/pre-commit .git/hooks/commit-msg
"$TOOL" install --local --agent claude >/dev/null 2>&1
commit -m "$MSG"
check "local on top of global works" not last_has 'noreply@anthropic.com'
"$TOOL" uninstall --local >/dev/null 2>&1
"$TOOL" uninstall --global >/dev/null 2>&1
check "global uninstall unsets hooksPath" not git config --global core.hooksPath
check "global hooks dir removed" test ! -e "$XDG_CONFIG_HOME/git-uncoauthor/hooks"

# global, someone else's hooksPath
mkdir -p "$ROOT/mine"
hook "$ROOT/mine/commit-msg" 'echo "Mine: ran" >>"$1"'
git config --global core.hooksPath "$ROOT/mine"
"$TOOL" install --global --agent claude >/dev/null 2>&1
new_repo foreign
commit -m "$MSG"
check "existing global hook still runs" last_has 'Mine: ran'
check "existing global dir filters" not last_has 'noreply@anthropic.com'
check "local install refused under it" not "$TOOL" install --local --agent claude
"$TOOL" uninstall --global >/dev/null 2>&1
check "their hooksPath kept" same_path "$(git config --global core.hooksPath)" "$ROOT/mine"
check "their hook restored" grep -q 'Mine: ran' "$ROOT/mine/commit-msg"

# symlinked CLI, and uninstall after hook settings changed
ln -s "$TOOL" "$ROOT/link"
if [ -L "$ROOT/link" ]; then # Git for Windows copies instead of linking
  check "works through a symlink" sh -c "'$ROOT/link' agents | grep -q claude"
fi
git config --global --unset core.hooksPath
new_repo moved
"$TOOL" install --agent claude >/dev/null 2>&1
git config core.hooksPath .husky/_
check "local uninstall after husky was added" "$TOOL" uninstall --local
git config --global core.hooksPath "$ROOT/mine"

git config --global --unset core.hooksPath
new_repo detect
mkdir -p "$HOME/.codex"
check "detects from config folder" sh -c "'$TOOL' install --yes | grep -q codex"

[ "$FAILED" = 0 ] && echo "All passed." || echo "Some tests failed."
exit "$FAILED"
