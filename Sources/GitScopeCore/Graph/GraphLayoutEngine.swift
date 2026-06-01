import Foundation

public struct GraphLayout: Equatable, Sendable {
    public var rows: [GraphRow]
    public var edges: [GraphEdge]

    public init(rows: [GraphRow], edges: [GraphEdge]) {
        self.rows = rows
        self.edges = edges
    }
}

public struct GraphRow: Equatable, Identifiable, Sendable {
    public var id: String { commit.sha }
    public var commit: CommitNode
    public var lane: Int
    public var refBadges: [GraphBadge]
    public var worktreeBadges: [GraphBadge]

    public init(
        commit: CommitNode,
        lane: Int,
        refBadges: [GraphBadge],
        worktreeBadges: [GraphBadge]
    ) {
        self.commit = commit
        self.lane = lane
        self.refBadges = refBadges
        self.worktreeBadges = worktreeBadges
    }
}

public struct GraphEdge: Equatable, Sendable {
    public var fromSHA: String
    public var toSHA: String
    public var fromLane: Int
    public var toLane: Int

    public init(fromSHA: String, toSHA: String, fromLane: Int, toLane: Int) {
        self.fromSHA = fromSHA
        self.toSHA = toSHA
        self.fromLane = fromLane
        self.toLane = toLane
    }
}

public struct GraphBadge: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case head
        case localBranch
        case remoteBranch
        case tag
        case otherRef
        case worktree
        case dirtyWorktree
        case lockedWorktree
        case detachedWorktree
        case prunableWorktree
    }

    public var id: String {
        sourceID ?? "\(kind.rawValue):\(label)"
    }

    public var label: String
    public var kind: Kind
    public var sourceID: String?

    public init(label: String, kind: Kind, sourceID: String? = nil) {
        self.label = label
        self.kind = kind
        self.sourceID = sourceID
    }
}

public struct GraphLayoutEngine: Sendable {
    public init() {}

    public func layout(commits: [CommitNode], worktrees: [GitWorktree]) -> GraphLayout {
        let laneBySHA = Self.assignLanes(to: commits)
        let worktreesByHead = Dictionary(grouping: worktrees, by: \.headSHA)

        let rows = commits.map { commit in
            GraphRow(
                commit: commit,
                lane: laneBySHA[commit.sha] ?? 0,
                refBadges: commit.refs.map(Self.badge(for:)),
                worktreeBadges: (worktreesByHead[commit.sha] ?? []).map(Self.badge(for:))
            )
        }

        let edges = commits.flatMap { commit in
            commit.parentSHAs.map { parentSHA in
                GraphEdge(
                    fromSHA: commit.sha,
                    toSHA: parentSHA,
                    fromLane: laneBySHA[commit.sha] ?? 0,
                    toLane: laneBySHA[parentSHA] ?? laneBySHA[commit.sha] ?? 0
                )
            }
        }

        return GraphLayout(rows: rows, edges: edges)
    }

    private static func assignLanes(to commits: [CommitNode]) -> [String: Int] {
        var laneBySHA: [String: Int] = [:]
        var activeLanes: [String?] = []

        for commit in commits {
            let lane = laneBySHA[commit.sha] ?? firstFreeLane(in: activeLanes)
            laneBySHA[commit.sha] = lane
            ensureLane(lane, existsIn: &activeLanes)

            guard let firstParent = commit.parentSHAs.first else {
                activeLanes[lane] = nil
                continue
            }

            let firstParentLane = laneBySHA[firstParent] ?? lane
            laneBySHA[firstParent] = firstParentLane
            ensureLane(firstParentLane, existsIn: &activeLanes)
            activeLanes[lane] = firstParentLane == lane ? firstParent : nil
            if firstParentLane != lane {
                activeLanes[firstParentLane] = firstParent
            }

            for parentSHA in commit.parentSHAs.dropFirst() {
                let parentLane = laneBySHA[parentSHA] ?? firstFreeLane(in: activeLanes)
                laneBySHA[parentSHA] = parentLane
                ensureLane(parentLane, existsIn: &activeLanes)
                activeLanes[parentLane] = parentSHA
            }
        }

        return laneBySHA
    }

    private static func firstFreeLane(in lanes: [String?]) -> Int {
        lanes.firstIndex(where: { $0 == nil }) ?? lanes.count
    }

    private static func ensureLane(_ lane: Int, existsIn lanes: inout [String?]) {
        while lanes.count <= lane {
            lanes.append(nil)
        }
    }

    private static func badge(for ref: GitRef) -> GraphBadge {
        let kind: GraphBadge.Kind = switch ref.kind {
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
        return GraphBadge(label: ref.name, kind: kind)
    }

    private static func badge(for worktree: GitWorktree) -> GraphBadge {
        let kind: GraphBadge.Kind = if worktree.isPrunable {
            .prunableWorktree
        } else if worktree.isLocked {
            .lockedWorktree
        } else if worktree.isDetached {
            .detachedWorktree
        } else if worktree.dirtyCount > 0 {
            .dirtyWorktree
        } else {
            .worktree
        }
        let baseName = worktree.branchName
            ?? URL(fileURLWithPath: worktree.path).lastPathComponent
            .replacingOccurrences(of: ".worktrees/", with: "")
        let state = if worktree.isPrunable {
            "路径失效"
        } else if worktree.dirtyCount > 0 {
            "\(worktree.dirtyCount) 变更"
        } else if worktree.isLocked {
            "锁定"
        } else if worktree.isDetached {
            "游离"
        } else if worktree.aheadCount > 0 {
            "领先 \(worktree.aheadCount)"
        } else if worktree.behindCount > 0 {
            "落后 \(worktree.behindCount)"
        } else {
            ""
        }

        return GraphBadge(
            label: state.isEmpty ? baseName : "\(baseName) · \(state)",
            kind: kind,
            sourceID: "worktree:\(worktree.id):\(worktree.path)"
        )
    }
}
