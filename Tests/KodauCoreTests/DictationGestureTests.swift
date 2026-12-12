import Foundation
import CoreGraphics
import Testing
@testable import KodauCore

@Suite struct DictationGestureTests {
    @Test func tapThenStop() {
        var g = DictationGesture()
        #expect(g.press(at: 1, mode: .automatic) == .begin)
        #expect(g.release(at: 1.1) == .none)
        #expect(!g.endsOnRelease(at: 10))
        #expect(g.press(at: 12, mode: .automatic) == .finish)
        #expect(g.release(at: 13) == .none)
        #expect(g.press(at: 14, mode: .automatic) == .begin)
    }

    @Test func holdIgnoresRepeatsAndStopsOnce() {
        var g = DictationGesture()
        #expect(g.press(at: 0, mode: .automatic) == .begin)
        #expect(g.press(at: 0.2, mode: .automatic) == .none)
        #expect(g.endsOnRelease(at: 0.35))
        #expect(g.release(at: 0.35) == .finish)
        #expect(g.release(at: 1) == .none)
        #expect(g.press(at: 2, mode: .automatic) == .begin)
    }

    @Test func explicitModesDoNotDependOnDuration() {
        var g = DictationGesture()
        #expect(g.press(at: 0, mode: .hold) == .begin)
        #expect(g.release(at: 0.1) == .finish)
        #expect(g.press(at: 1, mode: .toggle) == .begin)
        #expect(g.release(at: 12) == .none)
        #expect(g.press(at: 13, mode: .toggle) == .finish)
    }

    @Test func secondaryDisplayAndResize() {
        let area = CGRect(x: -1920, y: 120, width: 1920, height: 1050)
        let size = CGSize(width: 270, height: 84)
        let pos = CGPoint(x: -563, y: 360)
        let saved = DictationPlacement.fractions(pos, size: size, in: area)
        #expect(DictationPlacement.origin(saved, size: size, in: area) == pos)
        let smaller = CGRect(x: 0, y: 0, width: 800, height: 600)
        let new = DictationPlacement.origin(saved, size: size, in: smaller)
        #expect(smaller.contains(CGRect(origin: new, size: size)))
        #expect(DictationPlacement.origin(nil, size: size, in: smaller) == CGPoint(x: 518, y: 504))
        #expect(DictationPlacement.origin(CGPoint(x: -3, y: 2), size: size, in: smaller) == CGPoint(x: 0, y: 516))
    }
}
