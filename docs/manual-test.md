# Manual Test

Use this checklist for a local smoke test of repository scanning, graph rendering, worktree state, and refresh behavior.

1. Run `scripts/create-fixtures.sh /tmp/gitscope-fixtures`.
2. Run `swift run GitScope`.
3. Add `/tmp/gitscope-fixtures/repo`.
4. Confirm the graph view shows commits, branch badges, and a dirty worktree badge for `feature/demo`.
5. Switch to the Worktrees view.
6. Confirm the primary, dirty, and detached worktrees are visually distinct.
7. Select commits in the graph.
8. Confirm the detail panel updates without layout overlap.
9. Press Refresh.
10. Confirm no error is shown for the fixture repository.

The fixture paths printed by the script are:

- `/tmp/gitscope-fixtures/repo`
- `/tmp/gitscope-fixtures/repo-demo-wt`
- `/tmp/gitscope-fixtures/repo-detached-wt`
