# Manual Test

Use this checklist for a local smoke test of repository scanning, graph rendering, branch state, worktree state, and refresh behavior.

1. Run `scripts/create-fixtures.sh /tmp/gitscope-fixtures`.
2. Run `swift run GitScope`.
3. Add `/tmp/gitscope-fixtures/repo`.
4. Confirm the graph view shows commits, branch badges, and a dirty worktree badge for `feature/demo`.
5. Confirm `feature/demo` shows upstream tracking for `origin/feature/demo`.
6. Confirm `feature/ahead-behind` is shown as both ahead and behind `origin/feature/ahead-behind`.
7. Confirm `origin/remote-only` is visible as a remote branch without a matching local branch.
8. Confirm `local/no-worktree` is visible as a local branch and is not associated with any worktree.
9. Switch to the Worktrees view.
10. Confirm the primary, dirty, detached, and locked worktrees are visually distinct.
11. Confirm the locked worktree shows the lock state for `/tmp/gitscope-fixtures/repo-locked-wt`.
12. Select commits in the graph.
13. Confirm the detail panel updates without layout overlap.
14. Press Refresh.
15. Confirm no error is shown for the fixture repository and the branch/worktree states still match the checklist above.

Optional performance fixture:

1. Run `GITSCOPE_PERF_COMMITS=500 scripts/create-fixtures.sh /tmp/gitscope-fixtures` or `scripts/create-fixtures.sh /tmp/gitscope-fixtures --perf`.
2. Add `/tmp/gitscope-fixtures/repo-perf`.
3. Confirm scanning, graph rendering, commit selection, and Refresh remain responsive with the larger history.

The fixture paths printed by the script are:

- `/tmp/gitscope-fixtures/repo`
- `/tmp/gitscope-fixtures/origin.git`
- `/tmp/gitscope-fixtures/repo-demo-wt`
- `/tmp/gitscope-fixtures/repo-detached-wt`
- `/tmp/gitscope-fixtures/repo-locked-wt`
- `/tmp/gitscope-fixtures/repo-perf` when the optional performance fixture is enabled
