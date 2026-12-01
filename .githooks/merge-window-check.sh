# Merge-window stop, for the day of the rebrand merges (command-center
# .claude/plans/rebrand-trial-gallery.md, "The merge window", rows 0 and 8).
#
# Off unless the stop file exists. While it exists, it refuses a commit on main, a merge commit
# on main, a push to main and a gtm deploy, except from a shell started with MERGE_WINDOW set to
# the date the file holds. Row 0 creates the file; row 8 deletes it.
#
# WHAT IT DOESN'T STOP. This is the one full list; the hooks and the plan point here.
#  1. Merges done on GitHub: its site, `gh pr merge`, Dependabot. No local hook runs. On the
#     day those are held by pr-review.stop (the review session) and the stop line that row 0
#     adds to each repo's CLAUDE.md (other sessions), not by this check.
#  2. `--no-verify`: skips all three hooks, the push one included.
#  3. Moves of local main that make no checked commit: cherry-pick, revert and `git am` skip
#     pre-commit and pre-merge-commit; rebase, reset, `pull --rebase` and `update-ref` make no
#     commit at all. All of them are refused only when main is pushed.
#  4. Old hooks: git runs the hooks of the checked-out tree. A worktree on a branch older than
#     this file, or a main checkout that hasn't pulled since, runs hooks without the check.
#  5. Unwired checkouts: only a checkout whose core.hooksPath is .githooks runs these hooks
#     (`make hooks-install`, or the SessionStart guard, sets it).
#  6. Other machines: the stop file lives on this Mac only; anywhere else the check does nothing.
#  7. The window session's MERGE_WINDOW passes to every command and subagent it starts.
#  8. Deploys outside the guarded targets: `wrangler pages deploy` or `wrangler deploy` run
#     directly, and the Makefile targets its comment lists as not guarded.
#  9. MERGE_WINDOW_FILE: when it is set and not empty, whether exported or put in front of one
#     command (meant for tests and the dry run), it points the check at another file and the
#     real stop file is never read. If that other file isn't there, or holds a date the shell's
#     MERGE_WINDOW matches, the check passes even while the real stop file is on. Set but
#     empty, it is ignored and the real stop file is read.
#
# Dry run before the day, without touching the real file: point MERGE_WINDOW_FILE at a scratch
# file, as scripts/test-merge-window.sh does.
#
#   echo 2026-12-01 > ~/.config/development-manager/merge-window     # on
#   rm ~/.config/development-manager/merge-window                      # off
#
# Sourced, not run: .githooks/pre-commit and pre-merge-commit call `mw_check commit`,
# .githooks/pre-push calls `mw_check push` (it reads the refs on stdin), and the Makefile's
# merge-window-guard calls `mw_check deploy`. MERGE_WINDOW_FILE moves the stop file (see 9).
mw_check() {
  mw_stop="${MERGE_WINDOW_FILE:-$HOME/.config/development-manager/merge-window}"
  # A broken symlink fails -e but is still a stop file someone made, so it counts as on.
  [ -e "$mw_stop" ] || [ -L "$mw_stop" ] || return 0
  mw_hit=""
  case "$1" in
    commit)
      [ "$(git symbolic-ref --quiet --short HEAD 2>/dev/null)" = main ] && mw_hit="a commit on main" ;;
    push)
      while read -r _lref _lsha mw_rref _rsha; do
        [ "$mw_rref" = refs/heads/main ] && mw_hit="a push to main"
      done ;;
    deploy)
      mw_hit="a deploy" ;;
    *)
      echo "ev=merge_window_error reason=unknown_mode mode=$1" >&2
      echo "merge-window: mw_check takes commit, push or deploy, not '$1'." >&2
      return 1 ;;
  esac
  [ -n "$mw_hit" ] || return 0
  # Only a guarded action gets here, so a bad stop file never blocks work on a branch.
  mw_why=""
  if [ -L "$mw_stop" ] && [ ! -e "$mw_stop" ]; then
    mw_why=broken_symlink; mw_say="a symlink to $(readlink "$mw_stop"), which isn't there"
  elif [ ! -f "$mw_stop" ]; then
    mw_why=not_a_file; mw_say="not a plain file"
  elif [ ! -r "$mw_stop" ]; then
    mw_why=unreadable; mw_say="not readable"
  fi
  if [ -n "$mw_why" ]; then
    echo "ev=merge_window_refused reason=$mw_why what=\"$mw_hit\" file=$mw_stop" >&2
    echo "merge-window: $mw_stop is $mw_say, so $mw_hit is refused. It should be a file holding the window's date (YYYY-MM-DD); fix or remove it." >&2
    return 1
  fi
  mw_date=$(tr -d '[:space:]' < "$mw_stop")
  if [ -z "$mw_date" ]; then
    echo "ev=merge_window_refused reason=empty_stop_file file=$mw_stop" >&2
    echo "merge-window: $mw_stop is empty. Write the window's date in it (YYYY-MM-DD), or delete it to turn the stop off." >&2
    return 1
  fi
  [ "${MERGE_WINDOW:-}" = "$mw_date" ] && return 0
  echo "ev=merge_window_refused what=\"$mw_hit\" window=$mw_date got=${MERGE_WINDOW:-unset}" >&2
  echo "merge-window: the rebrand merge window ($mw_date) is on, so $mw_hit is refused." >&2
  echo "  Only the window session merges and deploys while it's on. Work on a branch and open a PR." >&2
  echo "  The window session itself is started with MERGE_WINDOW=$mw_date exported." >&2
  return 1
}
