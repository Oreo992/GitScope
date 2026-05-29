# Git Worktree Graph Mac App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS SwiftUI app that visualizes local Git branches, commit topology, and worktrees as a graph-first Liquid Glass interface with safe worktree operations.

**Architecture:** Use a Swift Package with three targets: `GitScopeCore` for Git execution, parsing, scanning, graph layout, and worktree operations; `GitScopeUI` for SwiftUI views and glass components; `GitScopeApp` for the macOS executable shell and app state wiring. Keep Git parsing and graph layout fully testable without launching the UI.

**Tech Stack:** Swift 6, Swift Package Manager, SwiftUI, AppKit interop, XCTest, local `git` CLI, native Liquid Glass APIs when available with material fallback.

---

## Scope Check

This is one cohesive MVP: a local macOS Git worktree graph viewer. It has several components, but they all support one testable product slice: add a repository, scan Git state, render the branch/worktree graph, inspect details, and run safe worktree operations.

## File Structure

- `Package.swift`: Swift package manifest with app, UI, core, and test targets.
- `Sources/GitScopeApp/GitScopeApp.swift`: macOS app entry point.
- `Sources/GitScopeApp/AppRootView.swift`: wires repository store, scanner, and UI shell.
- `Sources/GitScopeCore/Models/GitModels.swift`: repository, worktree, branch, commit, and graph model types.
- `Sources/GitScopeCore/Git/GitCommandRunner.swift`: protocol and shell-backed command runner.
- `Sources/GitScopeCore/Git/GitParser.swift`: parsers for stable Git command output.
- `Sources/GitScopeCore/Git/RepositoryScanner.swift`: orchestrates Git commands into a `RepositorySnapshot`.
- `Sources/GitScopeCore/Git/WorktreeOperator.swift`: safe create/remove/open/reveal/copy operation layer.
- `Sources/GitScopeCore/Graph/GraphLayoutEngine.swift`: converts commits, refs, and worktrees into renderable graph rows and edges.
- `Sources/GitScopeCore/Persistence/RepositoryStore.swift`: saves local repository records to Application Support.
- `Sources/GitScopeUI/Components/GlassPanel.swift`: Liquid Glass wrapper with fallback.
- `Sources/GitScopeUI/Components/StatusBadge.swift`: reusable branch/worktree/status badge.
- `Sources/GitScopeUI/Views/AppShellView.swift`: three-column app layout.
- `Sources/GitScopeUI/Views/RepositorySidebarView.swift`: saved repo list and filters.
- `Sources/GitScopeUI/Views/CommitGraphView.swift`: visual commit graph.
- `Sources/GitScopeUI/Views/WorktreesVisualView.swift`: visual worktree overview tab.
- `Sources/GitScopeUI/Views/DetailPanelView.swift`: selected item details and safe actions.
- `Tests/GitScopeCoreTests/GitParserTests.swift`: parser tests.
- `Tests/GitScopeCoreTests/GitCommandRunnerTests.swift`: runner tests using a fake process executor.
- `Tests/GitScopeCoreTests/RepositoryScannerTests.swift`: scanner orchestration tests.
- `Tests/GitScopeCoreTests/GraphLayoutEngineTests.swift`: topology and badge placement tests.
- `Tests/GitScopeCoreTests/WorktreeOperatorTests.swift`: safety boundary tests.
- `scripts/create-fixtures.sh`: creates local fixture repositories for manual and integration checks.

## Task 1: Scaffold Swift Package and App Shell

**Files:**
- Create: `Package.swift`
- Create: `Sources/GitScopeApp/GitScopeApp.swift`
- Create: `Sources/GitScopeApp/AppRootView.swift`
- Create: `Sources/GitScopeUI/Views/AppShellView.swift`
- Create: `Sources/GitScopeUI/Components/GlassPanel.swift`

- [ ] **Step 1: Create package manifest**

Write `Package.swift`:

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GitScope",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "GitScope", targets: ["GitScopeApp"]),
        .library(name: "GitScopeCore", targets: ["GitScopeCore"]),
        .library(name: "GitScopeUI", targets: ["GitScopeUI"])
    ],
    targets: [
        .executableTarget(
            name: "GitScopeApp",
            dependencies: ["GitScopeCore", "GitScopeUI"]
        ),
        .target(
            name: "GitScopeUI",
            dependencies: ["GitScopeCore"]
        ),
        .target(
            name: "GitScopeCore"
        ),
        .testTarget(
            name: "GitScopeCoreTests",
            dependencies: ["GitScopeCore"]
        )
    ]
)
```

- [ ] **Step 2: Create app entry point**

Write `Sources/GitScopeApp/GitScopeApp.swift`:

```swift
import SwiftUI

@main
struct GitScopeApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
                .frame(minWidth: 1120, minHeight: 720)
        }
        .windowStyle(.titleBar)
    }
}
```

- [ ] **Step 3: Create temporary app root**

Write `Sources/GitScopeApp/AppRootView.swift`:

```swift
import GitScopeUI
import SwiftUI

struct AppRootView: View {
    var body: some View {
        AppShellView()
    }
}
```

- [ ] **Step 4: Create first three-column shell**

Write `Sources/GitScopeUI/Views/AppShellView.swift`:

```swift
import SwiftUI

public struct AppShellView: View {
    public init() {}

    public var body: some View {
        HStack(spacing: 12) {
            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Repositories")
                        .font(.headline)
                    Text("Add a local Git repository to begin.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(14)
            }
            .frame(width: 240)

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Commit Graph")
                        .font(.headline)
                    Text("The graph-first view will render branches, commits, refs, and worktrees here.")
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Details")
                        .font(.headline)
                    Text("Select a branch, commit, or worktree.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(14)
            }
            .frame(width: 300)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.13),
                    Color(red: 0.08, green: 0.12, blue: 0.20),
                    Color(red: 0.03, green: 0.05, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}
```

- [ ] **Step 5: Add Liquid Glass wrapper with fallback**

Write `Sources/GitScopeUI/Components/GlassPanel.swift`:

```swift
import SwiftUI

public struct GlassPanel<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .background(panelBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 24, x: 0, y: 18)
    }

    @ViewBuilder
    private var panelBackground: some View {
        if #available(macOS 26.0, *) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
        } else {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
        }
    }
}
```

- [ ] **Step 6: Run package tests**

Run:

```bash
swift test
```

Expected: `Build complete!` followed by zero test failures.

- [ ] **Step 7: Commit scaffold**

```bash
git add Package.swift Sources/GitScopeApp Sources/GitScopeUI
git commit -m "feat: scaffold native mac app shell"
```

## Task 2: Define Core Models

**Files:**
- Create: `Sources/GitScopeCore/Models/GitModels.swift`
- Create: `Tests/GitScopeCoreTests/GitModelTests.swift`

- [ ] **Step 1: Write model construction test**

Write `Tests/GitScopeCoreTests/GitModelTests.swift`:

```swift
import GitScopeCore
import XCTest

final class GitModelTests: XCTestCase {
    func testWorktreeBadgeStateDistinguishesDirtyLockedAndDetached() {
        let worktree = GitWorktree(
            id: "wt-1",
            path: "/repo-wt",
            headSHA: "abc123",
            branchName: "feature/demo",
            isBare: false,
            isDetached: true,
            isLocked: true,
            lockReason: "manual lock",
            dirtyCount: 3,
            aheadCount: 2,
            behindCount: 1,
            statusSummary: "3 changed"
        )

        XCTAssertEqual(worktree.badgeLabel, "WT feature/demo · dirty 3 · locked · detached")
        XCTAssertTrue(worktree.needsAttention)
    }
}
```

- [ ] **Step 2: Run test and verify it fails**

Run:

```bash
swift test --filter GitModelTests
```

Expected: FAIL because `GitScopeCore` models are not defined.

- [ ] **Step 3: Implement models**

Write `Sources/GitScopeCore/Models/GitModels.swift`:

```swift
import Foundation

