#!/usr/bin/env bash
# Tests for sync.sh, in throwaway repositories: bash sync.test.sh
set -uo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

ok() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fail=1; fi; }
write() { mkdir -p "$(dirname "$1")"; printf '%s\n' "${@:2}" > "$1"; }
sync() { out=$("$tmp/harness/sync.sh" "$@" 2>&1); code=$?; }
sums() { (cd "$1" && find . -type f | sort | xargs sha256sum); }

# A harness with an old version (1.0.0) and a new one (2.0.0).
h=$tmp/harness
mkdir -p "$h" && cp "$here/sync.sh" "$h/" && git -C "$h" init -q -b main
write "$h/.claude/settings.json" '{"hook":"old"}'
write "$h/.claude/hooks/guard.ps1" 'old guard'
write "$h/.claude/skills/brief/SKILL.md" 'brief 1'
write "$h/AGENTS.md" '# AGENTS.md' '' 'template' '' '## Choosing the path' '' 'path 1' '' '## Workflow' '' 'flow 1' '' '## Guardrails' '' 'rails' '' '## Gotchas' '' '- none' '' '## Reporting' '' 'report'
write "$h/openspec/config.yaml" 'context: x' 'rules:' '  - one'
git -C "$h" add -A && git -C "$h" commit -qm 1
cp -r "$h" "$tmp/v1" && rm -rf "$tmp/v1/.git" "$tmp/v1/sync.sh"
rm "$h/.claude/hooks/guard.ps1"
write "$h/.claude/HARNESS_VERSION" 2.0.0
write "$h/.claude/settings.json" '{"hook":".claude/hooks/guard.sh"}'
write "$h/.claude/hooks/guard.sh" 'new guard'
write "$h/.claude/skills/brief/SKILL.md" 'brief 2'
write "$h/.claude/skills/release/SKILL.md" 'release'
write "$h/AGENTS.md" '# AGENTS.md' '' 'template' '' '## Choosing the path' '' 'path 2' '' '## Workflow' '' 'flow 2' '' '## Guardrails' '' 'rails' '' '## Git' '' 'git \1 & \n rules' '' '## Gotchas' '' '- none' '' '## Reporting' '' 'report'
git -C "$h" add -A && git -C "$h" commit -qm 2

# A project on the old version, with text of its own.
new_project() {
  rm -rf "$tmp/p" && cp -r "$tmp/v1" "$tmp/p"
  sed -i.bak -e 's/^template$/My app\n\nVerify: npm test\n\nDeploy: main → staging → production (me)/' -e 's/^- none$/- my gotcha/' "$tmp/p/AGENTS.md" && rm "$tmp/p/AGENTS.md.bak"
  printf '\n## My rules\n\nmine\n' >> "$tmp/p/AGENTS.md"
  write "$tmp/p/.claude/skills/own/SKILL.md" own
  write "$tmp/p/plans/a.md" plan
}

new_project; before=$(sums "$tmp/p"); sync "$tmp/p"
ok "without --apply nothing changes" '[ "$before" = "$(sums "$tmp/p")" ] && [ $code = 0 ]'
ok "without --apply it lists the updates" 'grep -q "Would change" <<< "$out" && grep -q "add     .claude/skills/release/SKILL.md" <<< "$out"'

sync "$tmp/p" --apply; a=$(cat "$tmp/p/AGENTS.md")
ok "unedited files are updated" 'grep -qx "brief 2" "$tmp/p/.claude/skills/brief/SKILL.md"'
ok "missing files are added" 'cmp -s "$h/.claude/hooks/guard.sh" "$tmp/p/.claude/hooks/guard.sh"'
ok "unedited sections are updated" 'grep -qx "path 2" <<< "$a" && grep -qx "flow 2" <<< "$a" && ! grep -qx "flow 1" <<< "$a"'
ok "a missing section goes in its place, text unchanged" '[ "$(grep "^## " <<< "$a" | tr "\n" "|")" = "## Choosing the path|## Workflow|## Guardrails|## Git|## Gotchas|## Reporting|## My rules|" ] && grep -qxF "git \\1 & \\n rules" <<< "$a"'
ok "the project keeps its own lines and sections" 'grep -qx "My app" <<< "$a" && grep -qx "Verify: npm test" <<< "$a" && grep -q "^Deploy: main → staging" <<< "$a" && grep -qx -- "- my gotcha" <<< "$a" && grep -qx mine <<< "$a"'
ok "the project keeps its own files" 'grep -qx own "$tmp/p/.claude/skills/own/SKILL.md" && grep -qx plan "$tmp/p/plans/a.md"'
ok "a file the harness dropped is listed, not deleted" '[ -f "$tmp/p/.claude/hooks/guard.ps1" ] && grep -q "guard.ps1" <<< "$out"'
ok "the spacing stays as it was" '! grep -qzP "\n\n\n" "$tmp/p/AGENTS.md"'
ok "the version is written" 'grep -qx 2.0.0 "$tmp/p/.claude/HARNESS_VERSION"'
before=$(sums "$tmp/p"); sync "$tmp/p" --apply
ok "a second run changes nothing" '[ "$before" = "$(sums "$tmp/p")" ]'
sync "$tmp/p"; ok "then it says up to date" 'grep -q "Up to date" <<< "$out"'

new_project; write "$tmp/p/.claude/skills/brief/SKILL.md" 'my brief'; write "$tmp/p/.claude/settings.json" '{"hook":"mine"}'
sed -i.bak 's/^flow 1$/flow 1, mine/' "$tmp/p/AGENTS.md"; sync "$tmp/p" --apply
ok "an edited file is left alone and listed" 'grep -qx "my brief" "$tmp/p/.claude/skills/brief/SKILL.md" && grep -q "  .claude/skills/brief/SKILL.md" <<< "$out"'
ok "an edited section is left alone and listed" 'grep -qx "flow 1, mine" "$tmp/p/AGENTS.md" && grep -q "section \"Workflow\"" <<< "$out"'
ok "with edits the version is not written" '[ ! -e "$tmp/p/.claude/HARNESS_VERSION" ]'
ok "it warns when the guard does not run" 'grep -q "WARNING: the harness guard does not run" <<< "$out"'

new_project; sed -i.bak 's/^## Choosing the path$/## Sizes/' "$tmp/p/AGENTS.md"; sync "$tmp/p" --apply
ok "a missing section with no clear place is listed, not added" '! grep -q "^## Choosing the path" "$tmp/p/AGENTS.md" && grep -q "no clear place" <<< "$out"'

new_project; sed -i.bak 's/$/\r/' "$tmp/p/AGENTS.md"; sync "$tmp/p" --apply
ok "Windows line ends do not count as an edit" 'grep -qx "path 2" "$tmp/p/AGENTS.md"'

mkdir "$tmp/empty"; sync "$tmp/empty" --apply; ok "a folder without the harness is refused" '[ $code = 2 ] && [ -z "$(ls -A "$tmp/empty")" ]'
sync "$h"; ok "the harness itself is refused" '[ $code = 2 ]'
sync "$tmp/p" --force; ok "an unknown option is refused" '[ $code = 2 ]'

exit "$fail"
