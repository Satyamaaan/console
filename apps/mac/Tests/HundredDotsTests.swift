import Testing

@testable import Console

/// A dot is a percent, so none may be missing or extra.
struct HundredDotsTests {
    @Test(arguments: [(0, 0), (0.001, 1), (0.38, 38), (0.71, 71), (0.996, 99), (1, 100), (1.2, 100)])
    func lightsADotForEachPercent(share: Double, lit: Int) {
        #expect(HundredDots(rows: 5, share: share).lit == lit)
        #expect(HundredDots(rows: 4, share: share).columns == 25)
    }

    @Test(arguments: [(0, 0), (0.5, 10), (0.99, 19), (1, 19)])
    func marksOneColumn(elapsed: Double, column: Int) {
        #expect(HundredDots(rows: 5, share: 0).place(of: elapsed) == column)
    }
}