public struct RepositoryRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var displayName: String
    public var rootPath: String
    public var defaultBranch: String?
    public var lastScannedAt: Date?
    public var lastError: String?

    public init(
        id: UUID = UUID(),
        displayName: String,
        rootPath: String,
        defaultBranch: String? = nil,
        lastScannedAt: Date? = nil,
        lastError: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.rootPath = rootPath
        self.defaultBranch = defaultBranch
        self.lastScannedAt = lastScannedAt
        self.lastError = lastError
    }
}

public struct RepositorySnapshot: Equatable, Sendable {
    public var record: RepositoryRecord
    public var worktrees: [GitWorktree]
    public var commits: [CommitNode]
    public var branches: [BranchStatus]

    public init(
        record: RepositoryRecord,
        worktrees: [GitWorktree],
        commits: [CommitNode],
        branches: [BranchStatus]
    ) {
        self.record = record
        self.worktrees = worktrees
        self.commits = commits
        self.branches = branches
    }
}

public struct GitWorktree: Equatable, Identifiable, Sendable {
    public var id: String
    public var path: String
    public var headSHA: String
    public var branchName: String?
    public var isBare: Bool
    public var isDetached: Bool
    public var isLocked: Bool
    public var lockReason: String?
    public var dirtyCount: Int
    public var aheadCount: Int
    public var behindCount: Int
    public var statusSummary: String

    public init(
        id: String,
        path: String,
        headSHA: String,
        branchName: String?,
        isBare: Bool,
        isDetached: Bool,
        isLocked: Bool,
        lockReason: String?,
        dirtyCount: Int,
        aheadCount: Int,
        behindCount: Int,
        statusSummary: String
    ) {
        self.id = id
        self.path = path
        self.headSHA = headSHA
        self.branchName = branchName
        self.isBare = isBare
        self.isDetached = isDetached
        self.isLocked = isLocked
        self.lockReason = lockReason
        self.dirtyCount = dirtyCount
        self.aheadCount = aheadCount
        self.behindCount = behindCount
        self.statusSummary = statusSummary
    }

    public var badgeLabel: String {
        var parts = ["WT \(branchName ?? shortSHA(headSHA))"]
        if dirtyCount > 0 { parts.append("dirty \(dirtyCount)") }
        if isLocked { parts.append("locked") }
        if isDetached { parts.append("detached") }
        return parts.joined(separator: " · ")
    }

    public var needsAttention: Bool {
        dirtyCount > 0 || isLocked || isDetached || behindCount > 0
    }
}

public struct CommitNode: Equatable, Identifiable, Sendable {
    public var id: String { sha }
    public var sha: String
    public var parentSHAs: [String]
    public var authorName: String
    public var authorEmail: String
    public var authoredDate: Date
    public var subject: String
    public var refs: [GitRef]

    public init(sha: String, parentSHAs: [String], authorName: String, authorEmail: String, authoredDate: Date, subject: String, refs: [GitRef]) {
        self.sha = sha
        self.parentSHAs = parentSHAs
        self.authorName = authorName
        self.authorEmail = authorEmail
        self.authoredDate = authoredDate
        self.subject = subject
        self.refs = refs
    }
}

public struct GitRef: Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case head
        case localBranch
        case remoteBranch
        case tag
        case other
    }

    public var id: String { "\(kind.rawValue):\(name)" }
    public var name: String
    public var kind: Kind

    public init(name: String, kind: Kind) {
        self.name = name
        self.kind = kind
    }
}

public struct BranchStatus: Equatable, Identifiable, Sendable {
    public var id: String { branchName }
    public var branchName: String
    public var localRef: String?
    public var upstreamRef: String?
    public var headSHA: String
    public var aheadCount: Int
    public var behindCount: Int
    public var hasWorktree: Bool
    public var worktreePath: String?
    public var dirtyCount: Int
    public var isCurrent: Bool
    public var isRemoteOnly: Bool
    public var isLocalOnly: Bool

    public init(branchName: String, localRef: String?, upstreamRef: String?, headSHA: String, aheadCount: Int, behindCount: Int, hasWorktree: Bool, worktreePath: String?, dirtyCount: Int, isCurrent: Bool, isRemoteOnly: Bool, isLocalOnly: Bool) {
        self.branchName = branchName
        self.localRef = localRef
        self.upstreamRef = upstreamRef
        self.headSHA = headSHA
        self.aheadCount = aheadCount
        self.behindCount = behindCount
        self.hasWorktree = hasWorktree
        self.worktreePath = worktreePath
        self.dirtyCount = dirtyCount
        self.isCurrent = isCurrent
        self.isRemoteOnly = isRemoteOnly
        self.isLocalOnly = isLocalOnly
    }
}

public func shortSHA(_ sha: String) -> String {
    String(sha.prefix(7))
}
```

- [ ] **Step 4: Run model tests**

Run:

```bash
swift test --filter GitModelTests
```

Expected: PASS.

- [ ] **Step 5: Commit models**

```bash
git add Sources/GitScopeCore/Models Tests/GitScopeCoreTests/GitModelTests.swift
git commit -m "feat: add git domain models"
```

## Task 3: Add Git Command Runner

**Files:**
- Create: `Sources/GitScopeCore/Git/GitCommandRunner.swift`
- Create: `Tests/GitScopeCoreTests/GitCommandRunnerTests.swift`

- [ ] **Step 1: Write command runner tests**

Write `Tests/GitScopeCoreTests/GitCommandRunnerTests.swift`:

```swift
import GitScopeCore
import XCTest

