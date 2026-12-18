import XCTest
@testable import PokeTokenBar

private struct PCNoProvider: PokeProviding {
    func line(baseSpeciesID: Int) async throws -> EvoLine { throw URLError(.notConnectedToInternet) }
    func baseSpeciesIndex() async throws -> [BaseSpecies] { [] }
    func baseSpecies(id: Int) async throws -> BaseSpecies? { nil }
}

/// PC search, filters and sort — the same rules the Pokédex and Catch Log use (DexSearchMatcher).
@MainActor
final class PCSearchAndFilterTests: XCTestCase {
    /// Joined in this order: Ivysaur (evolved from Bulbasaur), shiny Pikachu, Mewtwo, Flabébé.
    private func store() -> CompanionStore {
        func mon(_ id: String, _ path: [Int], _ rarity: Rarity, shiny: Bool = false, used: Int = 0) -> MonState {
            MonState(id: id, baseID: path[0], pathIDs: path, stageIndex: path.count - 1, usedAtStage: used,
                     rarity: rarity, totalForms: 3, isShiny: shiny)
        }
        var st = CompanionState()
        st.language = .en
        st.party = [mon("ivy", [1, 2], .common, used: 900_000_000), mon("pika", [172, 25], .rare, shiny: true),
                    mon("mew", [150], .legendary), mon("flab", [669], .common)]
        st.dexUnlocked = [
            1: DexUnlock(baseID: 1, rarity: .common, names: ["en": "Bulbasaur", "fr": "Bulbizarre"], isShiny: false),
            2: DexUnlock(baseID: 1, rarity: .common, names: ["en": "Ivysaur", "ko": "이상해풀"], isShiny: false),
            172: DexUnlock(baseID: 172, rarity: .rare, names: ["en": "Pichu"], isShiny: true),
            25: DexUnlock(baseID: 172, rarity: .rare, names: ["en": "Pikachu"], isShiny: true),
            150: DexUnlock(baseID: 150, rarity: .legendary, names: ["en": "Mewtwo"], isShiny: false),
            669: DexUnlock(baseID: 669, rarity: .common, names: ["en": "Flabébé"], isShiny: false),
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pc-search-\(UUID().uuidString).json")
        try? JSONEncoder().encode(st).write(to: url)
        return CompanionStore(provider: PCNoProvider(), fileURL: url)
    }

    private func ids(_ mons: [MonState]) -> [String] { mons.map(\.id) }

    func testDefaultIsMostRecentFirst() {
        XCTAssertEqual(CompanionStore.PCSortOption.pcDefault, .recentFirst)
        XCTAssertEqual(ids(store().filteredParty()), ["flab", "mew", "pika", "ivy"])
    }

    /// Tokens left until Lv.100 = the rarity's graduation total minus everything the mon has absorbed.
    /// Mewtwo (legendary, 6B, nothing yet) needs far more than Flabébé (common, 750M) even though both
    /// are Lv.1 — the level sort can't tell them apart, this one can.
    func testTokensToMaxLevel() {
        let s = store()
        let mons = Dictionary(uniqueKeysWithValues: s.party.map { ($0.id, $0) })
        XCTAssertEqual(mons["ivy"]?.tokensToMaxLevel, 0, "past its total clamps to 0, never negative")
        XCTAssertEqual(mons["pika"]?.tokensToMaxLevel, 2_500_000_000, "3B minus the 500M stage it already passed")
        XCTAssertEqual(mons["mew"]?.tokensToMaxLevel, 6_000_000_000)
        XCTAssertEqual(mons["flab"]?.tokensToMaxLevel, 750_000_000)
        XCTAssertEqual(ids(s.filteredParty(sort: .tokensToMaxDesc)), ["mew", "pika", "flab", "ivy"])
        XCTAssertEqual(ids(s.filteredParty(sort: .tokensToMaxAsc)), ["flab", "pika", "mew", "ivy"],
                       "fewest first among those still growing; mons already at max level go last")
    }

    /// Two mons at max level both need 0 — ties keep the PC's own order in both directions.
    func testTokensToMaxLevelTiesKeepPCOrder() {
        var st = CompanionState()
        st.party = ["a", "b"].map {
            MonState(id: $0, baseID: 1, pathIDs: [1], stageIndex: 0, usedAtStage: 800_000_000, rarity: .common, totalForms: 1)
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pc-search-\(UUID().uuidString).json")
        try? JSONEncoder().encode(st).write(to: url)
        let s = CompanionStore(provider: PCNoProvider(), fileURL: url)
        XCTAssertEqual(ids(s.filteredParty(sort: .tokensToMaxDesc)), ["a", "b"])
        XCTAssertEqual(ids(s.filteredParty(sort: .tokensToMaxAsc)), ["a", "b"])
    }

    func testSearchMatchesAnyReachedStageInAnyLanguageAndNumbers() {
        let s = store()
        XCTAssertEqual(ids(s.filteredParty(query: "bulbizarre")), ["ivy"], "an earlier stage, another language")
        XCTAssertEqual(ids(s.filteredParty(query: "이상해풀")), ["ivy"])
        XCTAssertEqual(ids(s.filteredParty(query: "#150")), ["mew"])
        XCTAssertEqual(ids(s.filteredParty(query: "flabebe")), ["flab"], "ignores accents")
        XCTAssertEqual(ids(s.filteredParty(query: "  ")), ids(s.filteredParty()), "a blank query filters nothing")
        XCTAssertTrue(s.filteredParty(query: "zzz").isEmpty)
    }

    /// A species name the mon will evolve into but hasn't reached is not a match.
    func testSearchIgnoresStagesNotReached() {
        var st = CompanionState()
        st.party = [MonState(id: "b", baseID: 1, pathIDs: [1], plannedPathIDs: [1, 2, 3], stageIndex: 0, usedAtStage: 0,
                             rarity: .common, totalForms: 3)]
        st.dexUnlocked = [3: DexUnlock(baseID: 1, rarity: .common, names: ["en": "Venusaur"], isShiny: false)]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pc-search-\(UUID().uuidString).json")
        try? JSONEncoder().encode(st).write(to: url)
        let s = CompanionStore(provider: PCNoProvider(), fileURL: url)
        XCTAssertTrue(s.filteredParty(query: "venusaur").isEmpty)
    }

    func testRarityAndShinyFilters() {
        let s = store()
        XCTAssertEqual(ids(s.filteredParty(rarity: .common)), ["flab", "ivy"], "default sort is most recent")
        XCTAssertEqual(ids(s.filteredParty(shinyOnly: true)), ["pika"])
        XCTAssertTrue(s.filteredParty(rarity: .legendary, shinyOnly: true).isEmpty, "filters combine")
    }

    /// Grade is the competitive tier of the mon's *current* species (Ivysaur's, not Bulbasaur's).
    /// A species the catalog doesn't rate has no grade and never matches a grade filter.
    func testGradeFilter() throws {
        func row(_ id: Int, _ tier: String) -> String {
            """
            {"id":\(id),"captureRate":45,"legendary":false,"mythical":false,"baseID":\(id),
             "types":["grass"],"smogonTier":"OU","tier":"\(tier)","role":"attacker","category":"special",
             "build":{"ability":"overgrow","nature":"timid","evs":{"hp":0,"attack":0,"defense":0,"specialAttack":252,
             "specialDefense":0,"speed":252},"moves":[53]},"source":{"kind":"auto"}}
            """
        }
        // Bulbasaur F, Ivysaur D, Pikachu C, Mewtwo S; Flabébé is unrated.
        let json = "{\"species\":[\(row(1, "F")),\(row(2, "D")),\(row(25, "C")),\(row(150, "S"))]}"
        let catalog = try CompetitiveDex(json: Data(json.utf8))
        let s = store()
        XCTAssertEqual(s.grade(of: s.party[0], catalog: catalog), .d, "the reached stage, not the base")
        XCTAssertNil(s.grade(of: s.party[3], catalog: catalog), "unrated species")
        XCTAssertEqual(ids(s.filteredParty(grade: .d, catalog: catalog)), ["ivy"])
        XCTAssertEqual(ids(s.filteredParty(grade: .s, catalog: catalog)), ["mew"])
        XCTAssertTrue(s.filteredParty(grade: .f, catalog: catalog).isEmpty, "Bulbasaur's F is not Ivysaur's grade")
        XCTAssertTrue(s.filteredParty(rarity: .common, grade: .c, catalog: catalog).isEmpty, "filters combine")
        XCTAssertEqual(ids(s.filteredParty(sort: .oldestFirst, catalog: catalog)), ["ivy", "pika", "mew", "flab"],
                       "no grade filter keeps unrated mons")
    }

    func testSorts() {
        let s = store()
        XCTAssertEqual(ids(s.filteredParty(sort: .oldestFirst)), ["ivy", "pika", "mew", "flab"])
        XCTAssertEqual(ids(s.filteredParty(sort: .recentFirst)), ["flab", "mew", "pika", "ivy"])
        XCTAssertEqual(ids(s.filteredParty(sort: .numberAsc)), ["ivy", "pika", "mew", "flab"])
        XCTAssertEqual(ids(s.filteredParty(sort: .numberDesc)), ["flab", "mew", "pika", "ivy"])
        XCTAssertEqual(ids(s.filteredParty(sort: .nameAsc)), ["flab", "ivy", "mew", "pika"])
        XCTAssertEqual(ids(s.filteredParty(sort: .nameDesc)), ["pika", "mew", "ivy", "flab"])
        XCTAssertEqual(ids(s.filteredParty(sort: .rarityDesc)), ["mew", "pika", "ivy", "flab"], "ties keep PC order")
        XCTAssertEqual(s.filteredParty(sort: .levelDesc).first?.id, "ivy", "the only mon with growth")
    }
}
