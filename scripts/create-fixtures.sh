#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-/tmp/gitscope-fixtures}"
PERF_COMMITS="${GITSCOPE_PERF_COMMITS:-0}"

if [[ "${2:-}" == "--perf" ]]; then
  PERF_COMMITS="${3:-500}"
fi

if [[ -z "$ROOT" || "$ROOT" == "/" ]]; then
  echo "Refusing to recreate unsafe fixture root: ${ROOT:-<empty>}" >&2
  exit 1
fi

if ! [[ "$PERF_COMMITS" =~ ^[0-9]+$ ]]; then
  echo "GITSCOPE_PERF_COMMITS must be a non-negative integer, got: $PERF_COMMITS" >&2
  exit 1
fi

rm -rf "$ROOT"
mkdir -p "$ROOT"

init_repo() {
  local path="$1"
  if ! git init -q -b main "$path" 2>/dev/null; then
    git init -q "$path"
    git -C "$path" checkout -q -b main
  fi
}

configure_repo() {
  git config user.name "GitScope Fixture"
  git config user.email "fixture@example.com"
}

commit_all() {
  local message="$1"
  GIT_AUTHOR_DATE="2024-01-01T00:00:00Z" \
    GIT_COMMITTER_DATE="2024-01-01T00:00:00Z" \
    git commit -q -m "$message"
}

git init -q --bare "$ROOT/origin.git"
init_repo "$ROOT/repo"
cd "$ROOT/repo"
configure_repo
git remote add origin "$ROOT/origin.git"

printf "root\n" > README.md
git add README.md
commit_all "chore: root commit"
git push -q -u origin main

git checkout -q -b feature/demo
printf "feature\n" > feature.txt
git add feature.txt
commit_all "feat: add demo feature"
git push -q -u origin feature/demo

git checkout -q main
printf "main\n" >> README.md
git add README.md
commit_all "docs: update main readme"
GIT_AUTHOR_DATE="2024-01-01T00:00:00Z" \
  GIT_COMMITTER_DATE="2024-01-01T00:00:00Z" \
  git merge -q --no-ff feature/demo -m "Merge branch 'feature/demo'"
git push -q origin main

git branch local/no-worktree

git checkout -q -b remote-only main
printf "remote only\n" > remote-only.txt
git add remote-only.txt
commit_all "feat: add remote-only branch"
git push -q origin HEAD:remote-only
git checkout -q main
git branch -D remote-only >/dev/null
git fetch -q origin

git checkout -q -b feature/ahead-behind main
printf "base\n" > diverged.txt
git add diverged.txt
commit_all "feat: add diverged base"
git push -q -u origin feature/ahead-behind
printf "local ahead\n" >> diverged.txt
git add diverged.txt
commit_all "feat: add local ahead commit"

git clone -q "$ROOT/origin.git" "$ROOT/remote-update"
git -C "$ROOT/remote-update" checkout -q feature/ahead-behind
(
  cd "$ROOT/remote-update"
  configure_repo
  printf "remote ahead\n" >> diverged.txt
  git add diverged.txt
  commit_all "feat: add remote ahead commit"
  git push -q origin feature/ahead-behind
)
git fetch -q origin

git checkout -q main
git worktree add -q "$ROOT/repo-demo-wt" feature/demo
printf "dirty\n" > "$ROOT/repo-demo-wt/dirty.txt"

git worktree add -q --detach "$ROOT/repo-detached-wt" HEAD~1
git worktree add -q "$ROOT/repo-locked-wt" -b worktree/locked main
git worktree lock --reason "GitScope fixture locked worktree" "$ROOT/repo-locked-wt"

if [[ "$PERF_COMMITS" -gt 0 ]]; then
  init_repo "$ROOT/repo-perf"
  (
    cd "$ROOT/repo-perf"
    configure_repo
    printf "0\n" > perf.txt
    git add perf.txt
    commit_all "perf: seed performance fixture"
    i=1
    while [[ "$i" -le "$PERF_COMMITS" ]]; do
      printf "%s\n" "$i" >> perf.txt
      git add perf.txt
      commit_all "perf: add commit $i"
      i=$((i + 1))
    done
  )
fi

printf "Fixture repository: %s\n" "$ROOT/repo"
printf "Origin repository: %s\n" "$ROOT/origin.git"
printf "Default branch: main\n"
printf "Dirty worktree: %s\n" "$ROOT/repo-demo-wt"
printf "Detached worktree: %s\n" "$ROOT/repo-detached-wt"
printf "Locked worktree: %s\n" "$ROOT/repo-locked-wt"
printf "Tracking branch: feature/demo -> origin/feature/demo\n"
printf "Ahead/behind branch: feature/ahead-behind\n"
printf "Remote-only branch: origin/remote-only\n"
printf "Local branch without worktree: local/no-worktree\n"
if [[ "$PERF_COMMITS" -gt 0 ]]; then
  printf "Performance repository: %s (%s commits plus seed)\n" "$ROOT/repo-perf" "$PERF_COMMITS"
fi
