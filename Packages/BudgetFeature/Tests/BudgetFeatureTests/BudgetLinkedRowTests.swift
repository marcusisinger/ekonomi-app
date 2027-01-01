import XCTest
import EconomyKit
@testable import BudgetFeature

final class BudgetLinkedRowTests: XCTestCase {
    func testLinkedCategoryCarriesSourceAndAmount() {
        let values = EconomyValues(loanPaymentMonthly: 14_550, parentalLeaveMonthly: 22_000)
        let income: BudgetFeature.Category = linkedCategory(for: BudgetRowSource.parentalLeave, values: values)
        XCTAssertEqual(income.title, EconomyLocale.isSwedish ? "Föräldrapenning" : "Parental leave")
        XCTAssertEqual(income.categoryType, .income)
        XCTAssert(income.source == .parentalLeave)
        XCTAssertEqual(income.sum, 22_000)

        let expense: BudgetFeature.Category = linkedCategory(for: BudgetRowSource.loan, values: values)
        XCTAssertEqual(expense.title, EconomyLocale.isSwedish ? "Lånebelopp" : "Loan payment")
        XCTAssertEqual(expense.categoryType, .expense)
        XCTAssert(expense.source == .loan)
        XCTAssertEqual(expense.sum, -14_550) // expenses sum negative
    }

    func testLinkedCategoryWithUnpublishedValueIsZero() {
        let category: BudgetFeature.Category = linkedCategory(for: BudgetRowSource.salary, values: EconomyValues())
        XCTAssertEqual(category.sum, 0)
    }

    func testApplyingLinkedValuesUpdatesLinkedRowsOnly() {
        var manual = Category(title: "Livsmedel", subcategories: [Subcategory(name: "Mat", value: 8000)])
        let linked: BudgetFeature.Category = linkedCategory(for: BudgetRowSource.parentalLeave, values: EconomyValues(parentalLeaveMonthly: 22_000))
        let categories = [manual, linked]

        let updated = applyingLinkedValues(categories, to: EconomyValues(parentalLeaveMonthly: 20_000))

        XCTAssertEqual(updated[0], manual) // untouched
        XCTAssertEqual(updated[1].sum, 20_000)
    }

    func testApplyingLinkedValuesPreservesExtraRowsInWholeLinkedCategory() {
        var linked = linkedCategory(for: .parentalLeave, values: EconomyValues(parentalLeaveMonthly: 22_000))
        let linkedRow = linked.subcategories[0]
        let manualRow = Subcategory(name: "Extra income", value: 500)
        linked.subcategories = [manualRow, linkedRow]

        let updated = applyingLinkedValues([linked], to: EconomyValues(parentalLeaveMonthly: 20_000))

        XCTAssertEqual(updated[0].subcategories.count, 2)
        XCTAssertEqual(updated[0].subcategories[0], manualRow)
        XCTAssertEqual(updated[0].subcategories[1].value, 20_000)
    }

    func testBudgetSnapshotRowsUsesTheSharedPipeline() {
        let memberID = UUID()
        let values = EconomyValues(parentalLeaveMonthly: 20_000,
                                   parentalLeaveByPerson: [
                                    .init(id: memberID, name: "Marcus", monthly: 20_000)
                                   ])
        let salary = Category(title: "Lön",
                              subcategories: [Subcategory(name: "Marcus", value: 32_000,
                                                          sourcePersonID: memberID)],
                              categoryType: .income)
        var leave = linkedCategory(for: .parentalLeave, values: values, memberID: memberID)
        leave.subcategories.append(Subcategory(name: "Extra", value: 500))

        let snapshot = budgetSnapshotRows([salary, leave], values: values)

        XCTAssertTrue(snapshot[0].subcategories[0].onParentalLeave)
        XCTAssertEqual(snapshot[1].subcategories.count, 2)
        XCTAssertEqual(snapshot[1].subcategories[0].value, 20_000)
        XCTAssertEqual(snapshot[1].subcategories[1].name, "Extra")
    }

    func testApplyingLinkedValuesClearsToZeroWhenUnpublished() {
        let linked = linkedCategory(for: .loan, values: EconomyValues(loanPaymentMonthly: 14_550))
        let updated = applyingLinkedValues([linked], to: EconomyValues())
        XCTAssertEqual(updated[0].sum, 0)
        XCTAssert(updated[0].source == .loan) // stays linked
    }

