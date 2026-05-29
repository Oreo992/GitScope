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

    func testLoadReturnsEmptyWhenFileDoesNotExist() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = RepositoryStore(directory: directory)

        XCTAssertEqual(try store.load(), [])
    }

    func testSaveWritesDeterministicJSON() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = RepositoryStore(directory: directory)
        let record = RepositoryRecord(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            displayName: "repo",
            rootPath: "/repo",
            defaultBranch: "main"
        )

        try store.save([record])
        let data = try Data(contentsOf: directory.appendingPathComponent("repositories.json"))
        let json = String(decoding: data, as: UTF8.self)

        XCTAssertEqual(
            json,
            """
            [
              {
                "defaultBranch" : "main",
                "displayName" : "repo",
                "id" : "00000000-0000-0000-0000-000000000001",
                "rootPath" : "\\/repo"
              }
            ]
            """
        )
    }

    func testLoadPropagatesMalformedJSONError() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: directory.appendingPathComponent("repositories.json"))
        let store = RepositoryStore(directory: directory)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }
}
