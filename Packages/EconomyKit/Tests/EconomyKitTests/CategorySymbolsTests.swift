import XCTest
@testable import EconomyKit

final class CategorySymbolsTests: XCTestCase {
    func testProPackIsSeparateAndUnique() {
        let free = Set(CategorySymbols.symbolNames)
        let pro = Set(CategorySymbols.proSymbolNames)
        XCTAssertFalse(pro.isEmpty)
        XCTAssertTrue(free.isDisjoint(with: pro))
        XCTAssertEqual(pro.count, CategorySymbols.proSymbolNames.count)
    }

    func testAvailableSymbolsRespectProEntitlement() {
        XCTAssertEqual(CategorySymbols.availableSymbolNames(isPro: false),
                       CategorySymbols.symbolNames)
        XCTAssertEqual(CategorySymbols.availableSymbolNames(isPro: true),
                       CategorySymbols.symbolNames + CategorySymbols.proSymbolNames)
    }

    func testSavingsSymbolsAreIncludedInProPack() {
        XCTAssertTrue(CategorySymbols.isProSymbol("tray.and.arrow.down.fill"))
        XCTAssertTrue(CategorySymbols.isProSymbol("chart.line.uptrend.xyaxis.circle.fill"))
        XCTAssertTrue(CategorySymbols.isProSymbol("wallet.pass.fill"))
    }
}
