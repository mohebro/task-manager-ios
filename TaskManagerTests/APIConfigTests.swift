import XCTest
@testable import TaskManager

final class APIConfigTests: XCTestCase {
    func testDefaultBaseURL() {
        XCTAssertEqual(APIConfig.defaultBaseURLString, "http://localhost:8080")
    }

    func testNormalizedTrimsTrailingSlashAndWhitespace() {
        XCTAssertEqual(APIConfig.normalized("http://localhost:8080/"), "http://localhost:8080")
        XCTAssertEqual(APIConfig.normalized("  http://192.168.1.10:8080/// "), "http://192.168.1.10:8080")
        XCTAssertEqual(APIConfig.normalized(""), "http://localhost:8080")
    }

    func testIsValidBaseURL() {
        XCTAssertTrue(APIConfig.isValidBaseURL("http://localhost:8080"))
        XCTAssertTrue(APIConfig.isValidBaseURL("https://example.com:8443"))
        XCTAssertFalse(APIConfig.isValidBaseURL("localhost:8080"))
        XCTAssertFalse(APIConfig.isValidBaseURL("ftp://example.com"))
        XCTAssertFalse(APIConfig.isValidBaseURL("not a url"))
    }
}
