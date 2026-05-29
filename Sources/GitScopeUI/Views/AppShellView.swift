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
