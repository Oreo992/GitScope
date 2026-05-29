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
