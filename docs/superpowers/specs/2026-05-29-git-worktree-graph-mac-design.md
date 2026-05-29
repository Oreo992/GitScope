# Git Worktree Graph Mac App Design

## Summary

Build a native macOS app for visualizing Git repositories with many branches and worktrees. The product should feel like a lightweight, modern Git topology map, not a full Git client. The core experience is a graph-first view that shows commit topology, branch labels, remote refs, and worktree state in one visual surface.

The first version prioritizes clarity, speed, and safe lightweight operations. It must make multi-worktree, multi-branch repos understandable without asking the user to read command-line output.

## Goals

- Provide a native macOS app for inspecting local Git repositories.
- Support multiple saved repositories.
- Make commit graph, branches, remote refs, and worktrees visually obvious.
- Show where each worktree lives, whether it is dirty, and how it relates to local and remote branches.
- Use a modern Liquid Glass-heavy visual language while preserving graph readability.
- Keep operations safe: open, reveal, copy, create worktree, and remove clean worktree only.

## Non-Goals

- Do not build a full Git client in the first version.
- Do not implement push, pull, merge, rebase, reset, stash, or branch deletion.
- Do not require GitHub login or GitHub API access.
- Do not scan the whole disk for repositories.
- Do not use Vue, Tauri, or Electron for the app shell.

## Product Shape

The app is a SwiftUI native macOS application.

The main window has three regions:

1. Repository sidebar
   - Saved local repositories.
   - Add repository.
   - Remove repository record.
   - Dirty / active / error indicators.
   - Quick filters for dirty worktrees, remote branches, no-worktree branches, and ahead/behind branches.

2. Graph-first main canvas
   - The default view is a scrollable commit graph.
   - Each commit row contains graph lanes, merge/fork lines, commit subject, author/time metadata, and ref badges.
   - Branches, remote refs, tags, HEAD, and worktree bindings are visible as badges on the graph.
   - Worktrees must be visible directly in the graph, not only in a separate panel.
   - Selecting a worktree highlights its branch lane, HEAD commit, tracking remote ref, and ahead/behind range where available.

3. Detail and action panel
   - Shows selected commit, branch, or worktree details.
   - Displays path, HEAD commit, dirty count, ahead/behind, remote tracking branch, detached/locked state, and recent commit data.
   - Provides safe contextual operations.

The app also includes a Worktrees auxiliary view. This view is not the primary experience; it provides a compact visual overview of all worktrees using glass tiles, branch badges, dirty counts, ahead/behind indicators, paths, and actions.

## Visual Design

The visual language should use Liquid Glass prominently but not at the expense of graph legibility.

Glass surfaces:

- Repository sidebar.
- Detail panel.
- Floating toolbar.
- Filter chips.
- Branch/worktree status badges.
- Contextual action buttons.
- Selected row highlight.

Graph readability rules:

- Commit graph lanes and commit nodes remain high contrast.
- Commit text must stay readable in dense histories.
- Worktree badges should be obvious and color-coded by state.
- Dirty, locked, detached, remote-only, local-only, and no-worktree states must be visually distinct.
- Avoid turning every commit row into a heavy card; the graph should remain scannable.

SwiftUI implementation should prefer native glass APIs when available, with material-based fallbacks for older macOS versions.

## Data Model

### Repository

Represents a saved local repository.

Fields:

- id
- displayName
- rootPath
- defaultBranch
- lastScannedAt
- lastError
- worktrees
- branches
- commits

### Worktree

Derived from `git worktree list --porcelain`.

Fields:

- id
- path
- headSHA
- branchName
- isBare
- isDetached
- isLocked
- lockReason
- dirtyCount
- aheadCount
- behindCount
- statusSummary

### CommitNode

Derived from `git log --all --date-order --parents --decorate=full`.

Fields:

- sha
- parentSHAs
- authorName
- authorEmail
- authoredDate
- subject
- refs
- associatedBranches
- associatedWorktrees

### BranchStatus

Aggregates branch-level state.

Fields:

