import GitScopeCore
import SwiftUI

public struct DetailPanelView: View {
    private let selectedCommit: CommitNode?

    public init(selectedCommit: CommitNode?) {
        self.selectedCommit = selectedCommit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Details")
                .font(.headline)

            if let commit = selectedCommit {
                commitDetails(commit)
            } else {
                emptyState
            }

            Spacer(minLength: 0)
        }
    }

    private func commitDetails(_ commit: CommitNode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(commit.subject)
                .font(.title3.weight(.semibold))
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 5) {
                detailRow("SHA", shortSHA(commit.sha))
                detailRow("Author", commit.authorName)
                detailRow("Email", commit.authorEmail)
            }

            if !commit.refs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Refs")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    FlowBadgeStack(refs: commit.refs)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Select a commit in the graph to inspect refs, author, and SHA.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)
        }
    }
}

private struct FlowBadgeStack: View {
    let refs: [GitRef]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(refs) { ref in
                StatusBadge(label: ref.name, style: style(for: ref.kind))
            }
        }
    }

    private func style(for kind: GitRef.Kind) -> StatusBadge.Style {
        switch kind {
        case .head:
            .head
        case .localBranch:
            .localBranch
        case .remoteBranch:
            .remoteBranch
        case .tag:
            .tag
        case .other:
            .otherRef
        }
    }
}