    func testLinkedRowSurvivesCodableRoundTrip() throws {
        let linked: BudgetFeature.Category = linkedCategory(for: BudgetRowSource.parentalLeave, values: EconomyValues(parentalLeaveMonthly: 22_000))
        let data = try JSONEncoder().encode(linked)
        let decodedCategory: BudgetFeature.Category = try JSONDecoder().decode(BudgetFeature.Category.self, from: data)
        XCTAssert(decodedCategory.source == .parentalLeave)
        XCTAssertEqual(decodedCategory.sum, 22_000)
    }

    func testLinkedSubcategoryInsideManualCategoryUpdatesOnlyThatRow() {
        let hem = Category(title: "Hem", subcategories: [Subcategory(name: "El", value: 1500)])
        let withLoan = categoryWithLinkedSubcategory(hem, source: .loan, values: EconomyValues(loanPaymentMonthly: 14_550))
        XCTAssertEqual(withLoan.sum, -(1500 + 14_550))
        XCTAssertEqual(withLoan.subcategories.count, 2)

        let updated = applyingLinkedValues([withLoan], to: EconomyValues(loanPaymentMonthly: 12_000))
        XCTAssertEqual(updated[0].subcategories[0].value, 1500) // manual row untouched
        XCTAssertEqual(updated[0].subcategories[1].value, 12_000) // linked row follows store
        XCTAssertTrue(isLinked(.loan, in: updated))
        XCTAssertFalse(isLinked(.salary, in: updated))
    }