- branchName
- localRef
- upstreamRef
- headSHA
- aheadCount
- behindCount
- hasWorktree
- worktreePath
- dirtyCount
- isCurrent
- isRemoteOnly
- isLocalOnly

### GraphLayout

Represents computed visual topology.

Fields:

- rows
- lanes
- edges
- refBadges
- worktreeBadges
- selectedHighlight

## Git Data Sources

The app uses the local `git` executable through a small command runner.

Commands:

- `git -C <repo> rev-parse --show-toplevel`
- `git -C <repo> worktree list --porcelain`
- `git -C <repo> log --all --date-order --parents --decorate=full --format=<stable-format>`
- `git -C <worktree> status --porcelain=v2 --branch`
- `git -C <repo> branch --format=<stable-format>`

Parsing should use stable machine-oriented formats where possible. The app should avoid parsing human-oriented `git log --graph` output because the graph needs to be computed and rendered by the app.

## Graph Layout

The app computes lanes from commit parent relationships rather than relying on Git's ASCII graph.

First-version expectations:

- Assign each visible commit row to a lane.
- Preserve branch continuity where possible.
- Draw merge and fork edges clearly.
- Attach ref badges to their target commits.
- Attach worktree badges to the branch or detached commit where the worktree currently points.
- Keep dense histories scrollable and readable.

The first implementation does not need to match GitUp-level graph performance. It should handle common repositories and include a performance fixture around 500-1000 commits.

## Safe Operations

Allowed first-version operations:

- Open worktree in default system file handler.
- Open Terminal at worktree path.
- Reveal worktree in Finder.
- Copy repository or worktree path.
- Create worktree for a selected branch.
- Remove a clean, unlocked worktree.
- Refresh repository status.

Safety constraints:

- Removing a dirty worktree is disabled.
- Removing a locked worktree is disabled.
- Remove worktree requires confirmation.
- Create worktree shows the target path and allows editing before execution.
- No automatic fetch, pull, push, merge, rebase, reset, or stash.

`Fetch` can be considered after the base MVP, but it must remain explicit and user-triggered.

## Error Handling

Errors should be direct and actionable.

Cases:

- Git executable missing: tell the user to install Git or Xcode Command Line Tools.
- Selected path is not a Git repository: attempt upward discovery, then show a clear error.
- Repository scan fails: mark the repo in the sidebar and show the short Git error.
- Dirty worktree: show changed file count and disable destructive actions.
- Locked worktree: show locked state and lock reason when available.
- Detached HEAD: show detached status and bind the worktree to its commit.
- Missing upstream: show local-only state.
- Remote-only branch: show remote-only state and offer create worktree only when safe.

## Testing Strategy

Automated fixture repositories should cover:

- Single-branch clean repository.
- Multiple local branches.
- Local branches with upstream tracking.
- Multiple worktrees: clean, dirty, locked, detached.
- Merge history with forks and merge commits.
- Ahead/behind states.
- A larger 500-1000 commit history for graph scrolling and layout checks.

Test layers:

- `GitCommandRunner` unit tests for execution, timeouts, and errors.
- `GitParser` unit tests for worktree, status, branch, and log parsing.
- `GraphLayoutEngine` unit tests for lane assignment, edge generation, badge placement, and selected path highlighting.
- SwiftUI smoke or snapshot tests for graph rendering with many branches and worktrees.
- Manual acceptance with a real multi-worktree repository.

## Acceptance Criteria

- A user can add multiple local repositories and switch between them.
- A repo with many branches and worktrees renders as a graph-first visual map.
- Worktree locations and states are visible directly on the graph.
- Dirty, clean, locked, detached, ahead, behind, remote-only, and no-worktree states are visually distinct.
- Selecting a worktree highlights its branch/commit context.
- The user can open, reveal, copy, create, and safely remove clean worktrees.
- The UI uses Liquid Glass surfaces without making commit history hard to read.
- No first-version feature performs risky Git mutations such as merge, rebase, reset, pull, push, or branch deletion.
