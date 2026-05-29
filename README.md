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

## Install as a Mac App

Build and install a signed local app bundle into `~/Applications`:

```bash
scripts/build-app.sh --install --open
```

The script creates `.build/GitScope.app`, signs it ad hoc, copies it to `~/Applications/GitScope.app`, and optionally opens it.

## Test

```bash
swift test
swift build
```

## Fixture Repo

Create a disposable repository with local and remote branch states, upstream tracking, ahead/behind history, a dirty worktree, a detached worktree, and a locked worktree:

```bash
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

Then add `/tmp/gitscope-fixtures/repo` in the app.

The script removes and recreates the fixture root on each run, so do not point it at a directory with data you want to keep.

To include a larger performance fixture, set the commit count explicitly:

```bash
GITSCOPE_PERF_COMMITS=500 scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

You can also use `scripts/create-fixtures.sh /tmp/gitscope-fixtures --perf` to create the default 500-commit performance repository at `/tmp/gitscope-fixtures/repo-perf`.

## Manual Verification

See [docs/manual-test.md](docs/manual-test.md) for a focused smoke-test checklist.