    func testLinkedLoanCategorySplitsIntoInterestAndMortgage() {
        let loanID = UUID()
        let values = EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 12_000, monthlyInterest: 2_500, monthlyMortgage: 9_500)
        ])
        let category = linkedCategory(for: .loan, values: values, loanID: loanID)
        XCTAssertEqual(category.title, "Bostadslån")
        XCTAssertEqual(category.subcategories.count, 2)
        XCTAssertEqual(category.subcategories[0].part, .interest)
        XCTAssertEqual(category.subcategories[0].value, 2_500)
        XCTAssertEqual(category.subcategories[1].part, .mortgage)
        XCTAssertEqual(category.subcategories[1].value, 9_500)
        XCTAssertEqual(category.sum, -12_000)
    }

    func testApplyingLinkedValuesUpdatesEachLoanPart() {
        let loanID = UUID()
        let linked = linkedCategory(for: .loan, values: EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 12_000, monthlyInterest: 2_500, monthlyMortgage: 9_500)
        ]), loanID: loanID)
        let updated = applyingLinkedValues([linked], to: EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 11_000, monthlyInterest: 2_000, monthlyMortgage: 9_000)
        ]))
        XCTAssertEqual(updated[0].subcategories.count, 2)
        XCTAssertEqual(updated[0].subcategories[0].value, 2_000)
        XCTAssertEqual(updated[0].subcategories[1].value, 9_000)
    }

    func testApplyingLinkedValuesSplitsLegacySingleRowLoanLink() {
        let loanID = UUID()
        let legacy = Category(title: "Bostadslån",
                              subcategories: [Subcategory(name: "Bostadslån", value: 12_000, source: .loan, sourceLoanID: loanID)],
                              categoryType: .expense, source: .loan, sourceLoanID: loanID)
        let updated = applyingLinkedValues([legacy], to: EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 12_000, monthlyInterest: 2_500, monthlyMortgage: 9_500)
        ]))
        XCTAssertEqual(updated[0].subcategories.count, 2)
        XCTAssertEqual(updated[0].subcategories[0].part, .interest)
        XCTAssertEqual(updated[0].subcategories[1].part, .mortgage)
    }

    func testLoanLinkedIntoExistingCategorySplitsIntoTwoRows() {
        let loanID = UUID()
        let values = EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 12_000, monthlyInterest: 2_500, monthlyMortgage: 9_500)
        ])
        let hem = Category(title: "Hem", subcategories: [Subcategory(name: "El", value: 1500)])
        let updated = categoryWithLinkedSubcategory(hem, source: .loan, values: values, loanID: loanID)
        XCTAssertEqual(updated.subcategories.count, 3)
        XCTAssertEqual(updated.subcategories[1].part, .interest)
        XCTAssertEqual(updated.subcategories[2].part, .mortgage)
    }

    func testApplyingLinkedValuesKeepsLoanSplitInsideManualCategory() {
        let loanID = UUID()
        let hem = Category(title: "Hem", subcategories: [Subcategory(name: "El", value: 1500)])
        let withLoan = categoryWithLinkedSubcategory(hem, source: .loan, values: EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 12_000, monthlyInterest: 2_500, monthlyMortgage: 9_500)
        ]), loanID: loanID)
        // Refresh with changed parts: each row must follow its own share,
        // not both mirror the new total.
        let updated = applyingLinkedValues([withLoan], to: EconomyValues(loanPayments: [
            EconomyValues.LoanPayment(id: loanID, title: "Bostadslån", monthly: 11_000, monthlyInterest: 2_000, monthlyMortgage: 9_000)
        ]))
        XCTAssertEqual(updated[0].subcategories.count, 3)
        XCTAssertEqual(updated[0].subcategories[0].value, 1500) // manual row untouched
        XCTAssertEqual(updated[0].subcategories[1].value, 2_000) // Ränta
        XCTAssertEqual(updated[0].subcategories[2].value, 9_000) // Amortering
    }

    func testMergingSnapshotCreatesOneCategoryPerType() {
        let householdID = UUID()
        let marcusID = UUID()
        let eleniID = UUID()
        var categories = mergingSnapshot(.init(amount: 32_000, title: "Nettolön — Marcus", householdID: householdID, memberID: marcusID), into: [])
        XCTAssertEqual(categories.count, 1)
        XCTAssertEqual(categories[0].title, "Nettolön")
        XCTAssertEqual(categories[0].subcategories.map(\.name), ["Marcus"])

        // Second person joins the same category.
        categories = mergingSnapshot(.init(amount: 28_000, title: "Nettolön — Eléni", householdID: householdID, memberID: eleniID), into: categories)
        XCTAssertEqual(categories.count, 1)
        XCTAssertEqual(categories[0].subcategories.map(\.name), ["Marcus", "Eléni"])
        XCTAssertEqual(categories[0].subcategories.compactMap(\.sourcePersonID), [marcusID, eleniID])

        // Re-adding the same person updates the row, no duplicate.
        categories = mergingSnapshot(.init(amount: 33_000, title: "Nettolön — Marcus", householdID: householdID, memberID: marcusID), into: categories)
        XCTAssertEqual(categories.count, 1)
        XCTAssertEqual(categories[0].subcategories.first?.value, 33_000)

        // A different income type gets its own category.
        categories = mergingSnapshot(.init(amount: 22_000, title: "Föräldralön — Marcus", householdID: householdID, memberID: marcusID), into: categories)
        XCTAssertEqual(categories.count, 2)
    }

    func testMergingSnapshotRenamesLegacySalaryHeading() {
        let householdID = UUID()
        let memberID = UUID()
        var categories = mergingSnapshot(.init(amount: 32_000, title: "Nettolön — Marcus", householdID: householdID, memberID: memberID), into: [])
        // A fresh import under the current heading merges into the legacy
        // row and renames it instead of creating a second salary category.
        categories = mergingSnapshot(.init(amount: 33_000, title: "Lön — Marcus", householdID: householdID, memberID: memberID), into: categories)
        XCTAssertEqual(categories.count, 1)
        XCTAssertEqual(categories[0].title, "Lön")
        XCTAssertEqual(categories[0].subcategories.first?.value, 33_000)
    }

    func testMergingSnapshotUsesMemberIDAcrossSameNamesAndRenames() {
        let householdID = UUID()
        let marcusID = UUID()
        let eleniID = UUID()
        var categories = mergingSnapshot(.init(amount: 32_000, title: "Lön — Marcus", householdID: householdID, memberID: marcusID), into: [])
        // Two members can share a display name; IDs must keep their rows separate.
        categories = mergingSnapshot(.init(amount: 28_000, title: "Lön — Marcus", householdID: householdID, memberID: eleniID), into: categories)
        XCTAssertEqual(categories[0].subcategories.count, 2)
        XCTAssertEqual(categories[0].subcategories.compactMap(\.sourcePersonID), [marcusID, eleniID])

        // A member rename updates the existing row instead of adding another.
        categories = mergingSnapshot(.init(amount: 34_000, title: "Lön — Marcus Renamed", householdID: householdID, memberID: marcusID), into: categories)
        XCTAssertEqual(categories[0].subcategories.count, 2)
        XCTAssertEqual(categories[0].subcategories[0].name, "Marcus Renamed")
        XCTAssertEqual(categories[0].subcategories[0].value, 34_000)
        XCTAssertEqual(categories[0].subcategories[1].value, 28_000)
    }

    func testMergingSnapshotAttachesIDToLegacyRow() {
        let householdID = UUID()
        let memberID = UUID()
        let legacy = [Category(title: "Lön", subcategories: [Subcategory(name: "Marcus", value: 32_000)], categoryType: .income)]
        let updated = mergingSnapshot(.init(amount: 33_000, title: "Lön — Marcus", householdID: householdID, memberID: memberID), into: legacy)
        XCTAssertEqual(updated.count, 1)
        XCTAssertEqual(updated[0].subcategories.count, 1)
        XCTAssertEqual(updated[0].subcategories[0].value, 33_000)
        XCTAssertEqual(updated[0].subcategories[0].sourcePersonID, memberID)
    }

    func testIncomePersonIDsOnlySnapshotIncomeRows() {
        let marcusID = UUID()
        let eleniID = UUID()
        let otherID = UUID()
        let categories = [
            Category(title: "Lön", subcategories: [
                Subcategory(name: "Marcus", value: 32_000, sourcePersonID: marcusID),
                Subcategory(name: "Eléni", value: 28_000, sourcePersonID: eleniID),
                Subcategory(name: "Legacy", value: 10_000), // no ID, skipped
                Subcategory(name: "", value: 0),
            ], categoryType: .income),
            // Live-linked income row: not a snapshot, excluded.
            Category(title: "Föräldralön", subcategories: [
                Subcategory(name: "Marcus", value: 22_000, source: .parentalLeave, sourcePersonID: otherID)
            ], categoryType: .income, source: .parentalLeave),
            // Expense row: excluded even with a person-like name and ID.
            Category(title: "Hem", subcategories: [Subcategory(name: "Marcus", value: 6_000, sourcePersonID: otherID)]),
            // Duplicate person in a second income category: deduped.
            Category(title: "Bidrag", subcategories: [Subcategory(name: "Marcus", value: 500, sourcePersonID: marcusID)], categoryType: .income),
        ]
        XCTAssertEqual(incomePersonIDs(in: categories), [marcusID, eleniID])
        XCTAssertEqual(incomePersonIDs(in: []), [])
    }

    func testNormalizingSnapshotRowsMergesOldPerPersonRows() {
        let old = [
            Category(title: "Nettolön — Marcus", subcategories: [Subcategory(name: "Nettolön — Marcus", value: 32_000)], categoryType: .income),
            Category(title: "Nettolön — Eléni", subcategories: [Subcategory(name: "Nettolön — Eléni", value: 28_000)], categoryType: .income),
            Category(title: "Hem", subcategories: [Subcategory(name: "El", value: 1500)])
        ]
        let normalized = normalizingSnapshotRows(old)
        XCTAssertEqual(normalized.count, 2)
        XCTAssertEqual(normalized[0].title, "Nettolön")
        XCTAssertEqual(normalized[0].subcategories.map(\.name), ["Marcus", "Eléni"])
        // Idempotent: running again changes nothing.
        XCTAssertEqual(normalizingSnapshotRows(normalized), normalized)
    }

    func testParentalLeavePausesSalaryOfSamePerson() {
        let marcusID = UUID()
        let personID = UUID()
        let salary = Category(title: "Nettolön", subcategories: [Subcategory(name: "Marcus", value: 32_000, sourcePersonID: marcusID),
                                                                Subcategory(name: "Eléni", value: 30_000, sourcePersonID: personID)],
                              categoryType: .income)
        let leave = Category(title: "Föräldrapenning", subcategories: [Subcategory(name: "Eléni", value: 12_000, source: .parentalLeave, sourcePersonID: personID)],
                             categoryType: .income)
        let values = EconomyValues(parentalLeaveByPerson: [.init(id: personID, name: "Eléni", monthly: 12_000)])
        let result = applyingParentalLeaveSuppression([salary, leave], to: values)
        // Eléni's salary is paused (kept but excluded from the sum); Marcus untouched.
        XCTAssertEqual(result[0].subcategories.map(\.onParentalLeave), [false, true])
        XCTAssertEqual(result[0].subcategories[1].value, 30_000)
        XCTAssertEqual(result[0].sum, 32_000)
    }

    func testSameNameRowsUseMemberIDsForLeaveSuppression() {
        let marcusID = UUID()
        let eleniID = UUID()
        let salary = Category(title: "Lön", subcategories: [
            Subcategory(name: "Marcus", value: 32_000, sourcePersonID: marcusID),
            Subcategory(name: "Marcus", value: 30_000, sourcePersonID: eleniID),
        ], categoryType: .income)
        let leave = Category(title: "Föräldrapenning", subcategories: [
            Subcategory(name: "Marcus", value: 12_000, source: .parentalLeave, sourcePersonID: eleniID)
        ], categoryType: .income)
        let values = EconomyValues(parentalLeaveByPerson: [.init(id: eleniID, name: "Marcus", monthly: 12_000)])
        let result = applyingParentalLeaveSuppression([salary, leave], to: values)
        XCTAssertEqual(result[0].subcategories.map(\.onParentalLeave), [false, true])
        XCTAssertEqual(result[0].sum, 32_000)
    }

    func testRemovingParentalLeaveRestoresSalary() {
        let salary = Category(title: "Nettolön", subcategories: [Subcategory(name: "Eléni", value: 30_000, onParentalLeave: true)],
                              categoryType: .income)
        let result = applyingParentalLeaveSuppression([salary], to: EconomyValues())
        XCTAssertEqual(result[0].subcategories[0].onParentalLeave, false)
        XCTAssertEqual(result[0].sum, 30_000)
    }

    func testParentalLeaveForOtherPersonLeavesSalaryAlone() {
        let marcusID = UUID()
        let personID = UUID()
        let salary = Category(title: "Nettolön", subcategories: [Subcategory(name: "Marcus", value: 32_000, sourcePersonID: marcusID)],
                              categoryType: .income)
        let leave = Category(title: "Föräldrapenning", subcategories: [Subcategory(name: "Eléni", value: 12_000, source: .parentalLeave, sourcePersonID: personID)],
                             categoryType: .income)
        let values = EconomyValues(parentalLeaveByPerson: [.init(id: personID, name: "Eléni", monthly: 12_000)])
        let result = applyingParentalLeaveSuppression([salary, leave], to: values)
        XCTAssertEqual(result[0].subcategories[0].onParentalLeave, false)
        XCTAssertEqual(result[0].sum, 32_000)
    }

    func testUnlinkingProRowsFreezesValuesAndRemovesLinks() {
        let loanID = UUID()
        let personID = UUID()
        let linkedLoan = Category(title: "Bostadslån",
                                  subcategories: [Subcategory(name: "Ränta", value: 2_500,
                                                              source: .loan, sourceLoanID: loanID, part: .interest)],
                                  categoryType: .expense, source: .loan, sourceLoanID: loanID)
        let salary = Category(title: "Lön",
                              subcategories: [Subcategory(name: "Marcus", value: 32_000,
                                                          sourcePersonID: personID, onParentalLeave: true)],
                              categoryType: .income)
        let leave = Category(title: "Föräldrapenning",
                             subcategories: [Subcategory(name: "Marcus", value: 12_000,
                                                         source: .parentalLeave, sourcePersonID: personID)],
                             categoryType: .income, source: .parentalLeave, sourcePersonID: personID)

        let result = unlinkingProRows([linkedLoan, salary, leave])

        XCTAssertNil(result[0].source)
        XCTAssertNil(result[0].subcategories[0].source)
        XCTAssertEqual(result[0].subcategories[0].value, 2_500)
        XCTAssertFalse(result[1].subcategories[0].onParentalLeave)
        XCTAssertEqual(result[1].subcategories[0].sourcePersonID, personID)
        XCTAssertEqual(result[1].subcategories[0].value, 32_000)
        XCTAssertNil(result[2].source)
        XCTAssertNil(result[2].subcategories[0].source)
        XCTAssertEqual(result[2].subcategories[0].value, 12_000)
        XCTAssertFalse(isLinked(.loan, in: result))
        XCTAssertFalse(isLinked(.parentalLeave, in: result))

        let refreshed = applyingLinkedValues(result, to: EconomyValues(loanPaymentMonthly: 99_999))
        XCTAssertEqual(refreshed[0].subcategories[0].value, 2_500)
    }

    func testOldSavedDataWithoutSourceDecodesAsNil() throws {
        // Simulate a category saved before the `source` field existed:
        // encode one, strip the "source" key, then decode.
        let data = try JSONEncoder().encode(Category(title: "Hem"))
        var obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        obj.removeValue(forKey: "source")
        let stripped = try JSONSerialization.data(withJSONObject: obj)
        let decoded = try JSONDecoder().decode(Category.self, from: stripped)
        XCTAssertEqual(decoded.title, "Hem")
        XCTAssertNil(decoded.source)
    }
}