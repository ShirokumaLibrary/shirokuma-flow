#!/bin/bash
set -euo pipefail

# Block destructive git/GitHub commands via shirokuma-flow CLI.
# Used as a PreToolUse hook for the Bash tool.
#
# Configuration:
#   Rules:   .shirokuma/config.yaml → hooks.allow
#   Default: All rules in blocked-commands.json are active when hooks.allow is unset
#
# The CLI handles:
#   - Reading blocked-commands.json rules
#   - Filtering by hooks.allow in .shirokuma/config.yaml
#   - Parsing the command and matching each simple command (quoted arguments are
#     handled as described under "Limitation" below)
#   - Pattern matching and deny JSON output
#
# To allow specific commands, edit .shirokuma/config.yaml:
#   hooks:
#     allow:
#       - pr-merge              # Allow gh pr merge
# Rules that guard human-gated operations (force-push, hard-reset, discard-worktree,
# clean-untracked, force-delete-branch and the other rules of that kind) must NOT be
# put in hooks.allow:
# `shirokuma-flow lint` reports that as an error (rule irreversible-op-hooks-allow-escape),
# and hooks.allow is not an authorization channel for those operations. (This hook does
# not refuse such an entry: it still turns the rule off. The error comes from lint.)
#
# Limitation: commands built through a variable are not detected
# (e.g., cmd="git push --force" && eval "$cmd") - the text is not in the command.
# A quoted word that contains no whitespace and no shell metacharacter is also matched
# with its quotes removed, so `git push origin "develop"` is denied like
# `git push origin develop`. Any other quoted argument is replaced by an opaque single
# token before matching, so the ARGUMENT POSITION survives but its CONTENT does not: a
# rule that needs the text inside the quotes still misses - for example a quoted value
# with whitespace, or a value that only exists after expansion (`git push origin "$BRANCH"`;
# another rule, such as the push-target check, may still stop that command -- the point is
# that a rule which needs the branch name cannot read it).
# Literal shell wrappers (bash -c '...', eval '...', including path forms such as
# /bin/bash -c '...') are re-evaluated with the same rules; wrappers built from
# variables, and shells launched under another name (busybox -c '...'), are not.
# This hook is also fail-open by design at these MARKED points: (1) it exits 0 when the
# CLI is absent (below), (2) it exits 0 when the CLI itself exits non-zero (below),
# (3) the CLI allows when its own evaluation throws before a rule has matched (after a
# match it denies), (4) the CLI's built-in session-URL check could not read something it
# needed (for example a message file) and continued without that part of the check, and
# (5) the CLI could not start watching the time limit and continued without it (see "Time
# limit" below). Branches (3), (4) and (5) live in the CLI's
# `hooks evaluate`, not in this file, so this script never sees them and cannot record
# them. The direction stays fail-open on purpose (a second-line layer must not stop every
# Bash call on a checkout without the CLI). The marked branches announce themselves on
# stderr with the same marker "shirokuma-hooks fail-open", so grepping that marker counts
# THOSE paths and none of them passes silently. Do not read "two branches in this file"
# as "two paths in total": the other marked paths are outside this file.
# Do NOT read the list the other way either: it names the MARKED paths, not every
# fail-open path in this layer. The CLI has further allow paths that carry NO marker: it
# warns and allows when it can resolve no rules at all (that call runs with the whole
# second line of defence off -- heavier than any of the marked paths above), and it drops
# a single rule from the decision when that rule declares a guard this CLI does not know
# and the rule opts into that fallback (guardUnknown "pattern-only"). Both write to stderr
# WITHOUT the marker, so "grep the marker" does not count them and must not be read as
# counting every fail-open pass.
# Records go to stderr ONLY: stdout carries the hook JSON contract, and each record
# ends with `|| true` so a closed/broken fd 2 cannot abort the script under `set -e`
# before the explicit `exit 0` (the exit-code contract stays "0 unless deny").
# The second record prints the RESOLVED path of the CLI (from `command -v`) instead of the
# bare name, so a shirokuma-flow shadowed earlier on PATH shows up in the record.
# That does NOT make a shadow observable in general: a replacement that exits 0 with empty
# stdout takes NONE of the marked fail-open branches and prints no marker, so it is a
# further UNMARKED allow path and grepping the marker cannot count it (fail-silent). This
# wrapper does not verify the binary -- no install-root resolution, no checksum, no
# --version probe -- so "grep the marker" only covers the marked branches named above.
#
# Time limit: Claude Code runs the command when this hook does not finish within the
# `timeout` in hooks.json, even if a deny was already printed. The CLI therefore watches
# the limit itself: shortly before it, the CLI prints a deny (unless it already printed
# one) and ends its own process with SIGALRM, which the shell sees as exit code 142. That
# exit is read as "denied", so it prints no marker. Two cases are not covered: time spent
# before the CLI starts watching (starting the shell and node), and a CLI that could not
# write the whole deny to stdout (it exits the same way, but the command is not stopped).
#
# Input: JSON on stdin (Claude Code hook format)
# Output: JSON with permissionDecision (deny) or exit 0 (allow)

# Fail-open: if shirokuma-flow is not available, allow all commands
if ! SHIROKUMA_CLI="$(command -v shirokuma-flow)"; then
  echo "shirokuma-hooks fail-open: block-destructive-commands: shirokuma-flow was not found on PATH; the Bash command was allowed WITHOUT evaluation." >&2 || true
  exit 0
fi

# Pipe stdin to CLI for evaluation
# CLI outputs deny JSON on match, nothing on allow, and exits 0 (142 when it stopped itself
# at the time limit, with the deny JSON already on stdout)
# SHIROKUMA_HOOK_ORIGIN=pretooluse marks the block record as coming from this PreToolUse path
# (record field `origin: "hook"`). Default without it is "manual": tests and hand-typed
# `hooks evaluate` runs are NOT counted as production. A CLI older than this script ignores the
# variable and evaluates as usual; only the record's `origin` field falls back to "manual".
CLI_STATUS=0
SHIROKUMA_HOOK_ORIGIN=pretooluse "$SHIROKUMA_CLI" hooks evaluate || CLI_STATUS=$?
if [ "$CLI_STATUS" -ne 0 ] && [ "$CLI_STATUS" -ne 142 ]; then
  echo "shirokuma-hooks fail-open: block-destructive-commands: '$SHIROKUMA_CLI hooks evaluate' exited non-zero; the Bash command was allowed WITHOUT a completed evaluation." >&2 || true
  exit 0
fi

exit 0
