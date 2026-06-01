# GitScope

GitScope is a native macOS app for understanding local Git repositories with multiple branches and worktrees.

It focuses on one job: make commit topology, branch labels, remote refs, and worktree state visible without reading terminal output.

## Features

- Native SwiftUI macOS app
- Visual commit graph with branch and remote badges
- Worktree markers shown directly on the graph
- Clean, dirty, detached, locked, ahead/behind, and missing worktree states
- Minimal worktree overview for quickly checking branch, path, and status
- Safe local actions only: open, reveal, copy path, create worktree, and remove clean worktree

GitScope does not run push, pull, merge, rebase, reset, stash, or branch deletion commands.

## Requirements

- macOS 14 or newer
- Xcode Command Line Tools
- Git available on `PATH`

## Run From Source

```bash
swift run GitScope
```

## Build And Install

```bash
scripts/build-app.sh --install --open
```

The script builds a release app bundle, signs it ad hoc, installs it to `/Applications/GitScope.app` when possible, and opens it.

## Test

```bash
swift test
```

## Fixture Repository

Create a disposable repository for testing graph and worktree states:

```bash
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

Then add `/tmp/gitscope-fixtures/repo` inside GitScope.

## License

MIT
