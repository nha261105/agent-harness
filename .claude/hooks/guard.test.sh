#!/usr/bin/env bash
# Tests for guard.sh. Run: bash .claude/hooks/guard.test.sh
# Each case feeds one Bash command to the guard and checks its answer:
# pass = let through, ask = sent to the human's approval prompt, block = blocked.

guard="$(dirname "$0")/guard.sh"
fail=0

check() { # <pass|ask|block> <command>
  local input out got
  input=$(jq -cn --arg c "$2" '{tool_input: {command: $c}}')
  out=$(echo "$input" | bash "$guard" 2>/dev/null)
  case "$?:$out" in
    0:) got=pass ;;
    0:*'"permissionDecision":"ask"'*) got=ask ;;
    2:*) got=block ;;
    *) got="unexpected: $out" ;;
  esac
  if [ "$got" = "$1" ]; then
    printf 'ok    %-5s  %s\n' "$1" "$2"
  else
    echo "FAIL  want $1, got $got:  $2"
    fail=1
  fi
}

# Ordinary commands pass.
check pass 'ls -la'
check pass 'npm test'
check pass 'grep -rn "environment" src'
check pass 'cat src/env.ts'
check pass 'git status && git log --oneline -5'

# Secret .env files are blocked, wherever the path appears.
check block 'cat .env'
check block 'cat ./.env'
check block 'cat config/.env.local'
check block 'source .env.production'
check block 'cp .env.staging /tmp/x'
check block 'grep KEY .env; echo done'
check block 'FILE=.env node load.js'
check block 'cat .env.example.local'
check block 'rm -rf .env'

# Templates without secrets pass.
check pass 'cat .env.example'
check pass 'diff .env.sample .env.template'

# A push written with options before "push" would skip the ask rule, so it is blocked.
check block 'git -C ../app push'
check block 'git --no-pager push origin main'
# A plain push is left to the ask rule.
check pass 'git push origin feat/x'

# Deleting a folder asks.
check ask 'rm -rf src'
check ask 'rm -r docs'
check ask 'rm -f -R docs'
check ask 'rm docs -rf'
check ask 'rm --recursive docs'
check ask 'sudo /bin/rm -rf /srv/data'
check ask 'npm test && rm -rf src 2>/dev/null'
check ask "bash -c 'rm -rf src'"
check ask 'ls | xargs rm -rf'
check ask 'rm -rf "$DIR"'
check ask 'rm -rf dist src'
check ask 'rm -rf dist/../src'
check ask 'rm -rf /tmp'
check ask 'rm -rf /tmp/*'
check ask 'rm -rf /tmp/../home'
check ask 'rm -rf my-dist'
check ask 'git log $(rm -rf src)'
check ask $'cd app\nrm -rf src'
check ask $'rm -rf \\\n  src'
# Temporary folders and output that a build or test makes again pass.
check pass 'rm -rf /tmp/scorm-smoke'
check pass 'rm -rf "/tmp/smoke" 2>/dev/null'
check pass 'rm -rf dist node_modules/ ./web/.next > /dev/null'
check pass 'rm -rf test-results; npx playwright test'
check pass 'rm -f notes.txt'
check pass 'docker run --rm -it node sh'
check pass 'git rm -r old'
check pass 'grep -rn "rm -rf src" docs'
check pass 'git commit -m "stop using rm -rf src"'

# Throwing away work that is not committed asks.
check ask 'git reset --hard'
check ask 'git -C ../app reset --hard HEAD~1'
check ask 'git fetch && git reset -q --hard origin/main'
check ask 'git clean -fd'
check ask 'git clean -d --force'
check ask 'git checkout -- src/a.ts'
check ask 'git checkout HEAD -- src/a.ts'
check ask 'git checkout .'
check ask 'git restore src/a.ts'
check ask 'git restore --staged --worktree src/a.ts'
check ask 'git stash drop'
check ask 'git stash clear'
check pass 'git reset HEAD~1'
check pass 'git clean -n'
check pass 'git checkout -b feat/x'
check pass 'git restore --staged src/a.ts'
check pass 'git stash pop'
check pass 'git switch main && git pull --ff-only'
check pass 'git branch -D feat/x'

# Deleting docker data asks.
check ask 'docker volume rm app_db'
check ask 'docker volume prune -f'
check ask 'docker compose down -v'
check ask 'docker compose -f dev.yml down --volumes'
check ask 'docker-compose down -v'
check ask 'docker system prune -af --volumes'
check pass 'docker compose down'
check pass 'docker volume ls'
check pass 'docker builder prune -f'

# Deleting data in any database asks, test databases too.
check ask 'psql -c "DROP TABLE users"'
check ask 'psql -c "drop database if exists app_test"'
check ask 'psql app -c "DELETE FROM jobs WHERE id = 1"'
check ask 'psql -c "BEGIN; truncate users"'
check ask 'psql -c "TRUNCATE TABLE users"'
check ask 'echo "DROP TABLE users" | psql'
check ask $'psql <<EOF\nALTER TABLE users\nDROP COLUMN name;\nEOF'
check ask 'dropdb app_test'
check ask 'npx prisma migrate reset --force'
check ask 'npx prisma db push --force-reset'
check ask 'uv run alembic downgrade -1'
check ask 'php artisan migrate:fresh'
check ask 'bin/rails db:drop'
check ask 'npx supabase db reset'
check ask 'redis-cli FLUSHALL'
check ask 'mongosh --eval "db.users.deleteMany({})"'
check pass 'psql -c "SELECT * FROM users"'
check pass 'npx prisma migrate dev'
check pass 'uv run alembic upgrade head'
check pass 'grep -rn "DROP TABLE" migrations'
check pass 'git commit -m "add drop table migration"'
check pass 'truncate -s 0 app.log'

# A message or a search that only names a delete passes, and hides nothing that follows it.
check pass 'orca orchestration send --type worker_done --body "ran alembic downgrade; then rm -rf src"'
check pass $'orca orchestration ask --question "Tests DROP TABLE users.\nIs that fine; or git reset --hard?"'
check pass 'git commit -m "document git reset --hard; drop table x" -m "rm -rf src"'
check pass "grep -rnE 'drop table|rm -rf src' docs | head"
check ask 'git commit -m "it'"'"'s done" && rm -rf src'
check ask 'grep -q "x" a.txt && psql -c "DROP TABLE users"'
check ask 'orca orchestration send --body "done"; git reset --hard'
check ask 'orca orchestration send --body "$(rm -rf src)"'
check ask 'grep x <(rm -rf src)'
check ask $'git commit -F - <<EOF\nit\'s done\nEOF\nrm -rf src; echo \'x\''

exit "$fail"
