#!/usr/bin/env bash
# Bring the harness files of a project up to the version committed here.
#
#   ./sync.sh <project>           show what would change, change nothing
#   ./sync.sh <project> --apply   change the files; never commits or pushes
#
# A file, or a section of AGENTS.md, is replaced only when it equals some version this
# repository has had, so nobody edited it. Anything else is listed and left alone.
set -euo pipefail

SECTIONS=("Choosing the path" "Workflow" "Guardrails" "Git" "Reporting")
VERSION=.claude/HARNESS_VERSION

die() { echo "sync: $*" >&2; exit 2; }

[ $# -ge 1 ] && [ $# -le 2 ] || die "usage: ./sync.sh <project> [--apply]"
[ "${2:---apply}" = --apply ] || die "unknown option: $2"
apply=${2:+yes}
project=$(cd "$1" 2>/dev/null && pwd -P) || die "no such folder: $1"
cd "$(dirname "${BASH_SOURCE[0]}")"
[ "$project" != "$(pwd -P)" ] || die "that is the harness itself"
[ -f "$project/AGENTS.md" ] && [ -d "$project/.claude" ] ||
  die "no harness in $project; install it first (README.md, \"Install into a project\")"
[ "$(git rev-parse --is-shallow-repository)" = false ] || die "needs the full git history: git fetch --unshallow"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Every blob a path has ever had here, newest first.
blobs() {
  git log --all --format= --raw --no-abbrev --no-renames -- "$1" |
    awk '$4 !~ /^0+$/ && !seen[$4]++ { print $4 }'
}

# The text of one "## " section of stdin, without \r and trailing empty lines.
section() {
  awk -v head="## $1" '
    { sub(/\r$/, "") }
    /^## / { on = ($0 == head) }
    on { if ($0 == "") gap = gap "\n"; else { printf "%s%s\n", gap, $0; gap = "" } }'
}

updates=() edited=() old=()

sync_file() {
  local path=$1 dst="$project/$1" now
  if [ -L "$dst" ]; then edited+=("$path (a symbolic link)"); return; fi
  if [ -f "$dst" ]; then
    now=$(git hash-object --no-filters "$dst")
    [ "$now" != "$(git rev-parse "HEAD:$path")" ] || return 0
    if ! blobs "$path" | grep -qx "$now"; then edited+=("$path"); return; fi
    updates+=("update  $path")
  else
    updates+=("add     $path")
  fi
  [ -n "$apply" ] || return 0
  mkdir -p "$(dirname "$dst")"
  git show "HEAD:$path" > "$dst"
}

# Put the new text of section $1 in place of the old one, or after section $2 when one is given.
write_section() {
  awk -v head="## $1" -v after="## $2" -v new="$tmp/new" '
    function put(  line) { while ((getline line < new) > 0) print line; print ""; done = 1 }
    /^## / {
      if (past && !done) put()
      name = $0; sub(/\r$/, "", name)
      skip = (name == head); past = (name == after)
      if (skip) put()
    }
    !skip { print; last = $0 }
    END { if (!done) { if (last != "") print ""; put() } }' "$project/AGENTS.md" > "$tmp/agents"
  # Drop the empty line left at the end of the file.
  awk '{ if ($0 == "") gap = gap "\n"; else { printf "%s%s\n", gap, $0; gap = "" } }' "$tmp/agents" > "$project/AGENTS.md"
}

sync_section() {
  local name=$1 previous=$2 blob # an empty previous: the section is there, replace it
  git show HEAD:AGENTS.md | section "$name" > "$tmp/new"
  section "$name" < "$project/AGENTS.md" > "$tmp/now"
  cmp -s "$tmp/new" "$tmp/now" && return 0
  if [ -s "$tmp/now" ]; then
    for blob in $agents_blobs; do
      git cat-file blob "$blob" | section "$name" > "$tmp/then"
      cmp -s "$tmp/then" "$tmp/now" && break
      blob=
    done
    if [ -z "$blob" ]; then edited+=("AGENTS.md, section \"$name\""); return; fi
    updates+=("update  AGENTS.md, section \"$name\"")
    previous=
  elif [ -z "$previous" ] || [ -z "$(section "$previous" < "$project/AGENTS.md")" ]; then
    edited+=("AGENTS.md, section \"$name\" (missing, and no clear place to add it)"); return
  else
    updates+=("add     AGENTS.md, section \"$name\"")
  fi
  [ -n "$apply" ] || return 0
  write_section "$name" "$previous"
}

from=$(cat "$project/$VERSION" 2>/dev/null || echo "none written")
to=$(git show "HEAD:$VERSION")

current=$(git ls-tree -r --name-only HEAD -- .claude/settings.json .claude/hooks .claude/skills)
while IFS= read -r path; do sync_file "$path"; done <<< "$current"

agents_blobs=$(blobs AGENTS.md)
previous=
for name in "${SECTIONS[@]}"; do sync_section "$name" "$previous"; previous=$name; done

# Files the harness once had and no longer has.
while IFS= read -r path; do
  if [ -e "$project/$path" ] && ! grep -qxF "$path" <<< "$current"; then old+=("$path"); fi
done < <(git log --all --format= --name-only --no-renames -- .claude/hooks .claude/skills | sort -u | grep .)

list() { echo; echo "$1"; shift; printf '  %s\n' "$@"; }

echo "Project: $project (branch: $(git -C "$project" branch --show-current 2>/dev/null || echo "no git"))"
echo "Version: $from -> $to (harness commit $(git rev-parse --short HEAD), branch $(git branch --show-current))"
[ ${#updates[@]} -eq 0 ] || list "$([ -n "$apply" ] && echo Changed: || echo "Would change:")" "${updates[@]}"
[ ${#edited[@]} -eq 0 ] || list "Edited in the project, left alone. Merge these by hand:" "${edited[@]}"
[ ${#old[@]} -eq 0 ] || list "No longer part of the harness, left alone. Delete them if you do not use them:" "${old[@]}"
if [ -f "$project/openspec/config.yaml" ] &&
  ! cmp -s <(git show HEAD:openspec/config.yaml | sed -n '/^rules:/,$p') <(sed -n '/^rules:/,$p' "$project/openspec/config.yaml" | tr -d '\r'); then
  list "Never touched, but its rules differ from the harness:" "openspec/config.yaml"
fi
if ! grep -q 'hooks/guard\.sh' "$project/.claude/settings.json" 2>/dev/null; then
  list "WARNING: the harness guard does not run here$([ -n "$apply" ] || echo " today"):" ".claude/settings.json does not call .claude/hooks/guard.sh"
fi

echo
if [ ${#edited[@]} -gt 0 ]; then
  echo "The version stays \"$from\" until the edited parts match the harness."
elif [ -n "$apply" ]; then
  echo "$to" > "$project/$VERSION"
  echo "Now at $to. Nothing is committed: review the diff in the project first."
elif [ ${#updates[@]} -eq 0 ] && [ "$from" = "$to" ]; then
  echo "Up to date."
else
  echo "Nothing was changed. Run again with --apply to change it."
fi
