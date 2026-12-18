import AppKit
import SwiftUI
import XCTest
@testable import PokeTokenBar

/// Records which species' egg info was asked for, and answers a 50/50 ratio.
private final class EggInfoRecorder: PokeProviding, @unchecked Sendable {
    private let lock = NSLock()
    private var asked: [Int] = []
    var requested: [Int] { lock.withLock { asked } }

    func line(baseSpeciesID: Int) async throws -> EvoLine { throw URLError(.unsupportedURL) }
    func baseSpeciesIndex() async throws -> [BaseSpecies] { [] }
    func baseSpecies(id: Int) async throws -> BaseSpecies? { nil }
    func eggInfo(speciesID: Int) async throws -> EggInfo {
        lock.withLock { asked.append(speciesID) }
        return EggInfo(eggGroups: ["field"], genderRate: 4, hatchCounter: 20)
    }
}

/// `MonGenderMark` on PC and trade tiles. A mon hatched before genders were rolled has no saved gender,
/// so the mark must load its line's ratio itself. It draws nothing until then, and SwiftUI starts no
/// `.task` on a view that draws nothing — the lookup never ran, and those tiles never got a mark.
@MainActor
final class MonGenderMarkHostingTests: XCTestCase {
    func testMarkLoadsTheRatioForAMonSavedWithoutAGender() throws {
        let provider = EggInfoRecorder()
        var st = CompanionState()
        st.installBaselineSet = true
        st.lastDate = "d"
        st.language = .en
        let legacy = MonState(id: "legacy", baseID: 58, pathIDs: [58, 59], stageIndex: 1, usedAtStage: 0,
                              rarity: .common, totalForms: 2, gender: nil)
        st.party = [legacy]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("gendermark-\(UUID().uuidString).json")
        try JSONEncoder().encode(st).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CompanionStore(provider: provider, clock: { Date() }, fileURL: url)

        // The real picker, as the trade and battle screens host it: the mark sits in a Button label,
        // in a LazyVGrid, in a ScrollView.
        let grid = RosterPickerGrid(companion: store, eligible: [legacy], maxCount: 6,
                                    selectedIDs: .constant([]), teamLabel: "Offer", poolLabel: "Party")
        let host = NSHostingController(rootView: grid.frame(width: 400, height: 300))
        host.view.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        let window = NSWindow(contentRect: host.view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host.view
        host.view.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        defer { window.contentView = nil }

        let deadline = Date().addingTimeInterval(2)
        while provider.requested.isEmpty, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertEqual(provider.requested.first, 58, "the mark asks for the line base's gender ratio")
    }
}