final class GitCommandRunnerTests: XCTestCase {
    func testFakeRunnerReturnsRegisteredOutput() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["status"]): "clean"
        ])

        let output = try await runner.runGit(arguments: ["status"], workingDirectory: "/repo")

        XCTAssertEqual(output, "clean")
    }

    func testFakeRunnerThrowsForMissingCommand() async {
        let runner = FakeGitCommandRunner(outputs: [:])

        do {
            _ = try await runner.runGit(arguments: ["status"], workingDirectory: "/repo")
            XCTFail("Expected missing fake output to throw")
        } catch let error as GitCommandError {
            XCTAssertTrue(error.description.contains("No fake output"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
```

- [ ] **Step 2: Run test and verify it fails**

Run:

```bash
swift test --filter GitCommandRunnerTests
```

Expected: FAIL because `GitCommandRunner` and fake runner are not defined.

- [ ] **Step 3: Implement command runner**

Write `Sources/GitScopeCore/Git/GitCommandRunner.swift`:

```swift
import Foundation

public protocol GitCommandRunning: Sendable {
    func runGit(arguments: [String], workingDirectory: String) async throws -> String
}

public struct GitCommandError: Error, CustomStringConvertible, Equatable, Sendable {
    public var command: String
    public var exitCode: Int32
    public var stderr: String

    public init(command: String, exitCode: Int32, stderr: String) {
        self.command = command
        self.exitCode = exitCode
        self.stderr = stderr
    }

    public var description: String {
        "git \(command) failed with exit code \(exitCode): \(stderr)"
    }
}

public struct ShellGitCommandRunner: GitCommandRunning {
    public init() {}

    public func runGit(arguments: [String], workingDirectory: String) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["git"] + arguments
            process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)

            let stdout = Pipe()
            let stderr = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr

            try process.run()
            process.waitUntilExit()

            let stdoutData = stdout.fileHandleForReading.readDataToEndOfFile()
            let stderrData = stderr.fileHandleForReading.readDataToEndOfFile()
            let stdoutText = String(data: stdoutData, encoding: .utf8) ?? ""
            let stderrText = String(data: stderrData, encoding: .utf8) ?? ""

            guard process.terminationStatus == 0 else {
                throw GitCommandError(
                    command: arguments.joined(separator: " "),
                    exitCode: process.terminationStatus,
                    stderr: stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }

            return stdoutText
        }.value
    }
}

public struct GitCommandKey: Hashable, Sendable {
    public var workingDirectory: String
    public var arguments: [String]

    public init(workingDirectory: String, arguments: [String]) {
        self.workingDirectory = workingDirectory
        self.arguments = arguments
    }
}

public struct FakeGitCommandRunner: GitCommandRunning {
    private let outputs: [GitCommandKey: String]

    public init(outputs: [GitCommandKey: String]) {
        self.outputs = outputs
    }

    public func runGit(arguments: [String], workingDirectory: String) async throws -> String {
        let key = GitCommandKey(workingDirectory: workingDirectory, arguments: arguments)
        if let output = outputs[key] {
            return output
        }
        throw GitCommandError(
            command: arguments.joined(separator: " "),
            exitCode: 127,
            stderr: "No fake output for \(workingDirectory) \(arguments.joined(separator: " "))"
        )
    }
}
```

- [ ] **Step 4: Run command runner tests**

Run:

```bash
swift test --filter GitCommandRunnerTests
```

Expected: PASS.

- [ ] **Step 5: Commit command runner**

```bash
git add Sources/GitScopeCore/Git/GitCommandRunner.swift Tests/GitScopeCoreTests/GitCommandRunnerTests.swift
git commit -m "feat: add git command runner"
```

## Task 4: Implement Git Parsers

**Files:**
- Create: `Sources/GitScopeCore/Git/GitParser.swift`
- Create: `Tests/GitScopeCoreTests/GitParserTests.swift`

- [ ] **Step 1: Write parser tests**

Write `Tests/GitScopeCoreTests/GitParserTests.swift`:

```swift
import GitScopeCore
import XCTest

final class GitParserTests: XCTestCase {
    func testParseWorktreePorcelain() throws {
        let output = """
        worktree /repo
        HEAD abc123
        branch refs/heads/main

        worktree /repo-feature
        HEAD def456
        branch refs/heads/feature/demo
        locked manual lock

        worktree /repo-detached
        HEAD 987abc
        detached

        """

        let worktrees = try GitParser.parseWorktrees(output)

        XCTAssertEqual(worktrees.count, 3)
        XCTAssertEqual(worktrees[0].path, "/repo")
        XCTAssertEqual(worktrees[0].branchName, "main")
        XCTAssertEqual(worktrees[1].branchName, "feature/demo")
        XCTAssertTrue(worktrees[1].isLocked)
        XCTAssertEqual(worktrees[1].lockReason, "manual lock")
        XCTAssertTrue(worktrees[2].isDetached)
        XCTAssertNil(worktrees[2].branchName)
    }

    func testParseStatusPorcelainV2BranchAndDirtyCount() throws {
        let output = """
        # branch.oid abc123
        # branch.head feature/demo
        # branch.upstream origin/feature/demo
        # branch.ab +2 -1
        1 .M N... 100644 100644 100644 aaa bbb file.swift
        ? new-file.txt
        """

        let status = try GitParser.parseStatus(output)

        XCTAssertEqual(status.branchName, "feature/demo")
        XCTAssertEqual(status.upstream, "origin/feature/demo")
        XCTAssertEqual(status.aheadCount, 2)
        XCTAssertEqual(status.behindCount, 1)
        XCTAssertEqual(status.dirtyCount, 2)
    }

    func testParseStableLogRows() throws {
        let output = """
        abc123\\u{1f}def456 ghi789\\u{1f}Jane\\u{1f}jane@example.com\\u{1f}1760000000\\u{1f}refs/heads/main, refs/remotes/origin/main\\u{1f}Merge branch feature
        def456\\u{1f}\\u{1f}Oreo\\u{1f}oreo@example.com\\u{1f}1759999900\\u{1f}refs/heads/feature/demo\\u{1f}feat: demo
        """

        let commits = try GitParser.parseCommits(output)

        XCTAssertEqual(commits.count, 2)
        XCTAssertEqual(commits[0].sha, "abc123")
        XCTAssertEqual(commits[0].parentSHAs, ["def456", "ghi789"])
        XCTAssertEqual(commits[0].refs.map(\\.name), ["main", "origin/main"])
        XCTAssertEqual(commits[1].refs.first?.kind, .localBranch)
    }
}
```

- [ ] **Step 2: Run parser tests and verify failure**

Run:

```bash
swift test --filter GitParserTests
```

Expected: FAIL because `GitParser` is not defined.

- [ ] **Step 3: Implement parser**

Write `Sources/GitScopeCore/Git/GitParser.swift`:

```swift
import Foundation

public struct GitStatusSummary: Equatable, Sendable {
    public var branchName: String?
    public var upstream: String?
    public var aheadCount: Int
    public var behindCount: Int
    public var dirtyCount: Int
}

public enum GitParseError: Error, CustomStringConvertible, Equatable {
    case malformedWorktree(String)
    case malformedCommit(String)

    public var description: String {
        switch self {
        case .malformedWorktree(let text): "Malformed worktree block: \(text)"
        case .malformedCommit(let text): "Malformed commit row: \(text)"
        }
    }
}

public enum GitParser {
    public static let fieldSeparator = "\u{1f}"

    public static func parseWorktrees(_ output: String) throws -> [GitWorktree] {
        output
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { block in
                let lines = block.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
                guard let pathLine = lines.first(where: { $0.hasPrefix("worktree ") }) else {
                    throw GitParseError.malformedWorktree(block)
                }

                let path = String(pathLine.dropFirst("worktree ".count))
                let head = lines.first(where: { $0.hasPrefix("HEAD ") }).map { String($0.dropFirst("HEAD ".count)) } ?? ""
                let branch = lines.first(where: { $0.hasPrefix("branch ") }).map { normalizeRef(String($0.dropFirst("branch ".count))) }
                let isBare = lines.contains("bare")
                let isDetached = lines.contains("detached") || branch == nil
                let lockedLine = lines.first(where: { $0.hasPrefix("locked") })
                let lockReason = lockedLine.flatMap { line -> String? in
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    return trimmed == "locked" ? nil : String(trimmed.dropFirst("locked ".count))
                }

                return GitWorktree(
                    id: path,
                    path: path,
                    headSHA: head,
                    branchName: branch,
                    isBare: isBare,
                    isDetached: isDetached,
                    isLocked: lockedLine != nil,
                    lockReason: lockReason,
                    dirtyCount: 0,
                    aheadCount: 0,
                    behindCount: 0,
                    statusSummary: "Not scanned"
                )
            }
    }

    public static func parseStatus(_ output: String) throws -> GitStatusSummary {
        var branchName: String?
        var upstream: String?
        var ahead = 0
        var behind = 0
        var dirty = 0

        for line in output.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            if line.hasPrefix("# branch.head ") {
                let value = String(line.dropFirst("# branch.head ".count))
                branchName = value == "(detached)" ? nil : value
            } else if line.hasPrefix("# branch.upstream ") {
                upstream = String(line.dropFirst("# branch.upstream ".count))
            } else if line.hasPrefix("# branch.ab ") {
                let parts = line.dropFirst("# branch.ab ".count).split(separator: " ")
                for part in parts {
                    if part.hasPrefix("+") { ahead = Int(part.dropFirst()) ?? 0 }
                    if part.hasPrefix("-") { behind = Int(part.dropFirst()) ?? 0 }
                }
            } else if line.hasPrefix("1 ") || line.hasPrefix("2 ") || line.hasPrefix("u ") || line.hasPrefix("? ") || line.hasPrefix("! ") {
                if !line.hasPrefix("! ") {
                    dirty += 1
                }
            }
        }

        return GitStatusSummary(
            branchName: branchName,
            upstream: upstream,
            aheadCount: ahead,
            behindCount: behind,
            dirtyCount: dirty
        )
    }

    public static func parseCommits(_ output: String) throws -> [CommitNode] {
        try output
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
            .map { row in
                let fields = row.components(separatedBy: fieldSeparator)
                guard fields.count == 7 else {
                    throw GitParseError.malformedCommit(row)
                }

                let sha = fields[0]
                let parents = fields[1].split(separator: " ").map(String.init)
                let authorName = fields[2]
                let authorEmail = fields[3]
                let seconds = TimeInterval(fields[4]) ?? 0
                let refs = parseRefs(fields[5])
                let subject = fields[6]

                return CommitNode(
                    sha: sha,
                    parentSHAs: parents,
                    authorName: authorName,
                    authorEmail: authorEmail,
                    authoredDate: Date(timeIntervalSince1970: seconds),
                    subject: subject,
                    refs: refs
                )
            }
    }

    public static func parseRefs(_ text: String) -> [GitRef] {
        text.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { raw in
                if raw == "HEAD" {
                    return GitRef(name: "HEAD", kind: .head)
                }
                if raw.hasPrefix("refs/heads/") {
                    return GitRef(name: normalizeRef(raw), kind: .localBranch)
                }
                if raw.hasPrefix("refs/remotes/") {
                    return GitRef(name: normalizeRef(raw), kind: .remoteBranch)
                }
                if raw.hasPrefix("refs/tags/") {
                    return GitRef(name: normalizeRef(raw), kind: .tag)
                }
                return GitRef(name: raw, kind: .other)
            }
    }

    public static func normalizeRef(_ ref: String) -> String {
        ref
            .replacingOccurrences(of: "refs/heads/", with: "")
            .replacingOccurrences(of: "refs/remotes/", with: "")
            .replacingOccurrences(of: "refs/tags/", with: "")
    }
}
```

- [ ] **Step 4: Run parser tests**

Run:

```bash
swift test --filter GitParserTests
```

Expected: PASS.

- [ ] **Step 5: Commit parser**

```bash
git add Sources/GitScopeCore/Git/GitParser.swift Tests/GitScopeCoreTests/GitParserTests.swift
git commit -m "feat: parse git worktree status and log output"
```

## Task 5: Build Repository Scanner

**Files:**
- Create: `Sources/GitScopeCore/Git/RepositoryScanner.swift`
- Create: `Tests/GitScopeCoreTests/RepositoryScannerTests.swift`

- [ ] **Step 1: Write scanner orchestration test**

Write `Tests/GitScopeCoreTests/RepositoryScannerTests.swift`:

```swift
import GitScopeCore
import XCTest

final class RepositoryScannerTests: XCTestCase {
    func testScanCombinesWorktreesStatusesAndCommits() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["rev-parse", "--show-toplevel"]): "/repo\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "list", "--porcelain"]): """
            worktree /repo
            HEAD abc123
            branch refs/heads/main

            worktree /repo-feature
            HEAD def456
            branch refs/heads/feature/demo

            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.logArguments): """
            abc123\\u{1f}def456\\u{1f}Jane\\u{1f}jane@example.com\\u{1f}1760000000\\u{1f}refs/heads/main, refs/remotes/origin/main\\u{1f}main commit
            def456\\u{1f}\\u{1f}Oreo\\u{1f}oreo@example.com\\u{1f}1759999900\\u{1f}refs/heads/feature/demo\\u{1f}feature commit
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid abc123
            # branch.head main
            # branch.upstream origin/main
            # branch.ab +0 -0
            """,
            GitCommandKey(workingDirectory: "/repo-feature", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid def456
            # branch.head feature/demo
            # branch.upstream origin/feature/demo
            # branch.ab +2 -1
            ? changed.txt
            """
        ])

        let scanner = RepositoryScanner(runner: runner)
        let snapshot = try await scanner.scan(path: "/repo")

        XCTAssertEqual(snapshot.record.rootPath, "/repo")
        XCTAssertEqual(snapshot.worktrees.count, 2)
        XCTAssertEqual(snapshot.worktrees[1].dirtyCount, 1)
        XCTAssertEqual(snapshot.worktrees[1].aheadCount, 2)
        XCTAssertEqual(snapshot.commits.count, 2)
        XCTAssertTrue(snapshot.branches.contains { $0.branchName == "feature/demo" && $0.hasWorktree })
    }
}
```

- [ ] **Step 2: Run scanner test and verify failure**

Run:

```bash
swift test --filter RepositoryScannerTests
```

Expected: FAIL because `RepositoryScanner` is not defined.

- [ ] **Step 3: Implement scanner**

Write `Sources/GitScopeCore/Git/RepositoryScanner.swift`:

```swift
import Foundation

public struct RepositoryScanner: Sendable {
    public static let logArguments = [
        "log",
        "--all",
        "--date-order",
        "--parents",
        "--decorate=full",
        "--format=%H%x1f%P%x1f%an%x1f%ae%x1f%at%x1f%D%x1f%s"
    ]

    private let runner: GitCommandRunning

    public init(runner: GitCommandRunning) {
        self.runner = runner
    }

    public func scan(path: String) async throws -> RepositorySnapshot {
        let root = try await runner
            .runGit(arguments: ["rev-parse", "--show-toplevel"], workingDirectory: path)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var record = RepositoryRecord(
            displayName: URL(fileURLWithPath: root).lastPathComponent,
            rootPath: root,
            lastScannedAt: Date()
        )

        var worktrees = try GitParser.parseWorktrees(
            try await runner.runGit(arguments: ["worktree", "list", "--porcelain"], workingDirectory: root)
        )

        for index in worktrees.indices {
            let status = try GitParser.parseStatus(
                try await runner.runGit(arguments: ["status", "--porcelain=v2", "--branch"], workingDirectory: worktrees[index].path)
            )
            worktrees[index].dirtyCount = status.dirtyCount
            worktrees[index].aheadCount = status.aheadCount
            worktrees[index].behindCount = status.behindCount
            worktrees[index].statusSummary = status.dirtyCount == 0 ? "Clean" : "\(status.dirtyCount) changed"
        }

        let commits = try GitParser.parseCommits(
            try await runner.runGit(arguments: Self.logArguments, workingDirectory: root)
        )

        let branches = buildBranchStatuses(commits: commits, worktrees: worktrees)
        record.defaultBranch = branches.first(where: { $0.branchName == "main" })?.branchName
            ?? branches.first(where: { $0.branchName == "master" })?.branchName

        return RepositorySnapshot(record: record, worktrees: worktrees, commits: commits, branches: branches)
    }

    private func buildBranchStatuses(commits: [CommitNode], worktrees: [GitWorktree]) -> [BranchStatus] {
        let worktreeByBranch = Dictionary(uniqueKeysWithValues: worktrees.compactMap { worktree -> (String, GitWorktree)? in
            guard let branch = worktree.branchName else { return nil }
            return (branch, worktree)
        })

        let localRefs = commits.flatMap { commit in
            commit.refs.compactMap { ref -> (String, CommitNode)? in
                ref.kind == .localBranch ? (ref.name, commit) : nil
            }
        }

        return localRefs.map { branchName, commit in
            let worktree = worktreeByBranch[branchName]
            let upstream = commit.refs.first(where: { $0.kind == .remoteBranch })?.name
            return BranchStatus(
                branchName: branchName,
                localRef: "refs/heads/\(branchName)",
                upstreamRef: upstream,
                headSHA: commit.sha,
                aheadCount: worktree?.aheadCount ?? 0,
                behindCount: worktree?.behindCount ?? 0,
                hasWorktree: worktree != nil,
                worktreePath: worktree?.path,
                dirtyCount: worktree?.dirtyCount ?? 0,
                isCurrent: false,
                isRemoteOnly: false,
                isLocalOnly: upstream == nil
            )
        }
        .sorted { $0.branchName.localizedStandardCompare($1.branchName) == .orderedAscending }
    }
}
```

- [ ] **Step 4: Run scanner tests**

Run:

```bash
swift test --filter RepositoryScannerTests
```

Expected: PASS.

- [ ] **Step 5: Commit scanner**

```bash
git add Sources/GitScopeCore/Git/RepositoryScanner.swift Tests/GitScopeCoreTests/RepositoryScannerTests.swift
git commit -m "feat: scan repository git state"
```

## Task 6: Implement Graph Layout Engine

**Files:**
- Create: `Sources/GitScopeCore/Graph/GraphLayoutEngine.swift`
- Create: `Tests/GitScopeCoreTests/GraphLayoutEngineTests.swift`

- [ ] **Step 1: Write graph layout test**

Write `Tests/GitScopeCoreTests/GraphLayoutEngineTests.swift`:

```swift
import GitScopeCore
import XCTest

final class GraphLayoutEngineTests: XCTestCase {
    func testLayoutAttachesRefsAndWorktreeBadgesToCommitRows() {
        let date = Date(timeIntervalSince1970: 1)
        let commits = [
            CommitNode(sha: "c3", parentSHAs: ["c2", "c1"], authorName: "A", authorEmail: "a@example.com", authoredDate: date, subject: "merge", refs: [GitRef(name: "main", kind: .localBranch)]),
            CommitNode(sha: "c2", parentSHAs: ["c1"], authorName: "A", authorEmail: "a@example.com", authoredDate: date, subject: "feature", refs: [GitRef(name: "feature/demo", kind: .localBranch)]),
            CommitNode(sha: "c1", parentSHAs: [], authorName: "A", authorEmail: "a@example.com", authoredDate: date, subject: "root", refs: [])
        ]
        let worktree = GitWorktree(id: "wt", path: "/repo-feature", headSHA: "c2", branchName: "feature/demo", isBare: false, isDetached: false, isLocked: false, lockReason: nil, dirtyCount: 2, aheadCount: 1, behindCount: 0, statusSummary: "2 changed")

        let layout = GraphLayoutEngine().layout(commits: commits, worktrees: [worktree])

        XCTAssertEqual(layout.rows.count, 3)
        XCTAssertEqual(layout.rows[1].worktreeBadges.map(\\.label), ["WT feature/demo · dirty 2"])
        XCTAssertTrue(layout.edges.contains { $0.fromSHA == "c3" && $0.toSHA == "c2" })
        XCTAssertTrue(layout.edges.contains { $0.fromSHA == "c3" && $0.toSHA == "c1" })
    }
}
```

- [ ] **Step 2: Run graph test and verify failure**

Run:

```bash
swift test --filter GraphLayoutEngineTests
```

Expected: FAIL because graph layout types are not defined.

- [ ] **Step 3: Implement graph layout**

Write `Sources/GitScopeCore/Graph/GraphLayoutEngine.swift`:

```swift
import Foundation

public struct GraphLayout: Equatable, Sendable {
    public var rows: [GraphRow]
    public var edges: [GraphEdge]
}

public struct GraphRow: Equatable, Identifiable, Sendable {
    public var id: String { commit.sha }
    public var commit: CommitNode
    public var lane: Int
    public var refBadges: [GraphBadge]
    public var worktreeBadges: [GraphBadge]
}

public struct GraphEdge: Equatable, Sendable {
    public var fromSHA: String
    public var toSHA: String
    public var fromLane: Int
    public var toLane: Int
}

public struct GraphBadge: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case head
        case localBranch
        case remoteBranch
        case tag
        case worktree
        case dirtyWorktree
        case lockedWorktree
        case detachedWorktree
    }

    public var id: String { "\(kind.rawValue):\(label)" }
    public var label: String
    public var kind: Kind
}

public struct GraphLayoutEngine: Sendable {
    public init() {}

    public func layout(commits: [CommitNode], worktrees: [GitWorktree]) -> GraphLayout {
        var laneBySHA: [String: Int] = [:]
        var nextLane = 0

        for commit in commits {
            if laneBySHA[commit.sha] == nil {
                laneBySHA[commit.sha] = nextLane
                nextLane += 1
            }
            let currentLane = laneBySHA[commit.sha] ?? 0
            for parent in commit.parentSHAs {
                if laneBySHA[parent] == nil {
                    laneBySHA[parent] = currentLane
                }
            }
        }

        let worktreesByHead = Dictionary(grouping: worktrees, by: \\.headSHA)

        let rows = commits.map { commit in
            GraphRow(
                commit: commit,
                lane: laneBySHA[commit.sha] ?? 0,
                refBadges: commit.refs.map(Self.badge(for:)),
                worktreeBadges: (worktreesByHead[commit.sha] ?? []).map(Self.badge(for:))
            )
        }

        let edges = commits.flatMap { commit in
            commit.parentSHAs.map { parent in
                GraphEdge(
                    fromSHA: commit.sha,
                    toSHA: parent,
                    fromLane: laneBySHA[commit.sha] ?? 0,
                    toLane: laneBySHA[parent] ?? laneBySHA[commit.sha] ?? 0
                )
            }
        }

        return GraphLayout(rows: rows, edges: edges)
    }

    private static func badge(for ref: GitRef) -> GraphBadge {
        let kind: GraphBadge.Kind = switch ref.kind {
        case .head: .head
        case .localBranch: .localBranch
        case .remoteBranch: .remoteBranch
        case .tag: .tag
        case .other: .localBranch
        }
        return GraphBadge(label: ref.name, kind: kind)
    }

    private static func badge(for worktree: GitWorktree) -> GraphBadge {
        let kind: GraphBadge.Kind = if worktree.isLocked {
            .lockedWorktree
        } else if worktree.isDetached {
            .detachedWorktree
        } else if worktree.dirtyCount > 0 {
            .dirtyWorktree
        } else {
            .worktree
        }
        return GraphBadge(label: worktree.badgeLabel, kind: kind)
    }
}
```

- [ ] **Step 4: Run graph layout tests**

Run:

```bash
swift test --filter GraphLayoutEngineTests
```

Expected: PASS.

- [ ] **Step 5: Commit graph layout**

```bash
git add Sources/GitScopeCore/Graph Tests/GitScopeCoreTests/GraphLayoutEngineTests.swift
git commit -m "feat: compute commit graph layout"
```

## Task 7: Render Graph-First SwiftUI UI

**Files:**
- Create: `Sources/GitScopeUI/Components/StatusBadge.swift`
- Create: `Sources/GitScopeUI/Views/RepositorySidebarView.swift`
- Create: `Sources/GitScopeUI/Views/CommitGraphView.swift`
- Create: `Sources/GitScopeUI/Views/DetailPanelView.swift`
- Create: `Sources/GitScopeUI/Views/WorktreesVisualView.swift`
- Modify: `Sources/GitScopeUI/Views/AppShellView.swift`

- [ ] **Step 1: Add status badge component**

Write `Sources/GitScopeUI/Components/StatusBadge.swift`:

```swift
import GitScopeCore
import SwiftUI

public struct StatusBadge: View {
    private let label: String
    private let tint: Color

    public init(label: String, tint: Color) {
        self.label = label
        self.tint = tint
    }

    public var body: some View {
        Text(label)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(tint.opacity(0.82), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 1))
            .foregroundStyle(.white)
    }
}

public extension StatusBadge {
    init(graphBadge: GraphBadge) {
        let color: Color = switch graphBadge.kind {
        case .head: .blue
        case .localBranch: .blue
        case .remoteBranch: .purple
        case .tag: .green
        case .worktree: .teal
        case .dirtyWorktree: .orange
        case .lockedWorktree: .red
        case .detachedWorktree: .gray
        }
        self.init(label: graphBadge.label, tint: color)
    }
}
```

- [ ] **Step 2: Add commit graph renderer**

Write `Sources/GitScopeUI/Views/CommitGraphView.swift`:

```swift
import GitScopeCore
import SwiftUI

public struct CommitGraphView: View {
    private let layout: GraphLayout
    private let onSelectCommit: (CommitNode) -> Void

    public init(layout: GraphLayout, onSelectCommit: @escaping (CommitNode) -> Void) {
        self.layout = layout
        self.onSelectCommit = onSelectCommit
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(layout.rows) { row in
                    Button {
                        onSelectCommit(row.commit)
                    } label: {
                        HStack(spacing: 10) {
                            graphCell(row: row)
                                .frame(width: 96, height: 34)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.commit.subject)
                                    .lineLimit(1)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.primary)
                                Text(row.commit.authorName)
                                    .lineLimit(1)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 8)

                            badgeStrip(row.refBadges + row.worktreeBadges)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 46)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func graphCell(row: GraphRow) -> some View {
        Canvas { context, size in
            let laneWidth: CGFloat = 16
            let x = CGFloat(row.lane) * laneWidth + 12
            let y = size.height / 2

            var line = Path()
            line.move(to: CGPoint(x: x, y: 0))
            line.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(line, with: .color(.blue.opacity(0.65)), lineWidth: 2)

            let node = Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10))
            context.fill(node, with: .color(row.worktreeBadges.isEmpty ? .blue : .orange))
        }
    }

    private func badgeStrip(_ badges: [GraphBadge]) -> some View {
        HStack(spacing: 6) {
            ForEach(badges.prefix(4)) { badge in
                StatusBadge(graphBadge: badge)
            }
        }
    }
}
```

- [ ] **Step 3: Add sidebar, details, and worktree visual views**

Write `Sources/GitScopeUI/Views/RepositorySidebarView.swift`:

```swift
import GitScopeCore
import SwiftUI

public struct RepositorySidebarView: View {
    private let repositories: [RepositoryRecord]
    private let selectedID: UUID?
    private let onSelect: (RepositoryRecord) -> Void
    private let onAdd: () -> Void

    public init(repositories: [RepositoryRecord], selectedID: UUID?, onSelect: @escaping (RepositoryRecord) -> Void, onAdd: @escaping () -> Void) {
        self.repositories = repositories
        self.selectedID = selectedID
        self.onSelect = onSelect
        self.onAdd = onAdd
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Repositories").font(.headline)
                Spacer()
                Button("+", action: onAdd).buttonStyle(.borderless)
            }
            ForEach(repositories) { repository in
                Button {
                    onSelect(repository)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(repository.displayName).font(.subheadline.weight(.semibold))
                        Text(repository.rootPath).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(selectedID == repository.id ? Color.white.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }
}
```

Write `Sources/GitScopeUI/Views/DetailPanelView.swift`:

```swift
import GitScopeCore
import SwiftUI

public struct DetailPanelView: View {
    private let selectedCommit: CommitNode?

    public init(selectedCommit: CommitNode?) {
        self.selectedCommit = selectedCommit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Details").font(.headline)
            if let commit = selectedCommit {
                Text(commit.subject).font(.title3.weight(.semibold)).lineLimit(3)
                Text(shortSHA(commit.sha)).font(.caption).foregroundStyle(.secondary)
                Text(commit.authorName).font(.subheadline)
                ForEach(commit.refs) { ref in
                    StatusBadge(label: ref.name, tint: ref.kind == .remoteBranch ? .purple : .blue)
                }
            } else {
                Text("Select a commit, branch, or worktree.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
```

Write `Sources/GitScopeUI/Views/WorktreesVisualView.swift`:

```swift
import GitScopeCore
import SwiftUI

public struct WorktreesVisualView: View {
    private let worktrees: [GitWorktree]

    public init(worktrees: [GitWorktree]) {
        self.worktrees = worktrees
    }

    public var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(worktrees) { worktree in
                    GlassPanel {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(worktree.branchName ?? "Detached \(shortSHA(worktree.headSHA))")
                                .font(.headline)
                                .lineLimit(1)
                            Text(worktree.path)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            StatusBadge(label: worktree.statusSummary, tint: worktree.dirtyCount > 0 ? .orange : .green)
                        }
                        .padding(12)
                    }
                }
            }
            .padding(2)
        }
    }
}
```

- [ ] **Step 4: Wire AppShellView to preview data**

Replace `Sources/GitScopeUI/Views/AppShellView.swift` with:

```swift
import GitScopeCore
import SwiftUI

public struct AppShellView: View {
    @State private var selectedCommit: CommitNode?
    @State private var selectedTab = "Graph"

    private let snapshot = DemoData.snapshot
    private var layout: GraphLayout {
        GraphLayoutEngine().layout(commits: snapshot.commits, worktrees: snapshot.worktrees)
    }

    public init() {}

    public var body: some View {
        HStack(spacing: 12) {
            GlassPanel {
                RepositorySidebarView(
                    repositories: [snapshot.record],
                    selectedID: snapshot.record.id,
                    onSelect: { _ in },
                    onAdd: {}
                )
                .padding(14)
            }
            .frame(width: 240)

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("View", selection: $selectedTab) {
                        Text("Graph").tag("Graph")
                        Text("Worktrees").tag("Worktrees")
                    }
                    .pickerStyle(.segmented)
                    if selectedTab == "Graph" {
                        CommitGraphView(layout: layout, onSelectCommit: { selectedCommit = $0 })
                    } else {
                        WorktreesVisualView(worktrees: snapshot.worktrees)
                    }
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassPanel {
                DetailPanelView(selectedCommit: selectedCommit)
                    .padding(14)
            }
            .frame(width: 300)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.13),
                    Color(red: 0.08, green: 0.12, blue: 0.20),
                    Color(red: 0.03, green: 0.05, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

private enum DemoData {
    static let snapshot: RepositorySnapshot = {
        let record = RepositoryRecord(displayName: "AIMidPlatform", rootPath: "/Users/oreo/AIMidPlatform", defaultBranch: "master")
        let date = Date(timeIntervalSince1970: 1760000000)
        let commits = [
            CommitNode(sha: "a1", parentSHAs: ["b2"], authorName: "xujingfeng", authorEmail: "x@example.com", authoredDate: date, subject: "chore: ignore local worktrees", refs: [GitRef(name: "master", kind: .localBranch), GitRef(name: "origin/master", kind: .remoteBranch)]),
            CommitNode(sha: "b2", parentSHAs: ["c3"], authorName: "xujingfeng", authorEmail: "x@example.com", authoredDate: date, subject: "docs: specify yaml agent batch clone flow", refs: []),
            CommitNode(sha: "c3", parentSHAs: [], authorName: "xujingfeng", authorEmail: "x@example.com", authoredDate: date, subject: "fix: 修复死循环", refs: [GitRef(name: "fix/dead-loop", kind: .localBranch)])
        ]
        let worktrees = [
            GitWorktree(id: "wt1", path: "/worktrees/chat-ui", headSHA: "c3", branchName: "fix/dead-loop", isBare: false, isDetached: false, isLocked: false, lockReason: nil, dirtyCount: 4, aheadCount: 2, behindCount: 0, statusSummary: "Dirty 4")
        ]
        return RepositorySnapshot(record: record, worktrees: worktrees, commits: commits, branches: [])
    }()
}
```

- [ ] **Step 5: Build app**

Run:

```bash
swift build
```

Expected: build succeeds.

- [ ] **Step 6: Commit UI**

```bash
git add Sources/GitScopeUI
git commit -m "feat: render graph-first liquid glass ui"
```

## Task 8: Add Safe Worktree Operations

**Files:**
- Create: `Sources/GitScopeCore/Git/WorktreeOperator.swift`
- Create: `Tests/GitScopeCoreTests/WorktreeOperatorTests.swift`

- [ ] **Step 1: Write safety tests**

Write `Tests/GitScopeCoreTests/WorktreeOperatorTests.swift`:

```swift
import GitScopeCore
import XCTest

final class WorktreeOperatorTests: XCTestCase {
    func testRemoveDirtyWorktreeIsRejectedBeforeGitCommand() async {
        let operator = WorktreeOperator(runner: FakeGitCommandRunner(outputs: [:]))
        let worktree = GitWorktree(id: "wt", path: "/repo-wt", headSHA: "abc", branchName: "feature", isBare: false, isDetached: false, isLocked: false, lockReason: nil, dirtyCount: 1, aheadCount: 0, behindCount: 0, statusSummary: "Dirty 1")

        do {
            try await operator.remove(worktree: worktree, repositoryRoot: "/repo")
            XCTFail("Expected dirty worktree removal to be rejected")
        } catch let error as WorktreeOperationError {
            XCTAssertEqual(error, .dirtyWorktree(path: "/repo-wt", dirtyCount: 1))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testCreateWorktreeRunsExpectedGitCommand() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "add", "/repo-feature", "feature/demo"]): ""
        ])
        let operator = WorktreeOperator(runner: runner)

        try await operator.create(repositoryRoot: "/repo", branchName: "feature/demo", path: "/repo-feature")
    }
}
```

- [ ] **Step 2: Run operation tests and verify failure**

Run:

```bash
swift test --filter WorktreeOperatorTests
```

Expected: FAIL because `WorktreeOperator` is not defined.

- [ ] **Step 3: Implement operation layer**

Write `Sources/GitScopeCore/Git/WorktreeOperator.swift`:

```swift
import AppKit
import Foundation

public enum WorktreeOperationError: Error, Equatable, CustomStringConvertible {
    case dirtyWorktree(path: String, dirtyCount: Int)
    case lockedWorktree(path: String, reason: String?)

    public var description: String {
        switch self {
        case .dirtyWorktree(let path, let dirtyCount):
            "Cannot remove dirty worktree at \(path): \(dirtyCount) changed files."
        case .lockedWorktree(let path, let reason):
            "Cannot remove locked worktree at \(path): \(reason ?? "no reason provided")."
        }
    }
}

public struct WorktreeOperator: Sendable {
    private let runner: GitCommandRunning

    public init(runner: GitCommandRunning) {
        self.runner = runner
    }

    public func create(repositoryRoot: String, branchName: String, path: String) async throws {
        _ = try await runner.runGit(
            arguments: ["worktree", "add", path, branchName],
            workingDirectory: repositoryRoot
        )
    }

    public func remove(worktree: GitWorktree, repositoryRoot: String) async throws {
        if worktree.dirtyCount > 0 {
            throw WorktreeOperationError.dirtyWorktree(path: worktree.path, dirtyCount: worktree.dirtyCount)
        }
        if worktree.isLocked {
            throw WorktreeOperationError.lockedWorktree(path: worktree.path, reason: worktree.lockReason)
        }
        _ = try await runner.runGit(
            arguments: ["worktree", "remove", worktree.path],
            workingDirectory: repositoryRoot
        )
    }

    @MainActor
    public func revealInFinder(path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    @MainActor
    public func openPath(_ path: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
}
```

- [ ] **Step 4: Run operation tests**

Run:

```bash
swift test --filter WorktreeOperatorTests
```

Expected: PASS.

- [ ] **Step 5: Commit operations**

```bash
git add Sources/GitScopeCore/Git/WorktreeOperator.swift Tests/GitScopeCoreTests/WorktreeOperatorTests.swift
git commit -m "feat: add safe worktree operations"
```

## Task 9: Add Repository Persistence and Real Scanning UI Wiring

**Files:**
- Create: `Sources/GitScopeCore/Persistence/RepositoryStore.swift`
- Create: `Tests/GitScopeCoreTests/RepositoryStoreTests.swift`
- Modify: `Sources/GitScopeApp/AppRootView.swift`
- Modify: `Sources/GitScopeUI/Views/AppShellView.swift`

- [ ] **Step 1: Write repository store test**

Write `Tests/GitScopeCoreTests/RepositoryStoreTests.swift`:

```swift
import GitScopeCore
import XCTest

final class RepositoryStoreTests: XCTestCase {
    func testSaveAndLoadRepositoryRecords() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = RepositoryStore(directory: directory)
        let record = RepositoryRecord(displayName: "repo", rootPath: "/repo", defaultBranch: "main")

        try store.save([record])
        let loaded = try store.load()

        XCTAssertEqual(loaded, [record])
    }
}
```

- [ ] **Step 2: Run store test and verify failure**

Run:

```bash
swift test --filter RepositoryStoreTests
```

Expected: FAIL because `RepositoryStore` is not defined.

- [ ] **Step 3: Implement repository store**

Write `Sources/GitScopeCore/Persistence/RepositoryStore.swift`:

```swift
import Foundation

public struct RepositoryStore: Sendable {
    private let directory: URL

    public init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            self.directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("GitScope", isDirectory: true)
        }
    }

    private var fileURL: URL {
        directory.appendingPathComponent("repositories.json")
    }

    public func load() throws -> [RepositoryRecord] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode([RepositoryRecord].self, from: data)
    }

    public func save(_ records: [RepositoryRecord]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(records)
        try data.write(to: fileURL, options: [.atomic])
    }
}
```

- [ ] **Step 4: Run store tests**

Run:

```bash
swift test --filter RepositoryStoreTests
```

Expected: PASS.

- [ ] **Step 5: Wire root view with scanner**

Replace `Sources/GitScopeApp/AppRootView.swift` with:

```swift
import GitScopeCore
import GitScopeUI
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var repositories: [RepositoryRecord] = []
    @Published var selectedRepositoryID: UUID?
    @Published var snapshot: RepositorySnapshot?
    @Published var errorMessage: String?

    private let store = RepositoryStore()
    private let scanner = RepositoryScanner(runner: ShellGitCommandRunner())

    init() {
        repositories = (try? store.load()) ?? []
        selectedRepositoryID = repositories.first?.id
    }

    func addRepository(path: String) {
        Task {
            do {
                let snapshot = try await scanner.scan(path: path)
                repositories.removeAll { $0.rootPath == snapshot.record.rootPath }
                repositories.append(snapshot.record)
                selectedRepositoryID = snapshot.record.id
                self.snapshot = snapshot
                try store.save(repositories)
            } catch {
                errorMessage = String(describing: error)
            }
        }
    }

    func refreshSelected() {
        guard let selected = repositories.first(where: { $0.id == selectedRepositoryID }) else { return }
        Task {
            do {
                snapshot = try await scanner.scan(path: selected.rootPath)
                errorMessage = nil
            } catch {
                errorMessage = String(describing: error)
            }
        }
    }
}

struct AppRootView: View {
    @StateObject private var model = AppModel()

    var body: some View {
        AppShellView(
            repositories: model.repositories,
            selectedRepositoryID: model.selectedRepositoryID,
            snapshot: model.snapshot,
            errorMessage: model.errorMessage,
            onSelectRepository: { repository in
                model.selectedRepositoryID = repository.id
                model.refreshSelected()
            },
            onAddRepositoryPath: { path in
                model.addRepository(path: path)
            },
            onRefresh: {
                model.refreshSelected()
            }
        )
    }
}
```

- [ ] **Step 6: Modify AppShellView initializer for real data**

Replace the preview-data based initializer in `Sources/GitScopeUI/Views/AppShellView.swift` with public properties:

```swift
public struct AppShellView: View {
    @State private var selectedCommit: CommitNode?
    @State private var selectedTab = "Graph"

    private let repositories: [RepositoryRecord]
    private let selectedRepositoryID: UUID?
    private let snapshot: RepositorySnapshot?
    private let errorMessage: String?
    private let onSelectRepository: (RepositoryRecord) -> Void
    private let onAddRepositoryPath: (String) -> Void
    private let onRefresh: () -> Void

    private var layout: GraphLayout {
        GraphLayoutEngine().layout(commits: snapshot?.commits ?? [], worktrees: snapshot?.worktrees ?? [])
    }

    public init(
        repositories: [RepositoryRecord],
        selectedRepositoryID: UUID?,
        snapshot: RepositorySnapshot?,
        errorMessage: String?,
        onSelectRepository: @escaping (RepositoryRecord) -> Void,
        onAddRepositoryPath: @escaping (String) -> Void,
        onRefresh: @escaping () -> Void
    ) {
        self.repositories = repositories
        self.selectedRepositoryID = selectedRepositoryID
        self.snapshot = snapshot
        self.errorMessage = errorMessage
        self.onSelectRepository = onSelectRepository
        self.onAddRepositoryPath = onAddRepositoryPath
        self.onRefresh = onRefresh
    }

    public var body: some View {
        HStack(spacing: 12) {
            GlassPanel {
                RepositorySidebarView(
                    repositories: repositories,
                    selectedID: selectedRepositoryID,
                    onSelect: onSelectRepository,
                    onAdd: { chooseRepository() }
                )
                .padding(14)
            }
            .frame(width: 240)

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Picker("View", selection: $selectedTab) {
                            Text("Graph").tag("Graph")
                            Text("Worktrees").tag("Worktrees")
                        }
                        .pickerStyle(.segmented)
                        Button("Refresh", action: onRefresh)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }

                    if selectedTab == "Graph" {
                        CommitGraphView(layout: layout, onSelectCommit: { selectedCommit = $0 })
                    } else {
                        WorktreesVisualView(worktrees: snapshot?.worktrees ?? [])
                    }
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassPanel {
                DetailPanelView(selectedCommit: selectedCommit)
                    .padding(14)
            }
            .frame(width: 300)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.13),
                    Color(red: 0.08, green: 0.12, blue: 0.20),
                    Color(red: 0.03, green: 0.05, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func chooseRepository() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let path = panel.url?.path {
            onAddRepositoryPath(path)
        }
    }
}
```

Add `import AppKit` at the top of `AppShellView.swift`.

- [ ] **Step 7: Run tests and build**

Run:

```bash
swift test
swift build
```

Expected: both succeed.

- [ ] **Step 8: Commit persistence and real scan wiring**

```bash
git add Sources/GitScopeCore/Persistence Sources/GitScopeApp Sources/GitScopeUI/Views/AppShellView.swift Tests/GitScopeCoreTests/RepositoryStoreTests.swift
git commit -m "feat: persist repositories and scan real git state"
```

## Task 10: Create Fixtures and Final Verification

**Files:**
- Create: `scripts/create-fixtures.sh`
- Create: `docs/manual-test.md`
- Modify: `README.md`

- [ ] **Step 1: Add fixture script**

Write `scripts/create-fixtures.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-/tmp/gitscope-fixtures}"
rm -rf "$ROOT"
mkdir -p "$ROOT"

git init "$ROOT/repo"
cd "$ROOT/repo"
git config user.name "GitScope Fixture"
git config user.email "fixture@example.com"

echo "root" > README.md
git add README.md
git commit -m "chore: root commit"

git checkout -b feature/demo
echo "feature" > feature.txt
git add feature.txt
git commit -m "feat: add demo feature"

git checkout main 2>/dev/null || git checkout master
echo "main" >> README.md
git add README.md
git commit -m "docs: update main readme"

git merge --no-ff feature/demo -m "Merge branch 'feature/demo'"

git worktree add "$ROOT/repo-demo-wt" feature/demo
echo "dirty" > "$ROOT/repo-demo-wt/dirty.txt"

git worktree add --detach "$ROOT/repo-detached-wt" HEAD~1

printf "Fixture repository: %s\\n" "$ROOT/repo"
printf "Dirty worktree: %s\\n" "$ROOT/repo-demo-wt"
printf "Detached worktree: %s\\n" "$ROOT/repo-detached-wt"
```

- [ ] **Step 2: Make script executable and run it**

Run:

```bash
chmod +x scripts/create-fixtures.sh
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

Expected: prints paths for fixture repository, dirty worktree, and detached worktree.

- [ ] **Step 3: Add manual test instructions**

Write `docs/manual-test.md`:

```markdown
# Manual Test

1. Run `scripts/create-fixtures.sh /tmp/gitscope-fixtures`.
2. Run `swift run GitScope`.
3. Add `/tmp/gitscope-fixtures/repo`.
4. Confirm the graph view shows commits, branch badges, and the dirty worktree badge.
5. Switch to Worktrees view.
6. Confirm clean, dirty, and detached worktrees are visually distinct.
7. Select commits in the graph.
8. Confirm the detail panel updates without layout overlap.
9. Press Refresh.
10. Confirm no error is shown for the fixture repository.
```

- [ ] **Step 4: Add README**

Write `README.md`:

````markdown
# GitScope

GitScope is a native macOS SwiftUI app for visualizing local Git branches, commit topology, and worktrees.

The first version is graph-first: it shows commits, branch refs, remote refs, and worktree state in one visual map. It focuses on safe local inspection and lightweight worktree actions.

## Run

```bash
swift run GitScope
```

## Test

```bash
swift test
```

## Fixture Repo

```bash
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

Then add `/tmp/gitscope-fixtures/repo` in the app.
````

- [ ] **Step 5: Run full verification**

Run:

```bash
swift test
swift build
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

Expected: tests pass, build succeeds, fixture script completes.

- [ ] **Step 6: Commit verification docs**

```bash
git add README.md docs/manual-test.md scripts/create-fixtures.sh
git commit -m "test: add fixture repo and manual verification"
```

## Self-Review Checklist

- Spec coverage:
  - Native macOS SwiftUI app: Task 1.
  - Multiple saved repositories: Task 9.
  - Git command execution and parsing: Tasks 3-5.
  - Graph-first visualization: Tasks 6-7.
  - Worktree visible directly on graph: Tasks 6-7.
  - Liquid Glass-heavy visual style with fallback: Tasks 1 and 7.
  - Safe worktree operations: Task 8.
  - Fixture and verification strategy: Task 10.

- Placeholder scan:
  - The plan must not contain unresolved placeholder markers.
  - Each implementation task has exact files, code, commands, expected results, and commit message.

- Type consistency:
  - `GitWorktree`, `CommitNode`, `BranchStatus`, `GraphLayout`, `GraphRow`, `GraphBadge`, and `RepositorySnapshot` are defined before UI uses them.
  - Parser, scanner, graph layout, and UI names match across tasks.
  - Worktree operation errors are tested before UI wiring uses the operation layer.

## Execution Handoff

Plan complete and saved to `docs/superpowers/plans/2026-05-29-git-worktree-graph-mac.md`.

Two execution options:

1. Subagent-Driven (recommended): dispatch a fresh subagent per task and review between tasks.
2. Inline Execution: execute tasks in this session using executing-plans with checkpoints.
