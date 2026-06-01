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
    public var isPrunable: Bool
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
        isPrunable: Bool = false,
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
        self.isPrunable = isPrunable
        self.lockReason = lockReason
        self.dirtyCount = dirtyCount
        self.aheadCount = aheadCount
        self.behindCount = behindCount
        self.statusSummary = statusSummary
    }

    public var badgeLabel: String {
        var parts = ["工作树 \(branchName ?? shortSHA(headSHA))"]
        if dirtyCount > 0 { parts.append("变更 \(dirtyCount)") }
        if isLocked { parts.append("锁定") }
        if isPrunable { parts.append("失效") }
        if isDetached { parts.append("游离") }
        return parts.joined(separator: " · ")
    }

    public var needsAttention: Bool {
        dirtyCount > 0 || isLocked || isPrunable || isDetached || behindCount > 0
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
