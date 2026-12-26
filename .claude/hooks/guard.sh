#!/usr/bin/env bash
# PreToolUse guard for Bash calls. Needs bash and jq.
# Exit 2 with a message on stderr blocks the call. Exit 0 lets it through, or,
# with an "ask" decision on stdout, sends it to the human's approval prompt.

block() { echo "Blocked by .claude/hooks/guard.sh: $1" >&2; exit 2; }

ask() {
  jq -cn --arg r "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}' \
    || block 'could not write the approval request, so the guard fails closed.'
  exit 0
}

command -v jq >/dev/null 2>&1 || block 'jq is not installed, so the guard fails closed. Ask the human to install jq.'

# jq regexes (Oniguruma) support lookahead, so all checks run in one jq call.
# .env as a path token: starts the token or follows / \ quote = or whitespace,
# with an optional suffix such as .local, and ends the token. Templates without
# secrets (.env.example, .env.sample, .env.template) stay allowed.
# git options before push (git -C dir push, git --no-pager push) slip past the ask rule.
# Plain "git push", also inside && or ;, is left to the ask rule, which splits compound commands.
#
# Deletes that cannot be undone ask first. Searches, Orca messages, and commit messages are
# dropped before the checks, so one that only names a delete does not ask. The rest is split
# into parts at ; & | and newlines, and each part is checked.
# rm -r passes only when every target is visibly inside /tmp or is output a build or test
# makes again; a target the guard cannot read, such as $DIR, asks.
program=$(cat <<'JQ'
def quoted: "\"([^\"\\\\$`]|\\\\.|\\$(?!\\())*\"|'[^']*'";

# Drops the commands named in $names with their arguments, up to the first ; & | < $( ` or newline
# outside quotes. What follows that point is still checked.
def without($names):
  gsub("(?<a>^|[;&|\n])\\s*(" + $names + ")\\s([^;&|<\n\"'\\\\$`]|\\\\.|\\$(?!\\()|" + quoted + ")*"; .a);

def git($sub):test("\\bgit(\\s+-\\S+(\\s+[^-\\s]\\S*)?)*\\s+" + $sub);

def rm_safe:
  (contains("..") or test("\\$\\(|`") | not)
  and (test("^/(var/)?tmp/[\\w.-]")
    or test("(^|/)(node_modules|dist|coverage|htmlcov|test-results|playwright-report|__pycache__|\\.next|\\.nuxt|\\.astro|\\.vite|\\.turbo|\\.pytest_cache|\\.mypy_cache|\\.ruff_cache)(/|$)"));

def rm_asks:
  [match("(^|[\\s(`\"'/\\\\{])rm\\s+(.*)$").captures[1].string] | first // ""
  | gsub("[0-9]*>+\\s*\\S+"; " ") | gsub("[\"')}]"; "") | [splits("\\s+") | select(. != "")]
  | any(.[]; test("^(-[a-zA-Z]*[rR][a-zA-Z]*|--recursive)$"))
    and (map(select(startswith("-") | not)) | length == 0 or any(.[]; rm_safe | not));

def database($all):
  test("\\bdrop\\s+(table|database|schema|column)\\b|\\bdelete\\s+from\\b|\\btruncate\\s+table\\b"; "i")
  or test("\\bTRUNCATE\\s+[\\w\"]")
  or (($all | test("\\b(psql|mysql|mariadb|sqlite3|sqlcmd|execute)\\b")) and test("\\btruncate\\s+[\\w\"]"; "i"))
  or test("\\b(dropDatabase|deleteMany|deleteOne)\\(|\\bflush(all|db)\\b"; "i")
  or test("(^|[\\s/\"'])dropdb\\s|\\bmigrate\\s+reset\\b|--force-reset\\b|\\bmigrate:(fresh|reset|refresh|rollback)\\b|\\bdb:(drop|reset|migrate:(reset|undo\\S*))|\\bdb\\s+reset\\b|\\balembic\\b.*\\sdowngrade\\b|\\bmanage\\.py\\s+flush\\b|\\bschema:drop\\b|\\bdatabase\\s+drop\\b");

(.tool_input.command // "") as $c
| if ($c | test("(^|[\\s\"'/\\\\=])\\.env(?!\\.(example|sample|template)(?=$|[\\s\"';|&)>]))(\\.[\\w.-]+)?(?=$|[\\s\"';|&)>])")) then "env"
  elif ($c | test("\\bgit(\\s+-\\S+(\\s+(?!push\\b)[^-\\s]\\S*)?)+\\s+push\\b")) then "push"
  else
    ($c | gsub("\\\\\n"; " ") | without("grep|egrep|rg|orca|orca-ide")
      | gsub("(?<a>\\bgit\\s[^;&|\n\"']*\\s(-[a-zA-Z]*m|--message)[ =]?)(" + quoted + "|\\s+-m\\s*)+"; .a)) as $c
    | [ ($c | splits("[;&|\n]+")
      | if git("reset\\b.*\\s--hard\\b") or git("clean\\b.*\\s(-[a-zA-Z]*f|--force\\b)")
          or git("checkout\\s(.*\\s)?(--|\\.|-f|--force)(\\s|$)")
          or (git("restore\\s") and ((test("\\s(--staged|-S)\\b") and (test("\\s(--worktree|-W)\\b") | not)) | not))
        then "ask-git"
        elif git("stash\\s+(drop|clear)\\b") then "ask-stash"
        else empty end),
      ($c | without("git") | splits("[;&|\n]+")
      | if rm_asks then "ask-rm"
        elif test("\\b(docker|podman)\\b.*\\bvolume\\s+(rm|remove|prune)\\b|\\b(docker|podman)\\b.*\\bdown\\b.*\\s(-v|--volumes)\\b|\\b(docker|podman)\\b.*\\bprune\\b.*\\s--volumes\\b") then "ask-volume"
        elif database($c) then "ask-db"
        else empty end)
    ] | first // "ok"
  end
JQ
)

verdict=$(jq -r "$program" 2>/dev/null) || block 'could not parse the hook input, so the guard fails closed.'

case "$verdict" in
  ok) exit 0 ;;
  env) block '.env files are off limits. Do not work around this; ask the human.' ;;
  push) block 'write the push as plain "git push ..." so the human gets the approval prompt.' ;;
  ask-git) ask 'This throws away code changes that are not committed yet.' ;;
  ask-stash) ask 'This deletes code put aside with git stash.' ;;
  ask-rm) ask 'This deletes a whole folder for good, or one the guard cannot identify.' ;;
  ask-volume) ask 'This deletes docker volumes, which can hold a database.' ;;
  ask-db) ask 'This deletes or resets data in a database.' ;;
  *) block 'unexpected guard result, so the guard fails closed.' ;;
esac
