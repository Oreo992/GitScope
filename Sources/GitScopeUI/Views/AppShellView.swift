import GitScopeCore
import SwiftUI

public struct AppShellView: View {
    @State private var selectedCommit: CommitNode?
    @State private var selectedView = DemoView.graph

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
            .frame(width: 220)

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("View", selection: $selectedView) {
                        ForEach(DemoView.allCases) { view in
                            Text(view.title).tag(view)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    if selectedView == .graph {
                        CommitGraphView(layout: layout) { commit in
                            selectedCommit = commit
                        }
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
            .frame(width: 280)
        }
        .padding(14)
        .frame(minWidth: 1120, minHeight: 680)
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

private enum DemoView: String, CaseIterable, Identifiable {
    case graph
    case worktrees

    var id: String { rawValue }

    var title: String {
        switch self {
        case .graph:
            "Graph"
        case .worktrees:
            "Worktrees"
        }
    }
}

private enum DemoData {
    static let snapshot: RepositorySnapshot = {
        let record = RepositoryRecord(
            displayName: "GitScope",
            rootPath: "/Users/oreo/Documents/Codex/git-scope-demo",
            defaultBranch: "main"
        )
        let baseDate = Date(timeIntervalSince1970: 1_760_000_000)
        let commits = [
            CommitNode(
                sha: "a1f4c8209ee14b7f0a1",
                parentSHAs: ["b2d91844fdcc9a001be"],
                authorName: "xujingfeng",
                authorEmail: "x@example.com",
                authoredDate: baseDate,
                subject: "feat: render graph-first liquid glass ui",
                refs: [
                    GitRef(name: "HEAD", kind: .head),
                    GitRef(name: "main", kind: .localBranch),
                    GitRef(name: "origin/main", kind: .remoteBranch)
                ]
            ),
            CommitNode(
                sha: "b2d91844fdcc9a001be",
                parentSHAs: ["c330aa98ad04218000c", "d4ed02af1744007ee12"],
                authorName: "xujingfeng",
                authorEmail: "x@example.com",
                authoredDate: baseDate.addingTimeInterval(-3_600),
                subject: "docs: specify graph layout handoff",
                refs: [
                    GitRef(name: "refs/notes/review", kind: .other)
                ]
            ),
            CommitNode(
                sha: "c330aa98ad04218000c",
                parentSHAs: ["e5ab7631cc990012333"],
                authorName: "xujingfeng",
                authorEmail: "x@example.com",
                authoredDate: baseDate.addingTimeInterval(-7_200),
                subject: "fix: handle dirty worktree badge state",
                refs: [
                    GitRef(name: "feature/git-worktree-graph-mac", kind: .localBranch)
                ]
            ),
            CommitNode(
                sha: "d4ed02af1744007ee12",
                parentSHAs: ["e5ab7631cc990012333"],
                authorName: "xujingfeng",
                authorEmail: "x@example.com",
                authoredDate: baseDate.addingTimeInterval(-10_800),
                subject: "feat: add sidebar repository model",
                refs: [
                    GitRef(name: "v0.1.0", kind: .tag)
                ]
            ),
            CommitNode(
                sha: "e5ab7631cc990012333",
                parentSHAs: [],
                authorName: "xujingfeng",
                authorEmail: "x@example.com",
                authoredDate: baseDate.addingTimeInterval(-14_400),
                subject: "chore: bootstrap Swift package",
                refs: []
            )
        ]
        let worktrees = [
            GitWorktree(
                id: "wt-main",
                path: "/Users/oreo/Documents/Codex/git-scope-demo",
                headSHA: "a1f4c8209ee14b7f0a1",
                branchName: "main",
                isBare: false,
                isDetached: false,
                isLocked: false,
                lockReason: nil,
                dirtyCount: 0,
                aheadCount: 0,
                behindCount: 0,
                statusSummary: "Clean"
            ),
            GitWorktree(
                id: "wt-feature",
                path: "/Users/oreo/Documents/Codex/git-scope-demo-wt/graph-ui",
                headSHA: "c330aa98ad04218000c",
                branchName: "feature/git-worktree-graph-mac",
                isBare: false,
                isDetached: false,
                isLocked: false,
                lockReason: nil,
                dirtyCount: 4,
                aheadCount: 2,
                behindCount: 0,
                statusSummary: "Dirty 4"
            ),
            GitWorktree(
                id: "wt-review",
                path: "/Users/oreo/Documents/Codex/git-scope-demo-wt/review",
                headSHA: "d4ed02af1744007ee12",
                branchName: nil,
                isBare: false,
                isDetached: true,
                isLocked: true,
                lockReason: "review checkpoint",
                dirtyCount: 0,
                aheadCount: 0,
                behindCount: 1,
                statusSummary: "Locked"
            )
        ]

        return RepositorySnapshot(
            record: record,
            worktrees: worktrees,
            commits: commits,
            branches: []
        )
    }()
}
