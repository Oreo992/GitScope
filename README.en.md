# GitScope

[简体中文](README.md)

GitScope is a native macOS app for viewing local Git branches, commit topology, and worktree state.

Its goal is simple: understand branches, worktrees, commit positions, dirty state, and missing worktree paths without reading terminal output.

## Download

Download the latest installer:

[Download GitScope v0.1.0 for macOS](https://github.com/Oreo992/GitScope/releases/download/v0.1.0/GitScope-v0.1.0-macOS.dmg)

Install:

1. Open the downloaded `.dmg` file.
2. Drag `GitScope.app` to `Applications`.
3. Open GitScope from Applications.

This version is locally ad hoc signed and is not Apple notarized. If macOS blocks the first launch, right-click GitScope in Finder and choose Open.

## Features

- Native SwiftUI macOS app
- Visual Git commit graph
- Branch, remote, and worktree markers shown directly on the graph
- Clean, dirty, detached, locked, ahead/behind, and missing worktree states
- Minimal worktree overview for quickly checking branch, path, and status
- Safe local actions only: open, reveal, copy path, create worktree, and remove clean worktree

GitScope does not run push, pull, merge, rebase, reset, stash, or branch deletion commands.

## Run From Source

Requirements:

- macOS 14 or newer
- Xcode Command Line Tools
- Git available on `PATH`

```bash
swift run GitScope
```

## Build And Install From Source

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
