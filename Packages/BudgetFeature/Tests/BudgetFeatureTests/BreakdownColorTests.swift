import XCTest
@testable import BudgetFeature

final class BreakdownColorTests: XCTestCase {
    func testTwoRowsReceiveDifferentColors() {
        let colors = BreakdownColorPalette.colors(count: 2)

        XCTAssertEqual(colors.count, 2)
        XCTAssertNotEqual(colors[0], colors[1])
    }

    func testColorsRemainUniqueBeyondOriginalPaletteSize() {
        let colors = BreakdownColorPalette.colors(count: 32)

        XCTAssertEqual(colors.count, 32)
        XCTAssertEqual(Set(colors).count, colors.count)
    }

    func testNoRowsProducesNoColors() {
        XCTAssertTrue(BreakdownColorPalette.colors(count: 0).isEmpty)
        XCTAssertTrue(BreakdownColorPalette.colors(count: -1).isEmpty)
    }
}
