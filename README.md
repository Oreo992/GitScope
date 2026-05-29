# GitScope

GitScope is a native macOS SwiftUI app for visualizing local Git branches, commit topology, and worktrees.

The current version focuses on local inspection: saved repositories, Git scanning, commit graph rendering, and branch and worktree badges in the macOS app.

## Requirements

- macOS 14 or newer
- Swift 6
- Git CLI available on `PATH`

## Run

```bash
swift run GitScope
```

## Test

```bash
swift test
swift build
```

## Fixture Repo

Create a disposable repository with a root commit, feature branch, merge commit, dirty worktree, and detached worktree:

```bash
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

Then add `/tmp/gitscope-fixtures/repo` in the app.

The script removes and recreates the fixture root on each run, so do not point it at a directory with data you want to keep.

## Manual Verification

See [docs/manual-test.md](docs/manual-test.md) for a focused smoke-test checklist.
