import XCTest
@testable import PCWhisper

final class RewriteServiceTests: XCTestCase {
    func testFallbackRemovesCommonProfanityAndInsults() {
        let result = RewriteService.fallbackRewrite("this fucking stupid plan is bullshit", tone: .professional)
        XCTAssertFalse(result.lowercased().contains("fuck"))
        XCTAssertFalse(result.lowercased().contains("stupid"))
        XCTAssertFalse(result.lowercased().contains("bullshit"))
        XCTAssertTrue(result.contains("plan"))
    }

    func testFirmToneAddsClearRequest() {
        let result = RewriteService.fallbackRewrite("you never send the report", tone: .firm)
        XCTAssertTrue(result.contains("confirm the next steps"))
    }

    func testDetectsAppleRefusal() {
        XCTAssertTrue(RewriteService.looksLikeRefusal("I cannot rewrite this message because it contains profanity."))
        XCTAssertFalse(RewriteService.looksLikeRefusal("I have serious concerns about this plan."))
    }
}
