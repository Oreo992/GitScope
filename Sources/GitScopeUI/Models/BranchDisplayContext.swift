import Foundation
import GitScopeCore

public struct BranchDisplayContext: Equatable, Sendable {
    public var status: BranchStatus
    public var upstreamHeadSHA: String?
    public var highlightedCommitSHAs: Set<String>
    public var highlightedRefNames: Set<String>

    public init(
        status: BranchStatus,
        upstreamHeadSHA: String?,
        highlightedCommitSHAs: Set<String>,
        highlightedRefNames: Set<String>
    ) {
        self.status = status
        self.upstreamHeadSHA = upstreamHeadSHA
        self.highlightedCommitSHAs = highlightedCommitSHAs
        self.highlightedRefNames = highlightedRefNames
    }
}
