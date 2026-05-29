#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-/tmp/gitscope-fixtures}"

if [[ -z "$ROOT" || "$ROOT" == "/" ]]; then
  echo "Refusing to recreate unsafe fixture root: ${ROOT:-<empty>}" >&2
  exit 1
fi

rm -rf "$ROOT"
mkdir -p "$ROOT"

git init -q "$ROOT/repo"
cd "$ROOT/repo"
git config user.name "GitScope Fixture"
git config user.email "fixture@example.com"

default_branch="$(git symbolic-ref --short HEAD)"

echo "root" > README.md
git add README.md
git commit -q -m "chore: root commit"

git checkout -q -b feature/demo
echo "feature" > feature.txt
git add feature.txt
git commit -q -m "feat: add demo feature"

git checkout -q "$default_branch"
echo "main" >> README.md
git add README.md
git commit -q -m "docs: update main readme"

git merge -q --no-ff feature/demo -m "Merge branch 'feature/demo'"

git worktree add -q "$ROOT/repo-demo-wt" feature/demo
echo "dirty" > "$ROOT/repo-demo-wt/dirty.txt"

git worktree add -q --detach "$ROOT/repo-detached-wt" HEAD~1

printf "Fixture repository: %s\n" "$ROOT/repo"
printf "Default branch: %s\n" "$default_branch"
printf "Dirty worktree: %s\n" "$ROOT/repo-demo-wt"
printf "Detached worktree: %s\n" "$ROOT/repo-detached-wt"
