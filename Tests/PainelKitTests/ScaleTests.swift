import SwiftUI
import XCTest
@testable import PainelKit

final class ScaleTests: XCTestCase {
    func testNiceStepRoundsToOneTwoTwoAndAHalfFiveOrTen() {
        XCTAssertEqual(PainelScale.niceStep(span: 100, count: 3), 50)
        XCTAssertEqual(PainelScale.niceStep(span: 7, count: 3), 2.5)
        XCTAssertEqual(PainelScale.niceStep(span: 0.9, count: 3), 0.5)
    }

    func testDomainHoldsEveryValueOnNiceEnds() {
        let d = PainelScale.domain([12, 87, 40], count: 3)
        XCTAssertEqual(d.min, 0)
        XCTAssertEqual(d.max, 100)
        XCTAssertEqual(d.ticks, [0, 25, 50, 75, 100])
    }

    func testZeroStaysInsideWhenAsked() {
        XCTAssertEqual(PainelScale.domain([40, 60], zero: true).min, 0)
        XCTAssertGreaterThan(PainelScale.domain([40, 60]).min, 0)
    }

    func testEmptyOrSingleValueStillGivesASpan() {
        let one = PainelScale.domain([5])
        XCTAssertLessThan(one.min, one.max)
        XCTAssertEqual(PainelScale.domain([]), PainelDomain(min: 0, max: 1, ticks: [0, 1]))
        XCTAssertEqual(PainelScale.domain([.nan, .infinity]), PainelDomain(min: 0, max: 1, ticks: [0, 1]))
    }

    func testFixedDomainKeepsItsEndsAndTicksInside() {
        let d = PainelScale.fixed(0...100)
        XCTAssertEqual(d.min, 0)
        XCTAssertEqual(d.max, 100)
        XCTAssertEqual(d.ticks.first, 0)
        XCTAssertEqual(d.ticks.last, 100)
    }

    func testPositionIsUpsideDownAndShareClamps() {
        let d = PainelDomain(min: 0, max: 100, ticks: [])
        XCTAssertEqual(d.position(of: 0, top: 10, height: 100), 110)
        XCTAssertEqual(d.position(of: 100, top: 10, height: 100), 10)
        XCTAssertEqual(d.share(of: 150), 1)
        XCTAssertEqual(d.share(of: -5), 0)
    }
}

final class StackAndSlotTests: XCTestCase {
    func testStackPutsEachLayerOnTheOnesBefore() {
        let s = PainelStack.layers([[1, 2], [3, 4]], offset: .stack)
        XCTAssertEqual(s.lows, [[0, 0], [1, 2]])
        XCTAssertEqual(s.highs, [[1, 2], [4, 6]])
    }

    func testStreamIsCentredRoundZero() {
        let s = PainelStack.layers([[2], [4]], offset: .stream)
        XCTAssertEqual(s.lows.first?.first, -3)
        XCTAssertEqual(s.highs.last?.last, 3)
    }

    func testOverlapStartsAllAtZeroAndShortLayersCountAsZero() {
        XCTAssertEqual(PainelStack.layers([[2, 5], [4, 1]], offset: .overlap).lows, [[0, 0], [0, 0]])
        XCTAssertEqual(PainelStack.layers([[1, 1, 1], [2]], offset: .stack).highs[1], [3, 1, 1])
        // A longer later layer still gets every index.
        XCTAssertEqual(PainelStack.layers([[1], [2, 2]], offset: .stack).highs[1], [3, 2])
    }

    func testSlotsPickNearestPointOrBandAndClamp() {
        XCTAssertEqual(PainelSlot.point.index(at: 60, left: 0, width: 100, count: 5), 2)
        XCTAssertEqual(PainelSlot.band.index(at: 26, left: 0, width: 100, count: 4), 1)
        XCTAssertEqual(PainelSlot.band.index(at: 400, left: 0, width: 100, count: 4), 3)
        XCTAssertEqual(PainelSlot.point.index(at: 50, left: 0, width: 100, count: 1), 0)
        XCTAssertNil(PainelSlot.band.index(at: 10, left: 0, width: 100, count: 0))
    }

    func testVectorArithmeticPadsShorterSide() {
        let a = PainelVector([1, 2]), b = PainelVector([1])
        XCTAssertEqual((a + b).values, [2, 2])
        XCTAssertEqual((a - b).values, [0, 2])
        var c = a
        c.scale(by: 2)
        XCTAssertEqual(c.values, [2, 4])
        XCTAssertEqual(a.magnitudeSquared, 5)
    }

    func testStaggerDelaysLaterItems() {
        XCTAssertEqual(staggered(1, index: 9), 1)
        XCTAssertEqual(staggered(0, index: 0), 0)
        XCTAssertLessThan(staggered(0.5, index: 5), staggered(0.5, index: 0))
    }
}
