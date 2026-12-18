import Foundation
import Observation
import UserNotifications

/// 게임 상태의 출처. 설치 이후 토큰 사용량으로 포켓몬을 진화시키고, 최종체 + 추가 임계 도달 시
/// 도감(라인 전체)에 보존 + 새 알. 진화 트리/희귀도/이름은 PokeProviding 으로 런타임 주입.
@MainActor
@Observable
final class CompanionStore {
    private(set) var state = CompanionState()
    private(set) var displayState: CompanionStateKind = .egg
    private(set) var currentLine: EvoLine?
    private(set) var isHatching = false
    private var isRevealingDitto = false   // 메타몽 리빌 비동기 중복 방지(isHatching 자매)
    private(set) var justEvolvedTo: String?     // 이름(연출/문구)
    private(set) var justGraduated: String?
    private var eventUntil: Date?

    /// 부화/진화 연출 트리거 — seq 증가로 UI 가 감지, 팝오버가 닫혀 있었어도 다음 오픈에 1회 재생.
    enum Celebration: Equatable { case hatch(shiny: Bool), evolve, dittoReveal(shiny: Bool) }
    private(set) var celebration: Celebration?
    private(set) var celebrationSeq = 0
    private func fireCelebration(_ c: Celebration) { celebration = c; celebrationSeq += 1 }
    /// 연출 재생 후 UI 가 호출(1회성 보장).
    func consumeCelebration() { celebration = nil }

    /// 사탕 사용 시 "+XP" 순간 표시 — 진화 없이 부분 진행일 때도 피드백. seq 증가로 CompanionHeader 감지.
    private(set) var candyFeedbackSeq = 0
    private(set) var candyFeedbackAmount = 0
    /// "+XP" 표시 1회성 보장 — CompanionHeader 가 재생 후 호출한다. 소비하지 않으면 다른 탭에 갔다
    /// 홈으로 재진입할 때(CompanionHeader 재마운트) @State 가 초기화돼 같은 값이 다시 떠오른다(회귀).
    func consumeCandyFeedback() { candyFeedbackAmount = 0 }

    /// 민트 사용 시 "성격이 X로" 순간 표시 — 사탕 피드백과 동일 1회성 패턴(seq + consume).
    private(set) var mintFeedbackSeq = 0
    private(set) var mintFeedbackNature: PokemonNature?
    func consumeMintFeedback() { mintFeedbackNature = nil }

    private let provider: any PokeProviding
    private let clock: () -> Date
    private let fileURL: URL
    private var rng: any RandomNumberGenerator
    private let dittoDisguiseRollingEnabled: Bool
    /// 세션 내 활성 개체 교체 감지용. await 뒤 이전 개체의 결과가 새 개체를 덮지 않게 한다.
    private var activeGeneration = 0
    private var lastAutoSnapshotDate: Date?
    private(set) var availableSnapshots: [SaveSnapshot] = []

    init(provider: any PokeProviding = PokeAPIClient.shared,
         clock: @escaping () -> Date = Date.init,
         fileURL: URL? = nil,
         rng: any RandomNumberGenerator = SystemRandomNumberGenerator(),
         dittoDisguiseRollingEnabled: Bool = AppEnv.isBundledApp) {
        self.provider = provider
        self.clock = clock
        self.fileURL = fileURL ?? Self.defaultURL()
        self.rng = rng
        self.dittoDisguiseRollingEnabled = dittoDisguiseRollingEnabled
        load()
        refreshSnapshots()
        if state.trainingSlotID != nil { displayState = .idle }
    }

    static func defaultURL() -> URL {
        // 상태 파일 위치. 기본은 Application Support/PokeTokenBar. `PTB_STATE_DIR` 환경변수가 있으면
        // 그 디렉토리를 쓴다 — 개발/QA 격리용(실제 companion 상태를 건드리지 않고 데모 상태로 실행).
        // 프로덕션은 이 변수가 없어 무영향.
        // 공백만 있는 값은 무시(URL(fileURLWithPath:)가 CWD 상대경로로 해석되는 것 방지).
        let override = (ProcessInfo.processInfo.environment["PTB_STATE_DIR"] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let dir: URL
        if !override.isEmpty {
            dir = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("PokeTokenBar")
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("companion-state.json")
    }

    // MARK: PC / 훈련 슬롯

    /// PC 안에서 지금 토큰 사용량을 받는 개체의 인덱스. 없음 = 알 인큐베이션 중.
    private var trainingIndex: Int? { state.party.firstIndex(where: { $0.id == state.trainingSlotID }) }
    /// 지금 훈련 중인 개체 — 예전 `state.active` 가 하던 "그 하나의 포켓몬" 역할을 이어받는다.
    /// 메뉴바 아이콘·플로팅 펫은 스프라이트를 하나만 보여줄 수 있으므로(플랫폼 제약), 이 개체가
    /// 곧 "화면에 표시되는 그 포켓몬"이기도 하다 — 아래 파생값들이 전부 이 프로퍼티 하나로 수렴한다.
    var trainingMon: MonState? { trainingIndex.map { state.party[$0] } }
    /// PC 목록 — 소유한 모든 개체(훈련 중인 개체 포함).
    var party: [MonState] { state.party }
    /// 훈련 중인 개체를 제자리에서 변경 — 대상이 없으면 no-op(nil 반환).
    @discardableResult
    private func mutateTraining<T>(_ body: (inout MonState) -> T) -> T? {
        guard let idx = trainingIndex else { return nil }
        return body(&state.party[idx])
    }

    // MARK: 파생값 (UI)

    var language: AppLanguage { state.language }
    func setLanguage(_ lang: AppLanguage) { state.language = lang; save() }
    /// 앱 전체 UI 문자열 — language 변경 시 자동 재렌더.
    var l: L { L(language) }

    var hasActive: Bool { trainingMon != nil }
    var rarity: Rarity? { trainingMon?.rarity }
    var currentIsShiny: Bool {
        // 대표 종이 고정돼 있으면 그 종의 이로치 보유 여부를 따른다 — 개체가 아니라 종 단위 선택이라
        // 훈련 중인 개체의 이로치와는 무관하다.
        if let rep = state.representativeSpeciesID { return ownsShinyForm(speciesID: rep, form: state.representativeForm) }
        return trainingIsShiny
    }
    /// Shiny state of the Pokémon actually being trained, ignoring the menu-bar pin. The Home card and
    /// dex unlocks describe *this* Pokémon, so they must not pick up the pinned species' shininess.
    var trainingIsShiny: Bool {
        guard let a = trainingMon else { return false }
        if a.dittoDisguise != nil && !a.dittoRevealed { return false }   // 위장 중엔 이로치 숨김(리빌 때 공개)
        return a.isShiny
    }
    var currentNature: PokemonNature? { trainingMon?.nature }
    var currentLevel: Int? { trainingMon?.level }

    // 알 인큐베이션 (훈련 슬롯 없을 때)
    var isEgg: Bool { trainingMon == nil }
    var eggStarted: Bool { state.eggUsage > 0 }
    var eggProgress: Double { min(1, max(0, Double(state.eggUsage) / Double(PokemonBalance.eggHatchThreshold))) }
    var eggTokensToHatch: Int { max(0, PokemonBalance.eggHatchThreshold - state.eggUsage) }

    var displayName: String {
        guard let a = trainingMon, let line = currentLine else { return "Token Egg" }
        return formDisplayName(line.localizedName(a.currentID, state.language), speciesID: a.currentID, form: a.form)
    }

    /// `name` with the form label appended where the form needs naming ("Unown B", "Burmy (Sandy Cloak)").
    func formDisplayName(_ name: String, speciesID: Int, form: PokemonForm?) -> String {
        PokemonForm.displayName(name, speciesID: speciesID, form: form, language: state.language)
    }

    /// Form of the Pokémon being trained, resolved for its current stage.
    var trainingForm: PokemonForm? {
        guard let a = trainingMon else { return nil }
        return PokemonForm.resolved(speciesID: a.currentID, form: a.form)
    }

    /// Form the menu bar draws: the pinned appearance, otherwise the trained Pokémon's.
    var currentForm: PokemonForm? {
        if let rep = state.representativeSpeciesID { return PokemonForm.resolved(speciesID: rep, form: state.representativeForm) }
        return trainingForm
    }

    /// Collected forms of a species in catalogue order. Empty for species without forms.
    func collectedForms(speciesID: Int) -> [PokemonForm] {
        let owned = state.collectedForms(speciesID: speciesID)
        return PokemonForm.forms(speciesID: speciesID).filter { owned.contains($0) }
    }

    /// Whether this exact appearance has been owned shiny (a disguised Ditto's shine stays hidden).
    func ownsShinyForm(speciesID: Int, form: PokemonForm?) -> Bool {
        guard PokemonForm.hasForms(speciesID: speciesID) else { return state.ownsShinySpecies(speciesID) }
        let form = PokemonForm.resolved(speciesID: speciesID, form: form)
        if state.dex.contains(where: { $0.isShiny && $0.chainOrder.contains(speciesID)
            && PokemonForm.resolved(speciesID: speciesID, form: $0.form) == form }) { return true }
        return state.party.contains { mon in
            mon.isShiny && !(mon.dittoDisguise != nil && !mon.dittoRevealed)
                && mon.reachedPathIDs.contains(speciesID)
                && PokemonForm.resolved(speciesID: speciesID, form: mon.form) == form
        }
    }
    /// 메뉴바가 그릴 종. 대표 종이 고정돼 있으면 그것, 아니면 훈련 중인 개체(없으면 알 → nil).
    /// 메뉴바 스프라이트와 애니메이션이 전부 이 한 지점을 지나므로 고정도 여기 한 곳에서 끝난다.
    var currentSpeciesID: Int? { state.representativeSpeciesID ?? trainingMon?.currentID }

    /// The species being trained, ignoring the menu-bar pin — what the Home card shows next to the
    /// trained Pokémon's name, level and progress.
    var trainingSpeciesID: Int? { trainingMon?.currentID }

    /// 고정된 대표 종(없으면 nil) — UI 가 "고정 중" 상태를 표시·해제할 때 읽는다.
    var representativeSpeciesID: Int? { state.representativeSpeciesID }
    var representativeForm: PokemonForm? { state.representativeForm }

    /// 대표 종 고정. 보유하지 않은 종은 무시한다 — 도감에서만 고르게 되어 있지만, 고정 지점에서
    /// 한 번 더 막아야 손편집 세이브나 향후 호출부가 유령 종을 메뉴바에 남길 수 없다.
    @discardableResult
    func setRepresentative(_ speciesID: Int, form: PokemonForm? = nil) -> Bool {
        guard state.ownsSpecies(speciesID) else { return false }
        // Only an appearance this save has collected. Without one named, the first collected form.
        let collected = collectedForms(speciesID: speciesID)
        let form = form.flatMap { PokemonForm.resolved(speciesID: speciesID, form: $0) } ?? collected.first
        if let form, !collected.contains(form) { return false }
        state.representativeSpeciesID = speciesID
        state.representativeForm = form
        save()
        return true
    }

    /// 고정 해제 — 메뉴바가 다시 훈련 중인 개체를 따라간다.
    func clearRepresentative() {
        guard state.representativeSpeciesID != nil else { return }
        state.representativeSpeciesID = nil
        state.representativeForm = nil
        save()
    }
    var isFinalStage: Bool {
        guard let a = trainingMon, let line = currentLine else { return false }
        return line.tree.node(withID: a.currentID)?.children.isEmpty ?? true
    }
    var stageText: String {
        guard let a = trainingMon else { return "" }
        return isFinalStage ? l.finalForm : l.stage(a.stageIndex + 1, a.totalForms)
    }
    var threshold: Int {
        guard let a = trainingMon else { return 1 }
        return PokemonBalance.phaseThreshold(rarity: a.rarity, totalForms: a.totalForms, stageIndex: a.stageIndex)
    }
    var progress: Double {
        guard let a = trainingMon, threshold > 0 else { return 0 }
        return min(1, max(0, Double(a.usedAtStage) / Double(threshold)))
    }
    var tokensToNext: Int { guard let a = trainingMon else { return 0 }; return max(0, threshold - a.usedAtStage) }

    /// 홈 화면 상태 한 줄 — PC 상세 화면(훈련 중인 개체를 볼 때)도 같은 문구를 쓴다.
    var statusLine: String {
        switch displayState {
        case .egg:     return l.statusEgg
        case .idle:    return l.statusIdle
        case .working: return l.statusWorking
        case .focus:   return l.statusFocus
        case .tired:   return l.statusTired
        case .sleep:   return l.statusSleep
        case .levelUp: return justEvolvedTo.map { l.statusEvolved($0) } ?? l.statusGrew
        }
    }

    /// 진화 라인 표시용: 실현된 경로 + 다음 단계 미리보기.
    /// 유일하게 이어지는 단계 뒤에 분기가 있으면, 그 확정 접두어와 하나의 미지 항목을 함께 보여 준다.
    /// 분기 후보는 부화 시 계획됐더라도 실제 진화 전까지 하나의 미지 항목으로 숨긴다.
    var lineNodes: [EvoLineItem] {
        guard let a = trainingMon, let line = currentLine else { return [] }
        return Self.lineItems(pathIDs: a.pathIDs, stageIndex: a.stageIndex, currentID: a.currentID, line: line)
    }

    static func realizedLineItems(pathIDs: [Int], stageIndex: Int) -> [EvoLineItem] {
        pathIDs.enumerated().map { i, id in
            EvoLineItem(.species(id), i == stageIndex ? .current : .done)
        }
    }

    /// realizedLineItems + 다음 미확정 단계(분기가 있으면 .mystery) — lineNodes(훈련 중 전용)와
    /// PC 상세 화면(임의 개체) 이 같은 라인 계산을 공유한다.
    static func lineItems(pathIDs: [Int], stageIndex: Int, currentID: Int, line: EvoLine) -> [EvoLineItem] {
        var out = realizedLineItems(pathIDs: pathIDs, stageIndex: stageIndex)
        guard let current = line.tree.node(withID: currentID) else { return out }
        var node = current
        var guaranteedPrefix: [EvoNode] = []
        while node.children.count == 1, let child = node.children.first {
            guaranteedPrefix.append(child)
            node = child
        }
        if node.children.count > 1 {
            out += guaranteedPrefix.map { EvoLineItem(.species($0.speciesID), .future) }
            out.append(EvoLineItem(.mystery, .future))
        } else {
            out += guaranteedPrefix.map { EvoLineItem(.species($0.speciesID), .future) }
        }
        return out
    }
    /// 포획 로그 — 파티에 합류한 모든 개체(알/거래) 1행씩. 훈련 중인 개체도 합류 시점에 이미 실제
    /// 행을 갖고 있으므로(hatch/거래), 예전처럼 화면용 항목을 합성할 필요가 없다.
    var dexEntries: [DexEntry] { state.dex }

    /// 이 로그 행이 지금 훈련 중인 개체를 가리키는지 — caughtAt 없는 구버전 졸업 항목과 혼동하지 않는다.
    func isTrainingLogEntry(_ entry: DexEntry) -> Bool {
        entry.monID != nil && entry.monID == state.trainingSlotID
    }

    /// 포획 로그 표시 순서 — 합류 시각 최신순. caughtAt 이 없는 구버전 항목은 .distantPast 로 묶여
    /// 맨 뒤에 온다(그들끼리의 순서는 미정).
    /// Resolves the primary localized name of an individual final species for sorting and display.
    func dexEntryName(_ entry: DexEntry) -> String {
        let targetID = entry.finalID
        if let stored = entry.names?[targetID], let localized = state.language.resolveName(stored) {
            return localized
        }
        for id in entry.chainOrder.reversed() {
            if let stored = entry.names?[id], let localized = state.language.resolveName(stored) {
                return localized
            }
        }
        return "#\(targetID)"
    }

    /// The one search rule shared by the Pokédex grid and the Catch Log, so the two screens cannot
    /// drift apart. A query matches a Pokédex number (`25` or `#25`) or part of any stored name
    /// in any language, ignoring case and diacritics ("flabebe" finds Flabébé).
    struct DexSearchMatcher: Sendable {
        private let query: String
        private let number: Int?

        /// `nil` for a blank query, which filters nothing out.
        init?(_ rawQuery: String) {
            let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            query = trimmed
            number = Int(trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed)
        }

        func matches(_ species: DexSpecies) -> Bool {
            matches(ids: [species.id], names: [species.name] + (species.names.map { Array($0.values) } ?? []))
        }

        /// An individual matches through any species of its chain, like its evolution line in the log row.
        func matches(_ entry: DexEntry) -> Bool {
            matches(ids: [entry.baseID, entry.finalID] + entry.chainOrder,
                    names: entry.names?.values.flatMap(\.values) ?? [])
        }

        /// A PC member matches through any stage it has reached, by number or by any stored name.
        func matches(_ mon: MonState, names: [String]) -> Bool {
            matches(ids: mon.reachedPathIDs, names: names)
        }

        private func matches(ids: [Int], names: [String]) -> Bool {
            if let number, ids.contains(number) { return true }
            // Partial numbers keep working: "25" also finds #125, "#25" finds #25 and #250.
            if ids.contains(where: { "#\($0)".contains(query) }) { return true }
            return names.contains { $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    /// Filters and sorts a Pokédex list. Runs over whichever list the grid shows ("Show all" pads
    /// it with species not met yet), so search and sort work in both views (upstream #329).
    func filteredDexSpecies(_ species: [DexSpecies], query: String = "", rarity: Rarity? = nil,
                            shinyOnly: Bool = false, sort: DexSortOption = .numberAsc) -> [DexSpecies] {
        var result = species
        if let rarity { result = result.filter { $0.rarity == rarity } }
        if shinyOnly { result = result.filter { $0.isShiny } }
        if let matcher = DexSearchMatcher(query) { result = result.filter { matcher.matches($0) } }
        return sortDexSpecies(result, by: sort)
    }

    /// Sorts DexSpecies by the given option.
    func sortDexSpecies(_ species: [DexSpecies], by sort: DexSortOption) -> [DexSpecies] {
        switch sort {
        case .numberAsc:
            return species.sorted { $0.id < $1.id }
        case .numberDesc:
            return species.sorted { $0.id > $1.id }
        case .nameAsc:
            return species.sorted {
                let cmp = $0.name.localizedCompare($1.name)
                return cmp == .orderedAscending ? true : (cmp == .orderedSame ? $0.id < $1.id : false)
            }
        case .nameDesc:
            return species.sorted {
                let cmp = $0.name.localizedCompare($1.name)
                return cmp == .orderedDescending ? true : (cmp == .orderedSame ? $0.id < $1.id : false)
            }
        case .rarityDesc:
            return species.sorted {
                if $0.rarity.sortRank != $1.rarity.sortRank {
                    return $0.rarity.sortRank > $1.rarity.sortRank
                }
                return $0.id < $1.id
            }
        }
    }

    /// A PC member's competitive grade (S–F): the tier of the species it *currently* is, from the
    /// bundled catalog — the same number the Pokédex's Battle info shows for that species. Nil for a
    /// species the catalog doesn't rate (or when the catalog failed to load).
    func grade(of mon: MonState, catalog: CompetitiveDex = .shared) -> CompetitiveTier? {
        catalog.entries[mon.currentID]?.tier
    }

    /// Filters and sorts the PC — the same search rule, shiny toggle and rarity chips as the Pokédex and
    /// Catch Log, plus a grade filter. Names come from the Pokédex's saved names for each reached stage,
    /// in every language. `catalog` is injectable so tests don't depend on the bundled ratings.
    func filteredParty(query: String = "", rarity: Rarity? = nil, grade: CompetitiveTier? = nil,
                       shinyOnly: Bool = false, sort: PCSortOption = .pcDefault,
                       catalog: CompetitiveDex = .shared) -> [MonState] {
        var result = state.party
        if let rarity { result = result.filter { $0.rarity == rarity } }
        if let grade { result = result.filter { self.grade(of: $0, catalog: catalog) == grade } }
        if shinyOnly { result = result.filter(\.isShiny) }
        if let matcher = DexSearchMatcher(query) {
            result = result.filter { mon in
                let names = mon.reachedPathIDs.flatMap { state.dexUnlocked[$0]?.names.map { Array($0.values) } ?? [] }
                return matcher.matches(mon, names: names)
            }
        }
        return sortParty(result, by: sort)
    }

    /// Sorts PC members. `.oldestFirst` is the PC's own order (the order they joined); every other
    /// sort falls back to it on ties, so equal mons never swap places between renders.
    func sortParty(_ party: [MonState], by sort: PCSortOption) -> [MonState] {
        let joined = Dictionary(uniqueKeysWithValues: state.party.enumerated().map { ($0.element.id, $0.offset) })
        func tie(_ a: MonState, _ b: MonState) -> Bool { (joined[a.id] ?? 0) < (joined[b.id] ?? 0) }
        switch sort {
        case .oldestFirst: return party.sorted(by: tie)
        case .recentFirst: return party.sorted { tie($1, $0) }
        case .levelDesc: return party.sorted { $0.level != $1.level ? $0.level > $1.level : tie($0, $1) }
        case .tokensToMaxDesc, .tokensToMaxAsc:
            // Mons already at max level (0 left) go last either way — "fewest" means closest to done,
            // and a finished mon has nothing left to watch.
            let most = sort == .tokensToMaxDesc
            return party.sorted {
                let a = $0.tokensToMaxLevel, b = $1.tokensToMaxLevel
                if (a == 0) != (b == 0) { return b == 0 }
                return a != b ? (most ? a > b : a < b) : tie($0, $1)
            }
        case .numberAsc: return party.sorted { $0.currentID != $1.currentID ? $0.currentID < $1.currentID : tie($0, $1) }
        case .numberDesc: return party.sorted { $0.currentID != $1.currentID ? $0.currentID > $1.currentID : tie($0, $1) }
        case .nameAsc, .nameDesc:
            let ascending = sort == .nameAsc
            return party.sorted {
                let cmp = speciesName($0.currentID).localizedCompare(speciesName($1.currentID))
                if cmp == .orderedSame { return tie($0, $1) }
                return (cmp == .orderedAscending) == ascending
            }
        case .rarityDesc:
            return party.sorted { $0.rarity.sortRank != $1.rarity.sortRank ? $0.rarity.sortRank > $1.rarity.sortRank : tie($0, $1) }
        }
    }

    /// Filters and sorts the catch log (upstream #329).
    func filteredDexEntries(query: String = "", rarity: Rarity? = nil, shinyOnly: Bool = false,
                            sort: CatchLogSortOption = .recentFirst) -> [DexEntry] {
        var result = dexEntries
        if let rarity { result = result.filter { $0.rarity == rarity } }
        if shinyOnly { result = result.filter { $0.isShiny } }
        if let matcher = DexSearchMatcher(query) { result = result.filter { matcher.matches($0) } }
        return sortDexEntries(result, by: sort)
    }

    /// Sorts DexEntry records by the given option.
    func sortDexEntries(_ entries: [DexEntry], by sort: CatchLogSortOption) -> [DexEntry] {
        switch sort {
        case .recentFirst:
            let active = entries.first(where: { isTrainingLogEntry($0) })
            let graduated = entries.filter { !isTrainingLogEntry($0) }.sorted {
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 > d1 }
                return $0.id < $1.id
            }
            return (active.map { [$0] } ?? []) + graduated
        case .oldestFirst:
            let active = entries.first(where: { isTrainingLogEntry($0) })
            let graduated = entries.filter { !isTrainingLogEntry($0) }.sorted {
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 < d1 }
                return $0.id < $1.id
            }
            return graduated + (active.map { [$0] } ?? [])
        case .numberAsc:
            return entries.sorted {
                if $0.finalID != $1.finalID {
                    return $0.finalID < $1.finalID
                }
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 > d1 }
                return $0.id < $1.id
            }
        case .numberDesc:
            return entries.sorted {
                if $0.finalID != $1.finalID {
                    return $0.finalID > $1.finalID
                }
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 > d1 }
                return $0.id < $1.id
            }
        case .nameAsc:
            return entries.sorted {
                let name1 = dexEntryName($0)
                let name2 = dexEntryName($1)
                let cmp = name1.localizedCompare(name2)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 > d1 }
                return $0.id < $1.id
            }
        case .nameDesc:
            return entries.sorted {
                let name1 = dexEntryName($0)
                let name2 = dexEntryName($1)
                let cmp = name1.localizedCompare(name2)
                if cmp != .orderedSame {
                    return cmp == .orderedDescending
                }
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 > d1 }
                return $0.id < $1.id
            }
        case .rarityDesc:
            return entries.sorted {
                if $0.rarity.sortRank != $1.rarity.sortRank {
                    return $0.rarity.sortRank > $1.rarity.sortRank
                }
                let d0 = $0.caughtAt ?? .distantPast
                let d1 = $1.caughtAt ?? .distantPast
                if d0 != d1 { return d0 > d1 }
                return $0.id < $1.id
            }
        }
    }

    var dexEntriesSorted: [DexEntry] {
        state.dex.sorted { ($0.caughtAt ?? .distantPast) > ($1.caughtAt ?? .distantPast) }
    }

    /// 희귀도별 포획 로그 개수(요약 헤더용) — 개체 수 기준. 도감(종 단위)은 dexSpecies 를 쓴다.
    func dexCount(_ rarity: Rarity) -> Int { dexEntries.lazy.filter { $0.rarity == rarity }.count }

    enum DexSortOption: String, CaseIterable, Identifiable, Sendable {
        case numberAsc
        case numberDesc
        case nameAsc
        case nameDesc
        case rarityDesc

        var id: String { rawValue }
    }

    /// Case order is the sort menu's order.
    enum PCSortOption: String, CaseIterable, Identifiable, Sendable {
        case recentFirst
        case oldestFirst
        case levelDesc
        case tokensToMaxDesc
        case tokensToMaxAsc
        case numberAsc
        case numberDesc
        case nameAsc
        case nameDesc
        case rarityDesc

        /// What the PC opens with — the view's initial sort and `filteredParty`'s default.
        static let pcDefault: PCSortOption = .recentFirst

        var id: String { rawValue }
    }

    enum CatchLogSortOption: String, CaseIterable, Identifiable, Sendable {
        case recentFirst
        case oldestFirst
        case numberAsc
        case numberDesc
        case nameAsc
        case nameDesc
        case rarityDesc

        var id: String { rawValue }
    }

    /// 도감 한 칸 — 종 1개로 접힌 영구 수집 기록. 같은 라인을 여러 번 키워도 종은 한 칸이다.
    /// **종 정보만 담는다** — 성격·획득 횟수처럼 개체에 딸린 것은 포획 로그가 개체 단위로 보여준다.
    struct DexSpecies: Identifiable, Sendable {
        let id: Int                     // speciesID = 도감 번호(정렬 키)
        let name: String
        let rarity: Rarity
        let isShiny: Bool               // 이 종을 이로치로 보유한 적이 있는가
        let baseID: Int                 // 이 종이 속한 진화라인의 시작점 — 도감 개요의 진화 라인 조회용
        /// False only for a "Show all" placeholder — a species the player has never met.
        var isSeen = true
        /// Every stored localized name, so search matches any language.
        var names: [String: String]? = nil
    }

    /// The dex list, optionally padded out to every species in the bundled catalog ("Show all").
    /// Met species keep their own entry (stored name, shiny flag); the rest become greyed
    /// placeholders rated from the catalog, named "#id" until `catalogSpeciesName` resolves them.
    /// An empty catalog (resource failed to load) falls back to the met species alone.
    nonisolated static func dexList(seen: [DexSpecies], includingUnseen: Bool,
                                    catalog: CompetitiveDex) -> [DexSpecies] {
        guard includingUnseen, !catalog.entries.isEmpty else { return seen }
        let byID = Dictionary(seen.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return catalog.all.map { entry in
            byID[entry.id] ?? DexSpecies(id: entry.id, name: "#\(entry.id)",
                                         rarity: catalog.rarity(of: entry.id) ?? .common,
                                         isShiny: false, baseID: entry.baseID, isSeen: false)
        }
    }

    /// 도감 목록 — 영구 언락된 종만, 도감 번호 오름차순. `state.dexUnlocked` 는 개체가 그 종에 도달한
    /// 순간(부화·진화) 영속되고, 그 개체를 나중에 잃어도(거래) 지워지지 않는다.
    var dexSpecies: [DexSpecies] {
        state.dexUnlocked.sorted { $0.key < $1.key }.map { id, u in
            DexSpecies(id: id, name: u.names.flatMap { state.language.resolveName($0) } ?? "#\(id)",
                       rarity: u.rarity, isShiny: u.isShiny, baseID: u.baseID, names: u.names)
        }
    }

    /// Display name for a species — reads the same dex-unlock name cache as dexSpecies, so it's free
    /// (no network): anything owned has already unlocked its species and cached names there. Falls
    /// back to "#id" only for the placeholder case (shouldn't happen for anything actually owned).
    func speciesName(_ speciesID: Int) -> String {
        state.dexUnlocked[speciesID]?.names.flatMap { state.language.resolveName($0) } ?? "#\(speciesID)"
    }

    /// Name for any species, met or not. Owned species read the saved name (no network); the rest
    /// come from PokéAPI, so the app bundles no Pokémon names. Offline falls back to "#id".
    func catalogSpeciesName(_ speciesID: Int) async -> String {
        let known = speciesName(speciesID)
        guard known.hasPrefix("#"), let names = try? await provider.speciesNames(speciesID: speciesID),
              let name = state.language.resolveName(names) else { return known }
        return name
    }

    /// Same value as `speciesName` when the species is already known (free, no network); otherwise
    /// resolves it live via `line(baseID:)`. Needed for a trade counterpart's Pokémon — accepting a
    /// trade doesn't require having ever seen that species before, unlike everything else this app
    /// shows a name for (always something owned, hence already dex-unlocked).
    func resolvedSpeciesName(baseID: Int, currentID: Int) async -> String {
        let known = speciesName(currentID)
        guard known.hasPrefix("#"), let line = await line(baseID: baseID) else { return known }
        return line.localizedName(currentID, state.language)
    }

    /// 이름이 없는 구버전 졸업 항목의 체인 이름을 채운다(도감 격자 진입 시 1회).
    ///
    /// 격자는 저장된 이름만 읽으므로 백필이 없으면 칸이 종 번호(`#41`)로 남는다. 포획 로그는 행이
    /// 뜰 때 행 단위로 같은 일을 해 왔지만, 로그를 한 번도 안 열면 격자는 계속 번호다.
    /// 라인 조회는 `PokeAPIClient` 가 base 단위로 캐시하므로 같은 라인이 여러 항목이어도 네트워크는 1회.
    /// 오프라인이면 `dexResolveChainNames` 가 저장 없이 폴백만 돌려주므로 다음 진입에서 다시 시도한다.
    func backfillMissingDexNames() async {
        for entry in state.dex where entry.names == nil {
            _ = await dexResolveChainNames(entry)   // 성공분만 내부에서 state.dex 에 저장
        }
        // 영구 도감 언락(마이그레이션으로 생긴 항목 등)도 같은 방식으로 백필한다.
        for (id, unlock) in state.dexUnlocked where unlock.names == nil {
            guard let line = try? await provider.line(baseSpeciesID: unlock.baseID),
                  let names = line.names[id] else { continue }
            state.dexUnlocked[id]?.names = names
            save()
        }
    }

    /// 도감 항목 진화 체인 각 종의 이름(speciesID → 현재 언어 이름). 저장돼 있으면 즉시(네트워크 0),
    /// 없으면 nil(뷰가 async 조회로 폴백).
    func dexStoredChainNames(_ entry: DexEntry) -> [Int: String]? {
        guard let names = entry.names, !names.isEmpty else { return nil }
        return names.compactMapValues { state.language.resolveName($0) }
    }

    /// 이름 미저장(구버전) 항목용 — line 을 1회 조회해 체인 전 종의 다국어 이름을 얻고 항목에 백필한다
    /// (다음부터 네트워크 0). 저장돼 있으면 그대로(fetch 없음). 오프라인이면 종 번호(#id)로 폴백.
    /// 반환은 chainOrder 전 종을 채운 [speciesID: 현재 언어 이름].
    func dexResolveChainNames(_ entry: DexEntry) async -> [Int: String] {
        if let stored = dexStoredChainNames(entry) { return stored }
        guard let line = try? await provider.line(baseSpeciesID: entry.baseID) else {
            return Dictionary(uniqueKeysWithValues: entry.chainOrder.map { ($0, "#\($0)") })
        }
        let chainNames = Dictionary(uniqueKeysWithValues:
            entry.chainOrder.compactMap { id in line.names[id].map { (id, $0) } })
        if !chainNames.isEmpty, let idx = state.dex.firstIndex(where: { $0.id == entry.id }) {
            state.dex[idx].names = chainNames   // 백필 저장
            save()
        }
        return Dictionary(uniqueKeysWithValues: entry.chainOrder.map { id in
            (id, chainNames[id].flatMap { state.language.resolveName($0) } ?? "#\(id)")
        })
    }

    /// 임의 개체의 진화 라인 — PC 상세 화면용(훈련 중이 아니어도). provider 가 base 단위로
    /// 캐시하므로 같은 라인을 여러 번 열어도 네트워크는 1회(currentLine 과 별개 — 훈련 대상을 바꾸지 않는다).
    func line(baseID: Int) async -> EvoLine? {
        try? await provider.line(baseSpeciesID: baseID)
    }

    /// 임의 개체의 기준 능력치 — PC 상세 화면 스탯 표시용. provider 가 종 id 단위로 캐시하므로
    /// 같은 종을 여러 번 열어도 네트워크는 1회. 실패(오프라인 등)는 nil — 스탯 섹션만 안 뜬다.
    func baseStats(speciesID: Int) async -> BaseStats? {
        try? await provider.baseStats(speciesID: speciesID)
    }

    /// 특성 슬러그의 현재 언어 표시명 — PC 상세 화면용. 실패/미상(nil 슬러그)이면 nil(화면은 그냥 안 그림).
    func abilityName(_ slug: String?) async -> String? {
        guard let slug else { return nil }
        guard let names = try? await provider.abilityNames(slug: slug) else { return nil }
        return state.language.resolveName(names)
    }

    /// 도감 설명 — 도감 종 개요 화면용. 실패면 nil(화면은 그냥 그 줄을 안 그림).
    func flavorText(speciesID: Int) async -> String? {
        guard let texts = try? await provider.flavorText(speciesID: speciesID) else { return nil }
        return state.language.resolveName(texts)
    }

    /// 분류(예: "쥐 포켓몬") — 도감 종 개요 화면용. 실패면 nil(화면은 그냥 그 줄을 안 그림).
    func genus(speciesID: Int) async -> String? {
        guard let genera = try? await provider.genus(speciesID: speciesID) else { return nil }
        return state.language.resolveName(genera)
    }

    // MARK: 갱신 (AppDelegate 가 UsageStore 값으로 호출)

    func update(todayTokensByProvider: [String: Int], todayDate: String, monthTotal: Int,
                burnTier: BurnTier, limitWarning: Bool, hasUsageData: Bool) {
        let todayTokens = todayTokensByProvider.values.reduce(0, +)
        // `hasUsageData`는 표시용 snapshot 존재 여부이고, 이 map은 오늘 날짜가 확인된
        // provider 데이터만 담는다. stale snapshot이나 today == nil carrier만 있는 refresh는
        // ledger의 기준점을 움직일 수 있는 관측으로 취급하지 않는다.
        let hasCurrentProviderData = hasUsageData && !todayTokensByProvider.isEmpty
        if !state.installBaselineSet {
            // 설치 기준선 — 실제 데이터가 도착한 시점의 today 를 baseline 으로(이전 사용량 미카운트).
            // 데이터 도착 전(기동 직후 빈 새로고침)에는 잡지 않는다.
            guard hasCurrentProviderData else {
                // 세이브 불러오기가 baseline 판정을 이 경로에 넘겼을 수 있다(SaveTransfer.rebasedForThisDevice).
                // 그 경우 개체는 이미 들어와 있으므로 알로 표시하면 안 되고, 진화 라인 로드도 계속 재시도해야
                // 한다 — 새 Mac 은 AI CLI 를 처음 쓸 때까지 hasUsageData 가 false 라 여기서 막히면 그날 내내
                // 알로 보인다(재시작해도 동일).
                displayState = state.trainingSlotID == nil ? .egg : .idle
                kickLineLoadIfNeeded()
                return
            }
            state.installBaselineSet = true
            state.claimedTodayTokensByProvider = todayTokensByProvider
            state.lastDate = todayDate
            save()
        } else {
            // `today == nil` carrier만 남거나 파싱이 실패한 refresh는 현재 map이 비어 있을 수
            // 있다. 그런 관측으로 날짜·ledger를 움직이면 다음 정상 snapshot을 당일 전체 신규
            // 사용량으로 오인할 수 있으므로, 유효한 사용량이 있는 refresh만 ledger를 갱신한다.
            if hasCurrentProviderData {
                let dateChanged = todayDate != state.lastDate
                if state.claimedTodayTokensByProvider == nil {
                    // 구버전 세이브에는 aggregate high-water mark만 있어 프로바이더별로 분해할 수 없다.
                    // 첫 유효 관측을 새 장부의 기준점으로만 저장해 과거 사용량을 소급 지급하지 않는다.
                    state.claimedTodayTokensByProvider = todayTokensByProvider
                    state.lastDate = todayDate
                    AppLog.write("companion provider ledger seeded date=\(todayDate) providers=\(todayTokensByProvider.keys.sorted().joined(separator: ","))")
                } else if dateChanged {
                    // 일자별 snapshot은 서로 비교할 수 없다. 새 날짜에는 이전 날짜의 ledger를
                    // 기준으로 삼지 않고, 현재 날짜의 누적값 전체를 새 날짜 사용량으로 적립한다.
                    // 단, 위의 nil migration 경로는 구버전 aggregate를 분해할 수 없으므로 seed만 한다.
                    //
                    // 이전 날짜에 이미 알려진 provider가 첫 새로고침에서 빠질 수 있다(오늘 데이터
                    // 없음, stale 응답, 일시 실패). 그 provider를 아예 ledger에서 제거하면 같은
                    // 날짜에 복구될 때 현재 누적값을 "이미 적립한 값"으로 seed해 사용량이 누락된다.
                    // 이전 날짜의 숫자는 비교에 사용할 수 없으므로, 알려진 provider의 새 날짜 기준을
                    // 0으로 열어 둔다. 이후 복구된 현재 날짜 값은 그 날짜의 실제 사용량으로 적립되고,
                    // 같은 날짜의 부분 응답에서는 이 기준을 그대로 보존한다.
                    state.lastDate = todayDate
                    var newLedger = Dictionary(uniqueKeysWithValues:
                        state.claimedTodayTokensByProvider!.keys.map { ($0, 0) })
                    for (providerID, current) in todayTokensByProvider {
                        newLedger[providerID] = current
                    }
                    state.claimedTodayTokensByProvider = newLedger
                    let delta = todayTokensByProvider.values.reduce(0, +)
                    if delta > 0 {
                        state.usedSinceInstall += delta
                        if state.trainingSlotID == nil {
                            state.eggUsage += delta
                        } else {
                            applyUsage(delta)
                        }
                        applyHyperTrainProgress(delta)
                        applyDayCareProgress(delta)
                    }
                } else {
                    var ledger = state.claimedTodayTokensByProvider ?? [:]
                    var delta = 0
                    for (providerID, current) in todayTokensByProvider {
                        guard let previous = ledger[providerID] else {
                            // 새로 관측된 프로바이더의 과거 로그를 소급하지 않는다. 이후 refresh부터
                            // 해당 프로바이더의 증가분을 추적할 수 있도록 현재 값을 seed한다.
                            ledger[providerID] = current
                            continue
                        }
                        if current < previous {
                            // 전체 합계가 아니라 해당 프로바이더의 line만 rebase한다. 다른 프로바이더가
                            // 이번 refresh에서 보고하지 않았거나 carrier snapshot만 남은 경우에는 map에
                            // line 자체가 없으므로 기존 기준값을 건드리지 않는다.
                            ledger[providerID] = current
                            AppLog.write("companion usage regression provider=\(providerID) date=\(todayDate) previous=\(previous) current=\(current) drop=\(previous - current) — rebased provider ledger")
                            continue
                        }
                        delta += current - previous
                        ledger[providerID] = current
                    }
                    state.claimedTodayTokensByProvider = ledger
                    if delta > 0 {
                        state.usedSinceInstall += delta
                        if state.trainingSlotID == nil {
                            state.eggUsage += delta   // 알 인큐베이션 누적
                        } else {
                            applyUsage(delta)
                        }
                        applyHyperTrainProgress(delta)
                        applyDayCareProgress(delta)
                    }
                }
            }
        }
        // 이벤트(진화/졸업/부화) 창 만료 — .levelUp 창이 끝날 때 문구 플래그를 함께 정리한다.
        // justEvolvedTo 는 여기(창 만료)에서만 지운다: 과거엔 매 update() 초입에 무조건 nil 로 밀어,
        // 진화 후 4초 창 도중 update 틱이 끼면 "…(으)로 진화했어요"→"성장했어요"로 되돌아갔다(회귀 #4).
        if let until = eventUntil, clock() > until {
            justGraduated = nil; justEvolvedTo = nil; eventUntil = nil
        }
        // A ready egg hatches; before that, prefetch (species pre-roll + line/sprite warm-up). Starting
        // both on the same tick let the hatch see the prefetch mid-roll and back off until the next
        // tick, so a ready egg could wait a whole refresh interval (upstream 2ecf7d2f).
        if state.trainingSlotID == nil, !isHatching {
            if state.eggUsage >= PokemonBalance.eggHatchThreshold {
                Task { await hatchIfNeeded() }
            } else if state.installBaselineSet {
                Task { await ensureEggPrefetch() }
            }
        }
        // 훈련 중인데 라인 미로딩(앱 재시작) → 로드
        if trainingMon != nil, currentLine == nil, !isHatching {
            Task { await loadCurrentLine() }
        }
        // 위장 메타몽이 첫 진화 임계 도달 → 리빌(재시작 등 applyUsage 킥을 못 탄 경우 백업 트리거)
        if let a = trainingMon, a.dittoDisguise != nil, !a.dittoRevealed, currentLine != nil,
           !isHatching, !isRevealingDitto,
           a.usedAtStage >= PokemonBalance.phaseThreshold(rarity: a.rarity, totalForms: a.totalForms, stageIndex: 0) {
            Task { await revealDitto() }
        }
        // Auto-learn migration — fills the party of a pre-feature save once. Retries until it succeeds.
        if !state.movesFeatureSeeded, !movesFeatureMigrationInFlight {
            Task { await migrateAutoLearnMovesIfNeeded() }
        }
        displayState = computeState(burnTier: burnTier, limitWarning: limitWarning,
                                    hasUsageData: hasUsageData, today: todayTokens)
        save()
        autoSnapshotIfNeeded()
    }

    /// 토큰 증분을 현재 포켓몬에 적용 — 임계 도달 시 진화/졸업.
    /// 라인 미로딩(재시작 직후·오프라인)이어도 사용량은 항상 적립한다 — 여기서 드롭하면
    /// 프로바이더별 ledger 는 이미 전진해 델타가 영구 유실된다. 진화 판정만 라인 로드 후로 미룬다.
    func applyUsage(_ delta: Int) {
        guard let firstIdx = trainingIndex else { return }
        state.party[firstIdx].usedAtStage += delta
        maybeAutoLearnTrainingMon()   // level is derived from usedAtStage alone, so it can change independent of line loading
        guard let line = currentLine else { save(); return }
        var guardCount = 0
        while let idx = trainingIndex, guardCount < 50 {
            guardCount += 1
            let a = state.party[idx]
            let thr = PokemonBalance.phaseThreshold(rarity: a.rarity, totalForms: a.totalForms, stageIndex: a.stageIndex)
            guard a.usedAtStage >= thr else { break }
            // Evolution lock — usedAtStage already accumulated above (XP/level keep climbing), but
            // crossing the threshold is never acted on while locked: no evolve, no graduate, no ditto
            // reveal (that's a form change too). Stays here, over threshold, until unlocked.
            if a.evolutionLocked { break }
            guard let node = line.tree.node(withID: a.currentID) else { break }
            // 위장체는 부화 때는 다형태지만, 에셋 정규화/마이그레이션 뒤 leaf가 될 수 있다.
            // 따라서 terminal 졸업보다 먼저 리빌해야 위장 종이 도감으로 잘못 졸업하지 않는다.
            if a.dittoDisguise != nil, !a.dittoRevealed {
                if !isRevealingDitto { Task { await revealDitto() } }
                break
            }
            if node.children.isEmpty {
                // 졸업(최종 형태 도달) — 예전처럼 개체를 폐기하지 않는다. PC 에 그대로 남고, 훈련
                // 슬롯만 풀려 새 알이 자동으로 인큐베이션을 시작한다(결정 5).
                state.collectedFinals.insert("\(a.baseID):\(a.currentID)")
                unlockSpecies(a.currentID, baseID: a.baseID, rarity: a.rarity, isShiny: trainingIsShiny, line: line)
                syncTrainingDexEntry(monID: a.id, line: line)
                let name = formDisplayName(line.localizedName(a.currentID, state.language), speciesID: a.currentID, form: a.form)
                justGraduated = name
                notifyCompanionEvent(l.notifGraduateTitle, l.notifGraduateBody(name))
                eventUntil = clock().addingTimeInterval(6)
                startFreshEgg(tier: nil)
                break
            } else {
                let nextIndex = a.stageIndex + 1
                let next: EvoNode
                if a.plannedPathIDs.indices.contains(nextIndex),
                   let planned = node.children.first(where: { $0.speciesID == a.plannedPathIDs[nextIndex] }) {
                    next = planned
                } else {
                    next = pickPlannedChild(node, baseID: a.baseID)
                    let fallbackRoute = [node.speciesID] + makeEvolutionPlan(from: next, baseID: a.baseID)
                    let repaired = Self.repairedPlan(realizedPath: a.pathIDs, stageIndex: a.stageIndex,
                                                     fallbackRoute: fallbackRoute)
                    state.party[idx].plannedPathIDs = repaired
                    state.party[idx].totalForms = repaired.count
                    AppLog.write("evolve: repaired invalid planned path for base \(a.baseID)")
                }
                state.party[idx].pathIDs = Array(a.pathIDs.prefix(a.stageIndex + 1)) + [next.speciesID]
                state.party[idx].stageIndex += 1
                state.party[idx].usedAtStage = a.usedAtStage - thr   // 초과분 이월
                unlockSpecies(next.speciesID, baseID: a.baseID, rarity: a.rarity, isShiny: trainingIsShiny, line: line)
                syncTrainingDexEntry(monID: a.id, line: line)
                let newName = formDisplayName(line.localizedName(next.speciesID, state.language),
                                              speciesID: next.speciesID, form: a.form)
                justEvolvedTo = newName
                fireCelebration(.evolve)
                // 짧은 levelUp 창 — 진화 순간 "…(으)로 진화했어요" 문구 노출(hatch/graduate 와 동일 패턴).
                // 이게 없으면 computeState 가 .levelUp 을 안 내 statusEvolved 가 도달 불가(dead code)였다.
                eventUntil = clock().addingTimeInterval(4)
                notifyCompanionEvent(l.notifEvolveTitle, l.notifEvolveBody(newName))
            }
        }
        maybeAutoLearnTrainingMon()   // Retry auto-learn if leveling/evolving changed the (species, level) pair
        save()
    }

    /// 종 도달 시(부화/진화) 영구 도감을 병합 갱신 — 이미 있으면 이로치만 OR, 없으면 새로 만든다.
    /// When line is nil (e.g. a mon received via trade — this must finish synchronously, no line
    /// lookup), unlock it without a name (nil) and let the existing backfillMissingDexNames() path
    /// fill it in later (same pattern as legacy migration entries).
    private func unlockSpecies(_ id: Int, baseID: Int, rarity: Rarity, isShiny: Bool, line: EvoLine?) {
        var u = state.dexUnlocked[id] ?? DexUnlock(baseID: baseID, rarity: rarity, names: nil, isShiny: false)
        if let n = line?.names[id] { u.names = n }
        if isShiny { u.isShiny = true }
        state.dexUnlocked[id] = u
    }

    /// 포획 로그 행을 그 개체의 현재 진화 형태로 동기화 — 로그가 "지금 이 모습" 을 계속 보여주게 한다(결정 6).
    /// names 도 도달한 체인 전체로 다시 채운다 — graduate() 가 하던 일과 동일(단, 매 단계마다).
    private func syncTrainingDexEntry(monID: String, line: EvoLine) {
        guard let idx = state.dex.firstIndex(where: { $0.monID == monID }) else { return }
        guard let mon = state.party.first(where: { $0.id == monID }) else { return }
        state.dex[idx].chainOrder = mon.pathIDs
        state.dex[idx].finalID = mon.currentID
        state.dex[idx].form = mon.form
        state.dex[idx].names = Dictionary(uniqueKeysWithValues:
            mon.pathIDs.compactMap { id in line.names[id].map { (id, $0) } })
        if trainingIsShiny { state.dex[idx].isShiny = true }
        save()
    }

    private func pickPlannedChild(_ node: EvoNode, baseID: Int) -> EvoNode {
        let fresh = node.children.filter { ch in
            ch.finalIDs.contains { !state.collectedFinals.contains("\(baseID):\($0)") }
        }
        let pool = fresh.isEmpty ? node.children : fresh
        return pool[Int(rng.next() % UInt64(pool.count))]
    }

    private func makeEvolutionPlan(from root: EvoNode, baseID: Int) -> [Int] {
        var plan = [root.speciesID]
        var node = root
        while !node.children.isEmpty {
            let next = pickPlannedChild(node, baseID: baseID)
            plan.append(next.speciesID)
            node = next
        }
        return plan
    }

    static func repairedPlan(realizedPath: [Int], stageIndex: Int, fallbackRoute: [Int]) -> [Int] {
        guard !realizedPath.isEmpty else { return fallbackRoute }
        let currentIndex = min(stageIndex, realizedPath.count - 1)
        let prefix = Array(realizedPath.prefix(currentIndex + 1))
        guard fallbackRoute.first == prefix.last else { return prefix }
        return prefix + fallbackRoute.dropFirst()
    }

    /// 루트부터 실제로 이어지는 가장 긴 ID 경로와 마지막 유효 노드. 첫 ID가 루트와 다르면 루트로 복구한다.
    private func longestValidPath(_ ids: [Int], from root: EvoNode) -> (path: [Int], lastNode: EvoNode) {
        var path = [root.speciesID]
        var node = root
        guard ids.first == root.speciesID else { return (path, node) }
        for id in ids.dropFirst() {
            guard let child = node.children.first(where: { $0.speciesID == id }) else { break }
            path.append(id)
            node = child
        }
        return (path, node)
    }

    /// 저장된 실제 경로와 계획을 현재 에셋 트리에 맞춘다. 완전한 계획만 재사용해 재시작 시 RNG를 소비하지 않는다.
    private func normalizedEvolutionState(_ saved: MonState, from root: EvoNode) -> MonState {
        var normalized = saved
        let realized = longestValidPath(saved.pathIDs, from: root)
        let candidate = longestValidPath(saved.plannedPathIDs, from: root)
        let canReusePlan = candidate.path == saved.plannedPathIDs
            && candidate.path.starts(with: realized.path)
            && candidate.lastNode.children.isEmpty
        let plan: [Int]
        if canReusePlan {
            plan = candidate.path
        } else {
            let suffix = makeEvolutionPlan(from: realized.lastNode, baseID: saved.baseID)
            plan = realized.path + suffix.dropFirst()
        }
        normalized.pathIDs = realized.path
        normalized.plannedPathIDs = plan
        normalized.stageIndex = realized.path.count - 1
        normalized.totalForms = plan.count
        return normalized
    }

    /// 훈련 슬롯을 풀고 새 알 인큐베이션을 시작 — 그 개체는 폐기되지 않고 PC(party)에 그대로 남는다.
    /// 졸업 자동 진행(tier: nil)과 buyEgg(유료) 가 공유한다. 졸업 축하 문구(justGraduated/eventUntil)는
    /// 여기서 건드리지 않는다 — 자동 졸업 경로는 호출 직전에 그 문구를 세워 6초 배너로 보여줘야 하고,
    /// buyEgg 는 졸업이 아니므로 호출부에서 직접 비운다(두 경로의 의미가 다르다).
    private func startFreshEgg(tier: Rarity?) {
        carryFloatingToNewTraining(from: state.trainingSlotID, to: nil)
        state.trainingSlotID = nil
        activeGeneration += 1
        currentLine = nil
        state.eggUsage = 0   // 새 알은 처음부터 인큐베이션
        state.eggTier = tier
        state.pendingHatchID = nil
        state.pendingForm = nil
        state.pendingDayCareEgg = nil   // "Hatch this egg" sets it again right after, for a Day Care egg
        prefetchedLineID = nil
        // "알을 받는 순간" 즉시 프리패칭 시작 — 다음 부화의 종·라인·스프라이트 예열.
        Task { await self.ensureEggPrefetch() }
    }

    // MARK: 인벤토리 / 이상한 사탕

    var rareCandyCount: Int { itemCount(.rareCandy) }
    func itemCount(_ kind: ItemKind) -> Int { state.inventory[kind.rawValue] ?? 0 }
    /// 이로치 부적 보유 여부 — 보유형이라 개수>0 = 소유(부화 shiny 분모를 낮춘다).
    var ownsShinyCharm: Bool { itemCount(.shinyCharm) > 0 }

    /// 소유 아이템(개수>0) — 가방 목록. 정렬은 ItemKind.allCases 순서.
    var ownedItems: [(kind: ItemKind, count: Int)] {
        ItemKind.allCases.compactMap { k in
            let c = itemCount(k)
            return c > 0 ? (k, c) : nil
        }
    }

    /// 이상한 사탕 사용 가능 — 활성 포켓몬 + 라인 로딩 완료 + 재고>0.
    /// 라인 미로딩(재시작 직후·오프라인)이면 비활성 — 사탕이 진화 없이 적립만 되는 것 방지.
    var canUseRareCandy: Bool { hasActive && currentLine != nil && rareCandyCount > 0 }

    /// State for external-usage credit. Deliberately **not** persisted.
    ///
    /// Persisting would make it a per-device ledger, which the save-transfer rules require rebasing
    /// on import, for a feature whose value is "what did this app observe while it was watching".
    /// A relaunch simply restarts the accumulation.
    private var lastExternalPercent: Double?
    private var lastExternalLocalTokens: Int?
    private var lastExternalWindowReset: Date?
    /// Polls since the last five-hour-window tick, split by whether local token counts moved. The
    /// window ticks in whole percents far more often than the seven-day window used to, but
    /// attribution still accumulates across the gap rather than judging the single poll the tick
    /// lands in.
    private var quietPolls = 0
    private var activePolls = 0

    /// Quiet-attributed percentage points accrued since launch — accumulates whenever limits are
    /// ready, regardless of whether growth credit is enabled, so a display can acknowledge
    /// unexplained usage exists even for users who haven't opted into growth from it.
    private(set) var externalUsagePointsSinceLaunch: Double = 0
    /// XP actually credited to the companion since launch. Only accrues while
    /// `ExternalUsageCredit.isEnabled` — the opt-in choice that turns acknowledgement into growth.
    private(set) var externalUsageXPSinceLaunch = 0

    /// Credit growth for usage that produced no local tokens. Called once per refresh, right
    /// alongside `grantCandies`, so it sees the same freshly-loaded limit windows. `rate` is the
    /// tokens-per-percent to convert with — pass a self-calibrated one
    /// (`CalibrationLog.selfCalibratedTokensPerPercent`) when enough history exists, else the
    /// hardcoded `ExternalUsageCredit.tokensPerPercent`.
    ///
    /// `chatMeasured` is true while Claude desktop's own chat counter is readable. Those chat turns are
    /// then credited exactly by `creditDesktopChat`, so the estimate still tallies points for display
    /// but credits no growth, or the same turns would count twice.
    func creditExternalUsage(percent: Double?, localTokenTotal: Int, limitsReady: Bool, rate: Double,
                             windowResetsAt: Date? = nil, chatMeasured: Bool = false) {
        guard limitsReady, let percent else { return }

        // Classify this poll before judging the tick — a tick is only meaningful against the
        // period that produced it.
        if let previousTokens = lastExternalLocalTokens {
            // The total is today's, so it drops at midnight. After a rollover only a non-zero new
            // day is local activity; counting the drop itself zeroed every overnight gap's credit.
            let quiet = localTokenTotal < previousTokens ? localTokenTotal == 0 : localTokenTotal == previousTokens
            if quiet { quietPolls += 1 } else { activePolls += 1 }
        }
        lastExternalLocalTokens = localTokenTotal

        // Snapshot before the tick resets them below — both the point tally and the XP conversion
        // must judge the same accumulated period.
        let previousPercent = lastExternalPercent
        let quiet = quietPolls
        let active = activePolls
        let window = ExternalUsageCredit.WindowContinuity.between(lastExternalWindowReset, windowResetsAt)

        // A rise or a new window closes the accumulation period whether or not it paid out; a fall
        // or a flat reading in the same window leaves it open so the next tick still sees the span.
        if let previousPercent, percent > previousPercent || window == .new {
            quietPolls = 0
            activePolls = 0
        }
        lastExternalPercent = percent
        lastExternalWindowReset = windowResetsAt

        if let points = ExternalUsageCredit.quietWeightedPercentDelta(
            previousPercent: previousPercent, currentPercent: percent, quietPolls: quiet, activePolls: active,
            window: window),
           points > 0 {
            externalUsagePointsSinceLaunch += points
        }

        guard ExternalUsageCredit.isEnabled, !chatMeasured,
              let xp = ExternalUsageCredit.credit(previousPercent: previousPercent, currentPercent: percent,
                                                   quietPolls: quiet, activePolls: active, rate: rate,
                                                   window: window),
              xp > 0 else { return }
        externalUsageXPSinceLaunch += xp
        AppLog.write("external usage credit: +\(xp) xp from five-hour limit movement")
        applyUsage(xp)
    }

    /// Credit chat tokens measured by Claude desktop's own counter (`DesktopChatLedger`). Measured, not
    /// estimated, so they count like Claude Code tokens: lifetime total, egg or training growth, and
    /// hyper training. Behind the same opt-in as the estimate, since both credit non-CLI Claude use.
    func creditDesktopChat(gained: Int) {
        guard ExternalUsageCredit.isEnabled, gained > 0 else { return }
        // Same bound the reader applies, so the unchecked `+=` below stays far inside Int range.
        let gained = min(gained, DesktopChatTokens.maxPlausibleTokens)
        state.usedSinceInstall += gained
        if state.trainingSlotID == nil {
            state.eggUsage += gained
        } else {
            applyUsage(gained)
        }
        applyHyperTrainProgress(gained)
        applyDayCareProgress(gained)
        AppLog.write("desktop chat credit: +\(gained) tokens measured by Claude desktop")
        save()
    }

    /// 사탕 사용 결과 — UI 피드백 분기용.
    enum CandyUseResult: Equatable { case evolved, graduated, progressed, unavailable }

    /// 이상한 사탕 1개 사용 — 현재 포켓몬에 +RareCandy.xp. applyUsage 재사용으로 이월·진화·졸업·연출 자동.
    /// 사탕 XP 는 usedAtStage(진화 진행)에만 반영 — usedSinceInstall/오늘 토큰(실사용 통계)엔 안 잡힌다.
    @discardableResult
    func useRareCandy() -> CandyUseResult {
        guard canUseRareCandy else { return .unavailable }
        state.inventory[ItemKind.rareCandy.rawValue] = rareCandyCount - 1
        let beforeStage = trainingMon?.stageIndex ?? 0
        // 진화 안 될 때(부분 진행)도 즉시 "+XP" 피드백 — CompanionHeader 가 연출과 별개로 표시.
        candyFeedbackAmount = RareCandy.xp
        candyFeedbackSeq += 1
        applyUsage(RareCandy.xp)   // 내부에서 save() 수행(인벤토리 감소 포함 영속)
        guard let after = trainingMon else { return .graduated }
        if after.stageIndex > beforeStage { return .evolved }
        return .progressed
    }

    // MARK: 민트 (성격 랜덤 재설정)

    /// 민트 사용 가능 — 활성 포켓몬 + 재고>0. 성격은 MonState 에만 있어 진화 라인 로딩과 무관하다
    /// (사탕과 달리 currentLine 조건 없음 — 재시작 직후·오프라인에도 사용 가능).
    var canUseMint: Bool { hasActive && itemCount(.mint) > 0 }

    /// 민트 1개 사용 — 현재 포켓몬 성격을 '현재와 다른' 무작위 성격으로 교체(반드시 바뀐다). 성장·shiny·
    /// 종·usedAtStage·통계 전부 무관(순수 코스메틱). 사용 불가면 nil(무소모). 바뀐 성격을 반환(피드백용).
    @discardableResult
    func useMint() -> PokemonNature? {
        guard canUseMint, trainingIndex != nil else { return nil }
        let cur = trainingMon?.nature
        let pool = PokemonNature.allCases.filter { $0 != cur }   // cur=nil(구버전 개체)이면 25종 전체
        let new = pool[Int(rng.next() % UInt64(pool.count))]
        mutateTraining { $0.nature = new }
        state.inventory[ItemKind.mint.rawValue] = itemCount(.mint) - 1
        mintFeedbackNature = new
        mintFeedbackSeq += 1
        save()
        return new
    }

    // MARK: 비타민 (EV 증가)

    /// 비타민 사용 가능 — 그 kind 가 실제 비타민이고, 재고>0 이고, 대상 개체가 스탯당·합계 EV 상한에
    /// 여유가 있을 때. 사탕/민트와 달리 대상은 PC 의 임의 개체(꼭 훈련 중일 필요 없음) — PC 상세
    /// 화면에서 지금 보고 있는 mon 에 바로 적용한다.
    func canUseVitamin(_ kind: ItemKind, on monID: MonState.ID) -> Bool {
        guard let keyPath = kind.vitaminStat, itemCount(kind) > 0, !isAtDayCare(monID),
              let mon = state.party.first(where: { $0.id == monID }) else { return false }
        return evRoom(for: mon.evs, stat: keyPath) > 0
    }

    /// 비타민 1개 사용 — 지정 개체의 해당 스탯 EV 를 +10(상한 이내로 클램프), 인벤토리 -1.
    /// 본가처럼 상한에 걸려 더 올릴 여지가 없으면 소모하지 않고 false(먹여도 효과 없는 상태는 안 만든다).
    @discardableResult
    func useVitamin(_ kind: ItemKind, for monID: MonState.ID) -> Bool {
        guard let keyPath = kind.vitaminStat, itemCount(kind) > 0, !isAtDayCare(monID),
              let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        let room = evRoom(for: state.party[idx].evs, stat: keyPath)
        guard room > 0 else { return false }
        state.party[idx].evs[keyPath: keyPath] += min(Vitamin.evGain, room)
        state.inventory[kind.rawValue] = itemCount(kind) - 1
        save()
        return true
    }

    /// 이 스탯에 더 올릴 수 있는 EV — 스탯당 상한(252)과 6스탯 합계 상한(510) 중 더 빡빡한 쪽.
    private func evRoom(for evs: StatSpread, stat keyPath: WritableKeyPath<StatSpread, Int>) -> Int {
        let total = evs.hp + evs.attack + evs.defense + evs.specialAttack + evs.specialDefense + evs.speed
        return min(Vitamin.evCapPerStat - evs[keyPath: keyPath], Vitamin.evCapTotal - total)
    }

    // MARK: 하이퍼트레이닝 (병뚜껑)

    /// 이 병뚜껑으로 지정 개체에 하이퍼트레이닝을 시작할 수 있나 — 재고>0, 이미 진행 중이 아님, 대상
    /// 스탯(들)이 아직 안 끝났을 것. 비타민(canUseVitamin)과 같은 자리, 같은 "대상은 PC 임의 개체" 원칙.
    func canStartHyperTraining(_ kind: ItemKind, target: HyperTrainTarget, on monID: MonState.ID) -> Bool {
        guard kind.isBottlecap, itemCount(kind) > 0, !isAtDayCare(monID),
              let mon = state.party.first(where: { $0.id == monID }),
              mon.hyperTrainTarget == nil else { return false }
        switch target {
        case .stat(let stat): return !mon.hyperTrainedStats.contains(stat)
        case .all: return mon.hyperTrainedStats.count < StatKind.allCases.count
        }
    }

    /// 병뚜껑 1개 소비 + 하이퍼트레이닝 시작 — 알 티어 선택과 같은 원칙으로, 대상을 확정하는 시점에
    /// 바로 소비한다(완료를 기다려 소비하지 않음 — hypertraining.md 결정사항, 취소/환불 없음).
    /// 이후 진행은 update() 의 usage 델타가 매 틱 applyHyperTrainProgress 로 밀어 넣는다.
    @discardableResult
    func startHyperTraining(_ kind: ItemKind, target: HyperTrainTarget, on monID: MonState.ID) -> Bool {
        guard canStartHyperTraining(kind, target: target, on: monID),
              let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        state.party[idx].hyperTrainTarget = target
        state.party[idx].hyperTrainProgress = 0
        state.inventory[kind.rawValue] = itemCount(kind) - 1
        save()
        return true
    }

    /// 하이퍼트레이닝 진행 중인 모든 개체에 usage 델타를 반영 — eggUsage/applyUsage 와 같은 델타를
    /// 그대로 추가로 관측한다(그 둘 중 하나가 이미 이 델타를 "쓰고" 있으므로, 이건 별도 재화가 아니라
    /// 같은 델타의 세 번째 관측자일 뿐). 임계 도달 시 스탯(들)을 hyperTrainedStats 에 확정하고 대상을
    /// 비운다 — 호출부(update())가 함수 끝에서 어차피 save() 하므로 여기선 따로 저장하지 않는다.
    private func applyHyperTrainProgress(_ delta: Int) {
        for idx in state.party.indices {
            guard let target = state.party[idx].hyperTrainTarget else { continue }
            state.party[idx].hyperTrainProgress += delta
            guard state.party[idx].hyperTrainProgress >= target.threshold else { continue }
            switch target {
            case .stat(let stat): state.party[idx].hyperTrainedStats.insert(stat)
            case .all: state.party[idx].hyperTrainedStats.formUnion(StatKind.allCases)
            }
            state.party[idx].hyperTrainTarget = nil
            state.party[idx].hyperTrainProgress = 0
            notifyCompanionEvent(l.notifHyperTrainDoneTitle, l.notifHyperTrainDoneBody(speciesName(state.party[idx].currentID)))
        }
    }

    // MARK: 상점 (재화 = 사용한 토큰)

    /// 상점에서 쓸 수 있는 토큰(재화) = 실사용 누적 − 상점 지출 누적. 성장 미터(usedSinceInstall)는
    /// 여기선 읽기만 — 구매는 spentTokens 만 올려 잔액을 깎는다(진화 진행·오늘/주/월 통계 무영향).
    var availableTokens: Int { max(0, state.usedSinceInstall - state.spentTokens) }

    /// 상점 판매 아이템 — shopPrice 있는 것만. 가격 저렴한 순, 단 구매 완료한 보유형은 맨 아래로.
    var purchasableItems: [ItemKind] {
        ItemKind.allCases
            .filter { $0.shopPrice != nil }
            .sorted { a, b in
                // 구매 완료한 보유형(이로치 부적 등)은 맨 아래로 — 재구매 불가라 위에 있을 이유가 없다.
                let aDone = a.isPassive && itemCount(a) > 0
                let bDone = b.isPassive && itemCount(b) > 0
                if aDone != bDone { return !aDone }
                return (a.shopPrice ?? 0) < (b.shopPrice ?? 0)   // 나머지는 가격 저렴한 순
            }
    }

    /// 구매 가능 — 잔액이 그 아이템 가격 이상(상점 미판매면 false). 활성/알 무관(재고는 미리 쌓아둘 수 있음).
    func canBuy(_ kind: ItemKind) -> Bool {
        guard let price = kind.shopPrice else { return false }
        if kind.isPassive && itemCount(kind) > 0 { return false }   // 보유형은 1회만(재구매 불가)
        return availableTokens >= price
    }

    /// 한 번에 살 수 있는 최대 개수 — 잔액 ÷ 가격. 보유형은 1회 구매라 최대 1, 이미 보유했거나
    /// 미판매·잔액 부족이면 0.
    func maxBuyCount(_ kind: ItemKind) -> Int {
        guard canBuy(kind), let price = kind.shopPrice, price > 0 else { return 0 }
        return kind.isPassive ? 1 : availableTokens / price
    }

    /// 아이템 count 개 구매 — 지갑에서 price × count 차감, 인벤토리 +count. usedSinceInstall(성장·통계)·
    /// 진화 진행엔 무영향(지출 원장만 증가). 잔액 부족/미판매/범위 밖 개수면 부분 구매 없이 no-op(false).
    @discardableResult
    func buy(_ kind: ItemKind, count: Int = 1) -> Bool {
        guard count >= 1, count <= maxBuyCount(kind), let price = kind.shopPrice else { return false }
        state.spentTokens += price * count
        state.inventory[kind.rawValue, default: 0] += count
        save()
        return true
    }

    // 사탕 전용 래퍼 — 기존 호출부/테스트 호환.
    var canBuyRareCandy: Bool { canBuy(.rareCandy) }
    @discardableResult
    func buyRareCandy() -> Bool { buy(.rareCandy) }

    // MARK: 알 (리롤 — 현재 포켓몬 폐기, 도감·확률 무영향)

    /// 현재 알이 보증하는 등급 하한(UI 표시용). 훈련 중인 개체가 있으면 알이 없으므로 nil.
    var eggGuarantee: Rarity? { state.trainingSlotID == nil ? state.eggTier : nil }

    /// 알 후보 풀을 제한하는 지역(상시 선호도, 상점 표시용). nil = 제한 없음.
    var eggRegion: Region? { state.eggRegion }

    /// 지역 제한을 바꾼다(nil = 제한 해제). eggTier 와 달리 구매가 아니라 즉시 적용되는 설정 —
    /// 다음 롤(지금 품고 있는 알 포함)부터 이 지역으로 좁힌다.
    func setEggRegion(_ region: Region?) {
        guard state.eggRegion != region else { return }
        state.eggRegion = region
        // 알을 품고 있는 동안 지역을 바꾸면 이미 롤했거나(pendingHatchID) 지금 롤 중인(in-flight
        // chooseBase) pre-roll 이 옛 지역 기준일 수 있다. activeGeneration 을 올려 그 결과를 버리고
        // 새 지역으로 다시 굴린다(startFreshEgg 와 같은 무효화 패턴) — 안 그러면 "다음에 살 알"에만
        // 필터가 적용되는 것처럼 보이고 지금 품고 있는 알은 옛 지역 그대로 조용히 부화한다.
        // A Day Care egg's species is fixed by its parents — the region filter doesn't apply to it.
        if state.trainingSlotID == nil, state.pendingDayCareEgg == nil {
            activeGeneration += 1
            state.pendingHatchID = nil
            state.pendingForm = nil
            prefetchedLineID = nil
            Task { await self.ensureEggPrefetch() }
        }
        save()
    }

    /// 알 구매 가능 — 훈련 슬롯을 내려놓을 개체가 있고 지갑이 그 티어 가격 이상일 때만.
    /// 알 상태에서도 살 수 있게 하는 안은 채택하지 않았다(기존 새 알과 게이트 통일) — 알끼리 교체하는
    /// 동작을 새로 만들지 않고, 상점의 알은 언제나 "지금 개체를 PC 로 돌려보내고 다시 뽑는다"는 한 가지 의미만 갖는다.
    func canBuyEgg(_ tier: Rarity?) -> Bool {
        // 파는 티어인지 먼저 확인한다 — 만족 불가능한 보증(전설: capture_rate 로 표현 불가)을 사면
        // 두 롤 경로 모두 후보가 0개라 알이 영영 안 깨지고, 부화가 없으니 보증도 안 풀리며,
        // 새 알 구매는 `hasActive` 에 막혀 되돌릴 수단이 없다. 가격만 계산되면 값이 빠져나가므로
        // 판매 목록을 여기서 강제한다(호출부 하나가 실수하면 토큰이 통째로 사라진다).
        guard FreshEgg.shopTiers.contains(tier) else { return false }
        return hasActive && availableTokens >= FreshEgg.price(guaranteeing: tier)
    }

    /// 알 구매 — 훈련 중인 개체를 PC 로 돌려보내고(폐기 아님) 처음부터 인큐베이션하는 새 알로. 지갑에서
    /// 가격 차감. dex/collectedFinals(도감·확률 가중)는 손대지 않는다. 이미 쌓은 usedAtStage 진행은
    /// 새 알로 넘어가지 않지만, 개체 자체(종·이로치·성격·단계)는 PC 에 그대로 보존된다.
    ///
    /// 여기서 종을 롤하지 않는다 — 롤에는 네트워크가 필요해서 오프라인이면 토큰만 사라진다. 보증만
    /// 상태(`eggTier`)에 적고, 실제 롤은 프리패치/부화 경로가 그 보증을 읽어 수행한다.
    @discardableResult
    func buyEgg(_ tier: Rarity?) -> Bool {
        guard canBuyEgg(tier) else { return false }
        state.spentTokens += FreshEgg.price(guaranteeing: tier)
        startFreshEgg(tier: tier)
        // 졸업이 아니므로 남아 있을 수 있는 이전 이벤트 배너를 비운다(startFreshEgg 는 건드리지 않는다).
        justGraduated = nil; justEvolvedTo = nil; eventUntil = nil
        AppLog.write("egg purchased: benched training mon back to PC, tier=\(tier?.rawValue ?? "none")")
        save()
        return true
    }

    // MARK: PC — Evolution lock

    /// Locks or unlocks a specific individual's evolution (any party member, not just the training
    /// one). While locked, applyUsage keeps accumulating usedAtStage as normal — XP/level keep
    /// climbing — it just never acts on crossing a threshold.
    ///
    /// Unlocking the *training* mon resolves immediately: applyUsage(0) re-enters the same
    /// threshold-crossing loop every usage tick already uses, so if enough accumulated while locked
    /// for two evolutions, both happen in one pass, same as a big rare-candy application. Unlocking
    /// a *benched* mon just clears the flag — there's no loaded line to evolve it against
    /// synchronously here, so it resolves the next time it's selected as training and a real usage
    /// tick arrives.
    @discardableResult
    func setEvolutionLocked(_ locked: Bool, for monID: MonState.ID) -> Bool {
        guard let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        state.party[idx].evolutionLocked = locked
        save()
        if !locked, monID == state.trainingSlotID, currentLine != nil {
            applyUsage(0)
        }
        return true
    }

    // MARK: PC — Floating pet

    /// Party members with their own floating desktop pet window — any subset, independent of who's
    /// training. FloatingPetController defaults this to the training mon the first time the feature
    /// is turned on (see its sync()); after that it's purely user-chosen via the PC detail screen.
    var floatingMons: [MonState] { state.party.filter(\.isFloating) }

    @discardableResult
    func setFloating(_ floating: Bool, for monID: MonState.ID) -> Bool {
        guard let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        state.party[idx].isFloating = floating
        save()
        return true
    }

    @discardableResult
    func toggleBackFacing(for monID: MonState.ID) -> Bool {
        guard let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        state.party[idx].isBackFacing.toggle()
        save()
        return true
    }

    @discardableResult
    func toggleMirrored(for monID: MonState.ID) -> Bool {
        guard let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        state.party[idx].isMirrored.toggle()
        save()
        return true
    }

    /// 훈련 슬롯이 바뀔 때(전환·부화·새 알) 이전 훈련 개체가 떠 있었다면 그 핀을 새 훈련 개체로
    /// 옮긴다 — "떠 있는 건 항상 지금 훈련 중인 개체"(Home 핀 버튼의 기대와 일치). 핀이 없었다면
    /// 아무 일도 안 한다(새 개체를 억지로 띄우지 않는다). PC 화면에서 훈련과 무관하게 따로 핀한 다른
    /// 개체들(floatingMons 의 나머지)은 안 건드린다 — 그건 여전히 독립적인 다중 플로팅이다.
    /// FloatingPetController 가 이 전환을 감지해 창 위치도 같이 옮긴다(플래그만으론 위치가 안 옮겨짐).
    private func carryFloatingToNewTraining(from oldID: MonState.ID?, to newID: MonState.ID?) {
        guard let oldID, oldID != newID,
              let oldIdx = state.party.firstIndex(where: { $0.id == oldID }),
              state.party[oldIdx].isFloating else { return }
        state.party[oldIdx].isFloating = false
        if let newID, let newIdx = state.party.firstIndex(where: { $0.id == newID }) {
            state.party[newIdx].isFloating = true
        }
    }

    // MARK: PC — 훈련 대상 전환

    /// 훈련 슬롯을 PC 안의 다른 개체로 전환 — 무료, 알과 무관(이미 소유한 개체 사이의 전환일 뿐).
    /// 알을 인큐베이션 중이면(trainingSlotID == nil) 전환할 대상이 없으므로 no-op.
    @discardableResult
    func setTrainingSlot(to monID: MonState.ID) -> Bool {
        guard state.trainingSlotID != nil, state.trainingSlotID != monID, !isAtDayCare(monID),
              state.party.contains(where: { $0.id == monID }) else { return false }
        carryFloatingToNewTraining(from: state.trainingSlotID, to: monID)
        state.trainingSlotID = monID
        activeGeneration += 1
        currentLine = nil
        justEvolvedTo = nil; justGraduated = nil; eventUntil = nil; celebration = nil
        candyFeedbackAmount = 0; mintFeedbackNature = nil
        displayState = .idle
        maybeAutoLearnTrainingMon()   // The mon switched to may predate this feature and still have empty slots
        save()
        Task { await loadCurrentLine(catchUp: false) }
        return true
    }

    // MARK: Move data (read-only — failures resolve to empty quietly, the screen just looks pre-load)

    /// This species' learnset (level-up/TM). The PC detail screen and the learn-a-move screen use
    /// this to decide eligibility.
    func learnableMoves(speciesID: Int) async -> [LearnableMove] {
        (try? await provider.learnableMoves(speciesID: speciesID)) ?? []
    }

    /// What a mon of `speciesID` that evolved along `pathIDs` (first stage first) can learn: its own
    /// TMs, plus the level-up, egg, tutor and older-game moves of every species on that path (see `LearnMethod`).
    /// PokéAPI lists egg moves only on a line's first stage (Shellder, never Cloyster), and a level-up
    /// move learned before evolving would have been kept, so earlier stages count too. A move listed
    /// more than once for the same method keeps its lowest level.
    func learnableMoves(speciesID: Int, pathIDs: [Int]) async -> [LearnableMove] {
        var byKey: [String: LearnableMove] = [:]
        var order: [String] = []
        func add(_ lm: LearnableMove) {
            let key = "\(lm.moveID)-\(lm.method.rawValue)"
            if let existing = byKey[key] {
                if lm.level < existing.level { byKey[key] = lm }
            } else {
                byKey[key] = lm
                order.append(key)
            }
        }
        for lm in await learnableMoves(speciesID: speciesID) { add(lm) }
        for id in pathIDs where id != speciesID {
            for lm in await learnableMoves(speciesID: id) where lm.method != .machine { add(lm) }
        }
        // An older-game move an earlier stage learns in Gen 5 is listed under that Gen 5 method only.
        let gen5 = Set(byKey.values.filter { $0.method != .legacy }.map(\.moveID))
        return order.compactMap { byKey[$0] }.filter { $0.method != .legacy || !gen5.contains($0.moveID) }
    }
    /// Detail for a single move (type/power/PP etc.) — for displaying known-move and learnset rows.
    func moveDetail(id: Int) async -> Move? {
        try? await provider.moveDetail(id: id)
    }
    /// By display name, straight off a battle log line — for the battle screen's move-effect
    /// type lookup, the one place this app only ever learns a move by name, never an id.
    func moveDetail(name: String) async -> Move? {
        try? await provider.moveDetail(name: name)
    }
    /// TM shop catalog (the whole version group) — for ShopView's TM grid.
    func tmCatalog() async -> [Move] {
        (try? await provider.tmCatalog()) ?? []
    }
    /// By display name, straight off a battle's team-preview data — the battle log's chat recap's
    /// only way to get a real sprite for an opponent mon that isn't currently active (their bench
    /// stays hidden as structured data; only a species *name* is ever revealed for it).
    func speciesID(name: String) async -> Int? {
        try? await provider.speciesID(name: name)
    }

    // MARK: TM (technical machine) — stock (ownedTMs) comes only from the shop (doc: shop purchase only for now)

    func tmCount(_ moveID: Int) -> Int { state.ownedTMs[moveID] ?? 0 }
    /// Move ids of currently owned TMs (stock > 0). Candidate list for "teach a TM" on the PC detail screen.
    var ownedTMIDs: [Int] { state.ownedTMs.filter { $0.value > 0 }.map(\.key) }

    func canBuyTM(_ moveID: Int) -> Bool { availableTokens >= TM.price }

    // MARK: Gym badges (see GymBadge) — earned by BattleStore on a completed, won battle.

    var gymBadges: Set<GymBadge> { state.gymBadges }

    /// Records newly earned gym badges. A no-op for badges already held (Set union), so a
    /// defensive re-score of an already-scored battle can't lose data or double-fire a UI toast.
    func awardGymBadges(_ badges: Set<GymBadge>) {
        guard !badges.isEmpty, !badges.isSubset(of: state.gymBadges) else { return }
        state.gymBadges.formUnion(badges)
        save()
    }

    /// Buy one TM — deducts price from the wallet, +1 to that move id's stock. Same shape as buying
    /// an ItemKind (buy(_:)), but a separate function since the target collection differs (ownedTMs
    /// is keyed by move id, inventory by ItemKind rawValue).
    @discardableResult
    func buyTM(_ moveID: Int) -> Bool {
        guard canBuyTM(moveID) else { return false }
        state.spentTokens += TM.price
        state.ownedTMs[moveID, default: 0] += 1
        save()
        return true
    }

    // MARK: Learning a move — the shared path for level-up (free) and TM (consumes stock).
    // **Level-up learning while under 4 slots is auto-filled by autoFillKnownMoves** — the two
    // functions below (learnLevelUpMove/teachTM) are the manual path for "what to replace" once the
    // 4 slots are already full (TMs consume stock, so they were never automated to begin with).
    // Once full, a slot (0..3) is required and that slot gets replaced.

    func canLearnLevelUpMove(_ moveID: Int, for monID: MonState.ID, learnset: [LearnableMove]) -> Bool {
        guard !isAtDayCare(monID), let mon = state.party.first(where: { $0.id == monID }), !mon.knownMoves.contains(moveID) else { return false }
        // Egg and tutor moves are free at any level — see `LearnMethod`.
        return learnset.contains { $0.moveID == moveID && ($0.method.isFree || ($0.method == .levelUp && $0.level <= mon.level)) }
    }

    func canTeachTM(_ moveID: Int, to monID: MonState.ID, learnset: [LearnableMove]) -> Bool {
        guard tmCount(moveID) > 0, !isAtDayCare(monID),
              let mon = state.party.first(where: { $0.id == monID }), !mon.knownMoves.contains(moveID) else { return false }
        return learnset.contains { $0.moveID == moveID && $0.method == .machine }
    }

    /// The actual knownMoves update — appends if under 4, requires a slot if at 4 (fails without
    /// one). Assumes the caller (canLearnLevelUpMove/canTeachTM) already checked eligibility.
    @discardableResult
    private func setKnownMove(_ moveID: Int, on monID: MonState.ID, replacingSlot slot: Int?) -> Bool {
        guard let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        var moves = state.party[idx].knownMoves
        if moves.count < MonState.maxKnownMoves {
            moves.append(moveID)
        } else if let slot, moves.indices.contains(slot) {
            moves[slot] = moveID
        } else {
            return false
        }
        state.party[idx].knownMoves = moves
        return true
    }

    @discardableResult
    func learnLevelUpMove(_ moveID: Int, for monID: MonState.ID, learnset: [LearnableMove], replacingSlot slot: Int? = nil) -> Bool {
        guard canLearnLevelUpMove(moveID, for: monID, learnset: learnset),
              setKnownMove(moveID, on: monID, replacingSlot: slot) else { return false }
        save()
        return true
    }

    @discardableResult
    func teachTM(_ moveID: Int, to monID: MonState.ID, learnset: [LearnableMove], replacingSlot slot: Int? = nil) -> Bool {
        guard canTeachTM(moveID, to: monID, learnset: learnset),
              setKnownMove(moveID, on: monID, replacingSlot: slot) else { return false }
        state.ownedTMs[moveID] = tmCount(moveID) - 1
        save()
        return true
    }

    // MARK: Auto-learn moves — fills level-up moves with no player involvement until 4 slots are
    // full. Once full, it hands off to learnLevelUpMove/teachTM above (manual replace). TMs consume
    // stock, so they're never automated.

    /// Fills the given mon's level-up moves it can currently learn, lowest level first, up to 4.
    /// Leaves it untouched if already at 4 (the player picks a replacement from then on).
    /// learnsetCache is a species-keyed shared cache — lets the caller (e.g. the migration) iterate
    /// multiple party members of the same species with only one lookup per species.
    /// Returns false on failure (e.g. offline) — the caller decides whether to retry.
    @discardableResult
    private func autoFillKnownMoves(for monID: MonState.ID, learnsetCache: inout [Int: [LearnableMove]]) async -> Bool {
        guard let mon = state.party.first(where: { $0.id == monID }), mon.knownMoves.count < MonState.maxKnownMoves else { return true }
        let learnset: [LearnableMove]
        if let cached = learnsetCache[mon.currentID] {
            learnset = cached
        } else if let fetched = try? await provider.learnableMoves(speciesID: mon.currentID) {
            learnset = fetched
            learnsetCache[mon.currentID] = fetched
        } else {
            return false
        }
        // The mon may have disappeared during the await (e.g. traded away) — look it up again.
        guard let idx = state.party.firstIndex(where: { $0.id == monID }) else { return true }
        let current = state.party[idx]
        let eligible = learnset
            .filter { $0.method == .levelUp && $0.level <= current.level && !current.knownMoves.contains($0.moveID) }
            .sorted { $0.level < $1.level }
        guard !eligible.isEmpty else { return true }
        var moves = current.knownMoves
        for lm in eligible where moves.count < MonState.maxKnownMoves { moves.append(lm.moveID) }
        guard moves != current.knownMoves else { return true }
        state.party[idx].knownMoves = moves
        save()
        return true
    }

    /// Single-mon convenience wrapper (its own cache) — used by hatchCore and the training-mon level-change hook.
    @discardableResult
    private func autoFillKnownMoves(for monID: MonState.ID) async -> Bool {
        var cache: [Int: [LearnableMove]] = [:]
        return await autoFillKnownMoves(for: monID, learnsetCache: &cache)
    }

    /// Retries auto-learn only when the training mon's (species, level) pair actually changed
    /// (level-up/evolution) — an in-session dedup so we don't hit the network on every usage tick.
    /// Doesn't need to persist (worst case a restart retries once more, harmlessly).
    private var autoLearnCheckedKey: [String: String] = [:]

    private func maybeAutoLearnTrainingMon() {
        guard let mon = trainingMon else { return }
        let key = "\(mon.currentID)-\(mon.level)"
        guard autoLearnCheckedKey[mon.id] != key else { return }
        autoLearnCheckedKey[mon.id] = key
        guard mon.knownMoves.count < MonState.maxKnownMoves else { return }
        Task { await self.autoFillKnownMoves(for: mon.id) }
    }

    /// One-time save migration — fills empty slots for the whole party of a save that predates this
    /// feature (or a fresh install). `update()` retries every tick while movesFeatureSeeded is
    /// false (picks up where it left off if offline). If even one species fails to fetch, the seed
    /// flag isn't set — that species gets filled on the next attempt.
    private var movesFeatureMigrationInFlight = false
    private func migrateAutoLearnMovesIfNeeded() async {
        guard !state.movesFeatureSeeded, !movesFeatureMigrationInFlight else { return }
        movesFeatureMigrationInFlight = true
        defer { movesFeatureMigrationInFlight = false }
        var learnsetCache: [Int: [LearnableMove]] = [:]
        var anyFailed = false
        for mon in state.party where mon.knownMoves.count < MonState.maxKnownMoves {
            let ok = await autoFillKnownMoves(for: mon.id, learnsetCache: &learnsetCache)
            if !ok { anyFailed = true }
        }
        guard !anyFailed else { return }
        state.movesFeatureSeeded = true
        save()
    }

    // MARK: Move reroll (moveReroll item) — targets the training mon, same targeting rule as Mint (nature reroll).

    var canUseMoveReroll: Bool { hasActive && itemCount(.moveReroll) > 0 }

    /// Redraws the current mon's 4 moves at random from its learnset at that moment (level-up moves
    /// learned up to its current level + everything machine-teachable + its egg and tutor moves). Fewer than 4 candidates?
    /// It just uses however many there are — no forcing it up to 4.
    @discardableResult
    func useMoveReroll() async -> Bool {
        guard canUseMoveReroll, let mon = trainingMon else { return false }
        let learnset = await learnableMoves(speciesID: mon.currentID, pathIDs: mon.reachedPathIDs)
        let pool = Set(learnset
            .filter { $0.method != .levelUp || $0.level <= mon.level }
            .map(\.moveID))
        guard !pool.isEmpty, trainingMon?.id == mon.id else { return false }   // still the same mon after the await?
        let picked = Array(Array(pool).shuffled(using: &rng).prefix(MonState.maxKnownMoves))
        mutateTraining { $0.knownMoves = picked }
        state.inventory[ItemKind.moveReroll.rawValue] = itemCount(.moveReroll) - 1
        save()
        return true
    }

    // MARK: Day Care (doc: specs/2026-10-21-day-care.md)

    /// Slots the player can use — one free, a second after the shop purchase.
    var dayCareSlotCount: Int { itemCount(.dayCareSlot) > 0 ? DayCare.maxSlots : 1 }
    var dayCareSlots: [DayCareSlot] { state.dayCare }
    func dayCareSlot(_ slot: Int) -> DayCareSlot? { state.dayCare.first { $0.slot == slot } }
    var hasReadyDayCareEgg: Bool { state.dayCare.contains(where: \.isReady) }
    /// The Day Care egg waiting to hatch in the active slot, if the current egg came from there.
    var activeEggIsFromDayCare: Bool { state.trainingSlotID == nil && state.pendingDayCareEgg != nil }

    /// A parent whose egg is still incubating — it can't train, be traded or take items.
    func isAtDayCare(_ monID: MonState.ID) -> Bool {
        state.dayCare.contains { $0.lockedMonIDs.contains(monID) }
    }

    /// "Hatch this egg" needs a training Pokémon to bench — it's blocked while an egg is already in
    /// the active slot (one egg hatching at a time).
    var canHatchDayCareEgg: Bool { hasActive }

    func eggInfo(speciesID: Int) async -> EggInfo? {
        try? await provider.eggInfo(speciesID: speciesID)
    }

    /// The gender to show — the hatch roll, or the fixed fallback once the line's ratio is loaded.
    func gender(of mon: MonState) async -> Gender? {
        if let known = mon.effectiveGender(genderRate: nil) { return known }
        return mon.effectiveGender(genderRate: await eggInfo(speciesID: mon.baseID)?.genderRate)
    }

    /// One parent as the compatibility rules see it: its current form's egg groups and its gender.
    func dayCareCandidate(_ mon: MonState) async -> DayCare.Candidate? {
        guard let info = await eggInfo(speciesID: mon.currentID),
              let gender = await gender(of: mon) else { return nil }
        return DayCare.Candidate(monID: mon.id, info: info, gender: gender)
    }

    /// nil while species data can't be loaded.
    func dayCareCompatibility(_ a: MonState, _ b: MonState) async -> DayCare.Compatibility? {
        guard let ca = await dayCareCandidate(a), let cb = await dayCareCandidate(b) else { return nil }
        return DayCare.compatibility(ca, cb)
    }

    /// Everything a drop-off needs that doesn't need the network. Run before the fetches and again
    /// after them, since the party, wallet or slots can change during the awaits.
    private func dropOffCheck(slot: Int, parentIDs: [String], destinyKnot: Bool,
                              everstoneMonID: String?) -> DayCareDropOffResult? {
        guard (0..<dayCareSlotCount).contains(slot), dayCareSlot(slot) == nil else { return .slotUnavailable }
        guard parentIDs.count == 2, parentIDs[0] != parentIDs[1],
              parentIDs.allSatisfy({ id in state.party.contains { $0.id == id } }),
              !parentIDs.contains(where: { $0 == state.trainingSlotID || isAtDayCare($0) }) else { return .invalidParent }
        if let everstoneMonID, !parentIDs.contains(everstoneMonID) { return .invalidParent }
        guard availableTokens >= DayCare.fee else { return .notEnoughTokens }
        if destinyKnot, itemCount(.destinyKnot) == 0 { return .missingItem }
        if everstoneMonID != nil, itemCount(.everstone) == 0 { return .missingItem }
        return nil
    }

    func canDropOff(slot: Int, parentIDs: [String], destinyKnot: Bool = false, everstoneMonID: String? = nil) -> Bool {
        dropOffCheck(slot: slot, parentIDs: parentIDs, destinyKnot: destinyKnot, everstoneMonID: everstoneMonID) == nil
    }

    /// Drops a pair off: checks compatibility, works out the baby and its incubation target, copies the
    /// parents' traits, then charges the fee and takes any attached items. Nothing is charged unless it
    /// succeeds.
    @discardableResult
    func dropOff(slot: Int, parentIDs: [String], destinyKnot: Bool = false,
                 everstoneMonID: String? = nil) async -> DayCareDropOffResult {
        if let problem = dropOffCheck(slot: slot, parentIDs: parentIDs, destinyKnot: destinyKnot,
                                      everstoneMonID: everstoneMonID) { return problem }
        let parents = parentIDs.compactMap { id in state.party.first { $0.id == id } }
        guard parents.count == 2,
              let a = await dayCareCandidate(parents[0]),
              let b = await dayCareCandidate(parents[1]) else { return .dataUnavailable }
        let compatibility = DayCare.compatibility(a, b)
        guard compatibility == .compatible else { return .incompatible(compatibility) }
        let mother = parents[DayCare.motherIndex(a, b)]
        let splitRoll = DayCare.genderSplitPartners[mother.baseID] != nil
        guard let motherAbilities = await baseStats(speciesID: mother.currentID)?.abilities else { return .dataUnavailable }
        // Both possible babies of a gender-split line share rarity and egg cycles, so the line base
        // stands in for either when sizing the incubation.
        let sizingSpecies = DayCare.babySpecies(motherBaseID: mother.baseID, roll: 0)
        guard let babyInfo = await eggInfo(speciesID: sizingSpecies),
              let babyLine = try? await provider.line(baseSpeciesID: sizingSpecies) else { return .dataUnavailable }
        if let problem = dropOffCheck(slot: slot, parentIDs: parentIDs, destinyKnot: destinyKnot,
                                      everstoneMonID: everstoneMonID) { return problem }
        // Re-read the parents — the awaits above may have let their state move on.
        let latest = parentIDs.compactMap { id in state.party.first { $0.id == id } }
        guard latest.count == 2 else { return .invalidParent }
        let latestMother = latest.first { $0.id == mother.id } ?? mother
        let hidden = latestMother.effectiveAbility(candidates: motherAbilities)
            .map { name in motherAbilities.contains { $0.name == name && $0.isHidden } } ?? false
        let baby = DayCare.babySpecies(motherBaseID: mother.baseID, roll: splitRoll ? rng.next() : 0)
        let traits = InheritedTraits(
            babySpeciesID: baby,
            parentIVs: latest.map { $0.ivs ?? StatCalc.legacyIVs(monID: $0.id) },
            inheritedIVCount: destinyKnot ? DayCare.destinyKnotInheritedIVCount : DayCare.inheritedIVCount,
            everstoneNature: everstoneMonID.flatMap { id in latest.first { $0.id == id } }?.nature,
            hiddenAbilityParent: hidden,
            parentMoves: latest.flatMap(\.knownMoves),
            masuda: latest.contains { if case .trade = $0.acquiredVia { return true } else { return false } })
        let target = DayCare.incubationTarget(rarity: babyLine.rarity, hatchCounter: babyInfo.hatchCounter)
        state.spentTokens += DayCare.fee
        if destinyKnot { state.inventory[ItemKind.destinyKnot.rawValue] = itemCount(.destinyKnot) - 1 }
        if everstoneMonID != nil { state.inventory[ItemKind.everstone.rawValue] = itemCount(.everstone) - 1 }
        state.dayCare.append(DayCareSlot(slot: slot, parentIDs: parentIDs, traits: traits, babyRarity: babyLine.rarity,
                                         target: target, usedDestinyKnot: destinyKnot,
                                         usedEverstone: everstoneMonID != nil, babyNames: babyLine.names[baby]))
        state.dayCare.sort { $0.slot < $1.slot }
        AppLog.write("day care: slot \(slot) baby=\(baby) rarity=\(babyLine.rarity) target=\(target) knot=\(destinyKnot) everstone=\(everstoneMonID != nil)")
        save()
        return .droppedOff
    }

    /// Cancels an incubating slot: the parents unlock, progress is lost, the fee isn't refunded, and any
    /// Destiny Knot or Everstone goes back to the bag. A ready egg is discarded instead.
    @discardableResult
    func cancelDayCare(slot: Int) -> Bool {
        guard let idx = state.dayCare.firstIndex(where: { $0.slot == slot }), !state.dayCare[idx].isReady else { return false }
        let removed = state.dayCare.remove(at: idx)
        if removed.usedDestinyKnot { state.inventory[ItemKind.destinyKnot.rawValue, default: 0] += 1 }
        if removed.usedEverstone { state.inventory[ItemKind.everstone.rawValue, default: 0] += 1 }
        AppLog.write("day care: slot \(slot) cancelled")
        save()
        return true
    }

    /// Throws away a ready egg to free its slot. No refund — the egg is what the fee bought.
    @discardableResult
    func discardDayCareEgg(slot: Int) -> Bool {
        guard let idx = state.dayCare.firstIndex(where: { $0.slot == slot }), state.dayCare[idx].isReady else { return false }
        state.dayCare.remove(at: idx)
        AppLog.write("day care: slot \(slot) egg discarded")
        save()
        return true
    }

    /// "Hatch this egg": benches the training Pokémon (as buying an egg does) and puts the ready Day
    /// Care egg in the active slot, where the normal hatch threshold applies. The slot frees up.
    @discardableResult
    func hatchDayCareEgg(slot: Int) -> Bool {
        guard canHatchDayCareEgg,
              let idx = state.dayCare.firstIndex(where: { $0.slot == slot }), state.dayCare[idx].isReady else { return false }
        let traits = state.dayCare.remove(at: idx).traits
        startFreshEgg(tier: nil)
        // Set after startFreshEgg (which clears both) and before its prefetch task runs, so the egg
        // never rolls a random species.
        state.pendingHatchID = traits.babySpeciesID
        state.pendingDayCareEgg = traits
        justGraduated = nil; justEvolvedTo = nil; eventUntil = nil
        AppLog.write("day care: slot \(slot) egg moved to the active slot, baby=\(traits.babySpeciesID)")
        save()
        return true
    }

    /// The baby's name without the network — saved at drop-off, else the Pokédex, else "#id".
    func dayCareBabyName(_ slot: DayCareSlot) -> String {
        slot.babyNames.flatMap { state.language.resolveName($0) } ?? speciesName(slot.traits.babySpeciesID)
    }

    /// Adds usage to every incubating slot, stopping at its target — usage past that isn't banked.
    /// Like hyper training this is another observer of the same delta, not a spend.
    private func applyDayCareProgress(_ delta: Int) {
        guard delta > 0 else { return }
        for idx in state.dayCare.indices where !state.dayCare[idx].isReady {
            let remaining = state.dayCare[idx].target - state.dayCare[idx].progress
            state.dayCare[idx].progress += min(delta, remaining)
            if state.dayCare[idx].isReady {
                notifyCompanionEvent(l.notifDayCareReadyTitle, l.notifDayCareReadyBody(dayCareBabyName(state.dayCare[idx])))
            }
        }
    }

    // 보증 없는 기본 알 래퍼 — 기존 호출부/테스트 호환.
    var canBuyFreshEgg: Bool { canBuyEgg(nil) }
    @discardableResult
    func buyFreshEgg() -> Bool { buyEgg(nil) }

    // MARK: PC — Trading

    /// Party members that are benched (not training) — trade-offer candidates. The training mon is
    /// excluded (decision: only benched Pokémon can be traded — this rules out ever needing to
    /// release the training slot mid-trade).
    /// Day Care parents still incubating are left out — they can't be offered until the egg is ready.
    var benchedParty: [MonState] { state.party.filter { $0.id != state.trainingSlotID && !isAtDayCare($0.id) } }

    /// Removes a benched party member from the PC — call this after handing it off in a trade. Never
    /// removes the training mon (defensive — safe even if a caller passes an id outside
    /// benchedParty by mistake). An id that's already gone is a no-op (false) — safe to call again
    /// if polling observes an already-completed trade one more time (idempotent). Doesn't touch
    /// dex (the catch log) or dexUnlocked (the permanent Pokédex) — this model already assumes
    /// those are permanent records that survive losing the individual later.
    @discardableResult
    func removeFromParty(_ monID: MonState.ID) -> Bool {
        guard monID != state.trainingSlotID,
              let idx = state.party.firstIndex(where: { $0.id == monID }) else { return false }
        state.party.remove(at: idx)
        // A completed trade is final on the server, so it isn't refused here even for a Day Care
        // parent (benchedParty already keeps those out of new offers). Cancel that slot instead.
        if let slot = state.dayCare.first(where: { $0.lockedMonIDs.contains(monID) }) { cancelDayCare(slot: slot.slot) }
        save()
        return true
    }

    /// Adds a received trade mon to the PC (benched — doesn't touch the training slot, so a
    /// completed trade never quietly hijacks training already in progress). A duplicate id is a
    /// no-op (false) — idempotent for the same reason as removeFromParty. acquiredVia is
    /// overwritten with the displayName confirmed by this session — the incoming
    /// MonState.acquiredVia is arbitrary JSON from the other side and isn't trusted (spoofing
    /// guard). Applied only after the same trust-boundary clamp save import uses
    /// (SaveTransfer.sanitizedMon) — a trade payload is just as much an outside-the-app value (the
    /// other client, the server) as a save file.
    @discardableResult
    func addTradedMon(_ mon: MonState, from displayName: String?) -> Bool {
        guard !state.party.contains(where: { $0.id == mon.id }) else { return false }
        var incoming = SaveTransfer.sanitizedMon(mon)
        incoming.acquiredVia = .trade(from: displayName)
        incoming.acquiredAt = clock()
        // Presentation flags are the receiver's choice. A peer that sent `isFloating: true` opened
        // a desktop window per received mon.
        incoming.isFloating = false
        incoming.isBackFacing = false
        incoming.isMirrored = false
        state.party.append(incoming)
        // 거래로 받은 개체는 지금 이 모습 하나만 실제로 "본" 것이다 — 이전 진화 단계는 보낸 쪽이 겪은
        // 역사지 받는 쪽이 목격한 게 아니다. 그래서 egg 개체(직접 진화시키며 전 단계를 목격)와 달리
        // pathIDs 전체가 아니라 currentID 하나만 도감에 언락한다.
        let effectiveShiny = incoming.isShiny && !(incoming.dittoDisguise != nil && !incoming.dittoRevealed)
        unlockSpecies(incoming.currentID, baseID: incoming.baseID, rarity: incoming.rarity,
                     isShiny: effectiveShiny, line: nil)
        state.dex.append(DexEntry(baseID: incoming.baseID, finalID: incoming.currentID, chainOrder: [incoming.currentID],
                                  rarity: incoming.rarity, caughtAt: clock(), isShiny: effectiveShiny,
                                  nature: incoming.nature, names: nil, monID: incoming.id,
                                  source: .trade(from: displayName), form: incoming.form))
        save()
        return true
    }

    /// Moves a trade's token stake through the same ledger `buy`/`buyEgg` already move
    /// (`spentTokens`), not a new balance — see trading-overhaul.md's "Token mechanism." Positive
    /// `spentDelta` is tokens sent (pays for the gift, same direction a purchase moves the ledger);
    /// negative is tokens received (frees up balance, and can legitimately push `spentTokens`
    /// negative — see that doc for why that's correct, not a bug). A no-op for `0` so a plain
    /// mon-for-mon trade never touches the field.
    func applyTradeTokens(spentDelta: Int) {
        guard spentDelta != 0 else { return }
        // 거래가 쌓이면 이 누적이 경계를 넘을 수 있다 — 넘치는 덧셈은 트랩이므로 포화시킨다.
        // (들어오는 제안은 `TradeClient.sanitizedIncomingOffer` 에서 이미 잘리지만, 영속 상태에 대한
        // 산술은 입력 경로를 믿지 않고 여기서도 묶는다.)
        let (sum, overflow) = state.spentTokens.addingReportingOverflow(spentDelta)
        state.spentTokens = SaveTransfer.clampSignedToken(overflow ? (spentDelta < 0 ? Int.min : Int.max) : sum)
        save()
    }

    /// 지급 판정(순수·엣지 트리거) — 한도 창이 100% 를 새로 넘어선 순간에만 지급.
    /// - 100% 미만 → 맵에서 제거(재무장). resets_at 등 휘발 필드는 key 에 없다(안정 식별자만).
    /// - 이미 지급한 창(tier≥1)은 재지급 안 함. session=1개·weekly=weeklyGrant.
    /// - 부수효과(인벤토리·알림)와 분리해 xctest 가능. (evaluateLimitAlerts 자매)
    static func evaluateCandyGrants(
        windows: [CandyWindow], grantTier: inout [String: Int], grantResetAt: inout [String: String]
    ) -> [CandyGrant] {
        var grants: [CandyGrant] = []
        for w in windows {
            let stamp = w.resetsAt
            guard w.utilization >= 100 else {
                grantTier[w.key] = nil
                grantResetAt[w.key] = nil
                continue
            }
            let previous = grantTier[w.key] ?? 0
            // 이미 지급한 창이라도, 지급 당시와 **리셋 시각이 다르면** 그 사이 창이 한 번 갱신된 것이다.
            // 100% 미만으로 내려가는 순간을 관측하지 못한 경우(한도 조회가 끊겨 있던 동안)에도 재무장이
            // 필요한데, 그 근거를 추측이 아니라 서버가 준 리셋 시각에서 가져온다. 시각을 모르는
            // 프로바이더(nil)는 종전대로 관측된 하강에만 의존한다 — 없는 증거를 지어내지 않는다.
            let rolledUnobserved: Bool
            if let stamp, let seen = grantResetAt[w.key] {
                rolledUnobserved = isNewWindow(previous: seen, current: stamp, kind: w.kind)
            } else { rolledUnobserved = false }
            guard previous < 1 || rolledUnobserved else { continue }
            grantTier[w.key] = 1
            grantResetAt[w.key] = stamp
            let count = w.kind == .weekly ? RareCandy.weeklyGrant : 1
            grants.append(CandyGrant(windowKey: w.key, windowName: w.name, count: count))
        }
        return grants
    }

    /// Whether a reset time marks a genuinely new window. Reset times jitter between calls
    /// (Anthropic by microseconds, Codex by about a second), and comparing them as strings made
    /// every jitter a "new window", re-granting candy on every poll while a window sat at 100%
    /// (upstream #375). A new window must move the reset forward by a window-sized step: 30 minutes
    /// for the five-hour window, 24 hours for the weekly. Unparseable stamps keep string comparison.
    static func isNewWindow(previous: String, current: String, kind: WindowClass) -> Bool {
        guard previous != current else { return false }
        guard let before = resetDate(previous), let after = resetDate(current) else { return true }
        return after.timeIntervalSince(before) >= (kind == .weekly ? 86_400 : 1_800)
    }

    /// A reset stamp as a date: Unix seconds or milliseconds, or ISO 8601.
    static func resetDate(_ stamp: String) -> Date? {
        if let value = Double(stamp) {
            if value > 1_000_000_000_000 { return Date(timeIntervalSince1970: value / 1000) }
            if value > 100_000_000 { return Date(timeIntervalSince1970: value) }
        }
        return ISO8601Parser.date(from: stamp)
    }

    /// 한도 창 상태로부터 사탕 지급(엣지·영속). AppDelegate 가 매 refresh 완료 시(한도 로드 후) 호출.
    /// - 첫 실행: 현재 100% 창을 지급 없이 tier 시드만 → 이후 "새로 넘어서는" 순간부터 지급(소급 차단).
    /// - limitsReady=false(한도 미로딩)면 시드/지급 모두 대기(다음 refresh 에 재시도).
    func grantCandies(from windows: [CandyWindow], limitsReady: Bool) {
        // `limitsReady` 로 시드를 미루지 않는다. 미루면 한도 조회가 끊긴 사용자는 **몇 주 뒤** 조회가
        // 처음 성공하는 순간에 시드가 돌고, 그때 마침 100% 였다면 정당한 지급 한 번이 시드에 먹힌다
        // (사용자 리포트 실측: candyGrantTier·inventory 가 모두 비어 있었다). 관측 가능한 창만 시드하고
        // 나머지는 미시드로 남겨 두면, 그 창의 첫 100% 관측이 제대로 엣지로 잡힌다.
        if !state.candyFeatureSeeded {
            // 한계(수용): 첫 refresh 에 한 프로바이더 한도만 로드되면 그 프로바이더 창만 시드된다.
            // 이후 다른 프로바이더가 이미 100%인 채 로드되면 소급 지급될 수 있으나, 1회·소수 캔디라
            // 1인 로컬에서 무시(YAGNI). refresh() 는 전 프로바이더 fetch 를 await 후 onRefresh 하므로
            // 정상 경로(둘 다 성공)에선 원자적 시드다.
            for w in windows where w.utilization >= 100 { state.candyGrantTier[w.key] = 1 }
            state.candyFeatureSeeded = true
            save()
            return
        }
        let before = state.candyGrantTier
        let beforeReset = state.candyGrantResetAt
        // 로컬로 뽑아 넘긴다 — `state` 는 계산 프로퍼티라 inout 인자 두 개가 같은 저장소를 겨냥하면
        // 컴파일러가 aliasing 으로 거절한다.
        var tier = state.candyGrantTier
        var resets = state.candyGrantResetAt
        let grants = Self.evaluateCandyGrants(windows: windows, grantTier: &tier, grantResetAt: &resets)
        state.candyGrantTier = tier
        state.candyGrantResetAt = resets
        for g in grants {
            state.inventory[ItemKind.rareCandy.rawValue, default: 0] += g.count
            // 지급 자체는 알림 여부와 무관(상태 변경). 알림은 "왜 받는지"(그 창 한도를 다 채운 수고) 명시.
            notifyCompanionEvent(l.notifCandyTitle(item: l.itemName(.rareCandy), count: g.count),
                                 l.notifCandyBody(window: g.windowName))
        }
        // 지급이 없어도 재무장(창이 100%→아래로 내려가며 grantTier 에서 제거)은 영속해야 한다 —
        // 안 하면 재시작 시 stale tier=1 로 다음 100% 도달이 "이미 지급"으로 오판돼 지급 누락(회귀).
        if !grants.isEmpty || state.candyGrantTier != before || state.candyGrantResetAt != beforeReset { save() }
    }

    /// companion 이벤트 시스템 알림(.app + 토글 ON 일 때만). 한도 알림과 독립.
    private var notifSeq = 0
    private func notifyCompanionEvent(_ title: String, _ body: String) {
        guard AppEnv.isBundledApp else { return }
        guard UserDefaults.standard.object(forKey: "companionNotifications") as? Bool ?? true else { return }
        notifSeq += 1
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "companion-event-\(notifSeq)", content: content, trigger: nil))
    }

    // MARK: 부화

    func hatchIfNeeded() async {
        guard state.trainingSlotID == nil, !isHatching, state.eggUsage >= PokemonBalance.eggHatchThreshold else { return }
        // 프리패치가 "종 롤 중"(pending 미확정)일 때만 대기 — 이중 rng 소비 방지.
        // pending 확정 후의 예열(라인/스프라이트)과는 동시 진행해도 안전하다.
        guard state.pendingHatchID != nil || !prefetchInFlight else { return }
        // isHatching 을 롤~부화 전체에 defer 로 잠근다. 과거엔 chooseBase 후 isHatching 을 잠깐
        // 내렸다가(hatch 자체 가드 통과용) hatch 를 호출해, 그 await 창에서 다른 update 틱이
        // 두 번째 종을 롤하는 경합이 있었다. hatchCore 는 isHatching 을 재검사하지 않으므로
        // 여기서 소유한 락 하나로 롤·부화가 원자적으로 보호된다.
        let generation = activeGeneration
        isHatching = true
        defer { isHatching = false }
        // 프리패칭된 종이 있으면 그대로 사용(라인·스프라이트 예열됨 → 딜레이 ~0), 없으면 지금 롤.
        let base: Int?
        // A Day Care egg's species is its parents', even if the pre-roll was cleared by a failed hatch.
        if let dayCareEgg = state.pendingDayCareEgg {
            base = dayCareEgg.babySpeciesID
        } else if let pending = state.pendingHatchID {
            base = pending
        } else {
            base = await chooseBase()
        }
        guard let base else { return }   // 네트워크 불안정 → 알 유지, 다음 update 틱에 재시도
        // 세대 검사는 **여기서** 해야 한다. `chooseBase()` 대기 창에서 상태가 통째로 교체되면
        // (세이브 불러오기) 그 뒤에 진입하는 hatchCore 는 *교체 이후*의 세대를 캡처해 자기 가드가
        // 무조건 통과한다 — 옛 롤 결과가 불러온 개체를 덮어쓰고 save() 로 디스크에 박힌다.
        guard activeGeneration == generation, state.trainingSlotID == nil else {
            AppLog.write("hatch: discarded before core — subject replaced during species roll")
            kickLineLoadIfNeeded()
            return
        }
        let pendingForm = state.pendingHatchID == base ? state.pendingForm : nil
        state.pendingHatchID = nil
        state.pendingForm = nil
        await hatchCore(baseID: base, form: pendingForm)
    }

    /// 부화가 폐기된 뒤 남은 개체(대개 방금 불러온 개체)의 진화 라인을 다시 로드한다.
    /// `loadCurrentLine` 은 `!isHatching` 을 요구하므로 부화 중에 걸린 로드는 조용히 실패한다 —
    /// 아무도 재시도하지 않으면 다음 update 틱(기본 120초)까지 이름이 "Token Egg" 로 남는다.
    /// Task 본문은 현재 동기 실행(= defer 로 isHatching 해제)이 끝난 뒤 돌므로 락이 이미 풀려 있다.
    private func kickLineLoadIfNeeded() {
        guard trainingMon != nil, currentLine == nil else { return }
        Task { await loadCurrentLine() }
    }

    // MARK: 알 프리패칭

    private var prefetchInFlight = false
    private var prefetchedLineID: Int?   // 라인·스프라이트 예열 완료한 종(세션 메모리)

    /// 알 상태에서 부화를 미리 준비 — ① 종 pre-roll(pendingHatchID, 영속) ② 진화 라인
    /// fetch(provider 캐시 적재) ③ 스프라이트 예열(정적+애니메이션+shiny 애니메이션).
    /// 전부 성공하면 부화 순간 네트워크 0. 실패 지점부터 다음 update 틱에 이어서 재시도.
    private func ensureEggPrefetch() async {
        guard state.trainingSlotID == nil, !isHatching, !prefetchInFlight else { return }
        let generation = activeGeneration
        prefetchInFlight = true
        defer { prefetchInFlight = false }

        if state.pendingHatchID == nil, let dayCareEgg = state.pendingDayCareEgg {
            state.pendingHatchID = dayCareEgg.babySpeciesID
            state.pendingForm = rollLineForm(baseID: dayCareEgg.babySpeciesID)
        }
        if state.pendingHatchID == nil {
            guard let id = await chooseBase() else { return }   // 오프라인 → 다음 틱 재시도
            // await 사이에 부화가 끝났거나(훈련 슬롯이 찼거나) 상태가 통째로 교체됐으면(세이브 불러오기)
            // 이 롤을 버린다 — 안 그러면 불러온 알의 pre-roll 을 남의 롤로 덮어쓴다.
            guard state.trainingSlotID == nil, activeGeneration == generation else { return }
            state.pendingHatchID = id
            state.pendingForm = rollLineForm(baseID: id)
            save()
        }
        guard let id = state.pendingHatchID, prefetchedLineID != id else { return }
        guard let line = try? await provider.line(baseSpeciesID: id) else { return }   // 라인 예열
        // 스프라이트 예열 — 부화 직후 보일 것들: base 정적+애니메이션, shiny 롤(1/64) 대비 shiny 애니메이션.
        // .app 번들에서만(단위 테스트가 실네트워크에 닿지 않도록 — 알림과 동일한 게이트).
        if AppEnv.isBundledApp {
            let form = state.pendingForm
            _ = await SpriteStore.shared.data(speciesID: line.baseID, animated: false, shiny: false, form: form)
            _ = await SpriteStore.shared.data(speciesID: line.baseID, animated: true, shiny: false, form: form)
            _ = await SpriteStore.shared.data(speciesID: line.baseID, animated: true, shiny: true, form: form)
            if PokemonForm.hasForms(speciesID: line.baseID) {
                _ = await SpriteStore.shared.data(speciesID: line.baseID, animated: false, shiny: true, form: form)
            }
            if form != nil { await loadFormNames(baseID: line.baseID) }
        }
        prefetchedLineID = id
    }

    /// Draws only for lines with forms, so other species keep their random sequence.
    private func rollLineForm(baseID: Int) -> PokemonForm? {
        let forms = PokemonForm.lineForms(baseID: baseID)
        guard !forms.isEmpty else { return nil }
        return PokemonForm.roll(rng.next(), among: forms, collected: state.collectedLineForms(baseID: baseID))
    }

    func hatch(baseID: Int, form: PokemonForm? = nil) async {
        guard !isHatching else { return }
        isHatching = true
        defer { isHatching = false }
        await hatchCore(baseID: baseID, form: form)
    }

    // MARK: 메타몽 위장/리빌

    /// 메타몽 위장 롤 판정(순수) — common·≥2형태만, 미리 뽑은 roll 값으로 1/128. (부수효과 없이 xctest)
    nonisolated static func dittoDisguiseHit(rarity: Rarity, totalForms: Int, roll: UInt64) -> Bool {
        rarity == .common && totalForms >= 2 && roll % PokemonOdds.dittoDisguiseDenominator == 0
    }

    /// 이로치 부화 판정(순수) — 미리 뽑은 roll 값 % 분모(부적 보유 48, 없으면 64)==0. (부수효과 없이 xctest)
    nonisolated static func rollsShiny(roll: UInt64, charmOwned: Bool, masuda: Bool = false) -> Bool {
        roll % shinyDenominator(charmOwned: charmOwned, masuda: masuda) == 0
    }

    /// Shiny odds for one hatch — the charm and the Masuda method (a Day Care parent from a trade).
    nonisolated static func shinyDenominator(charmOwned: Bool, masuda: Bool) -> UInt64 {
        switch (charmOwned, masuda) {
        case (false, false): return PokemonOdds.shinyDenominator
        case (true, false): return ShinyCharm.shinyDenominator
        case (false, true): return DayCare.masudaShinyDenominator
        case (true, true): return DayCare.masudaCharmShinyDenominator
        }
    }

    /// IV 한 스탯 판정(순수) — 미리 뽑은 roll 값 % 32. (부수효과 없이 xctest)
    nonisolated static func rollIV(_ roll: UInt64) -> Int { Int(roll % 32) }

    /// 특성 후보 하나 확정 판정(순수) — 히든 특성은 일반 특성보다 덜 나오게 가중(일반 10 : 히든 1).
    /// 실전 부화율에 대응하는 공식 수치는 없다(이 앱의 알은 애초에 창작 메커닉) — 다른 희귀템(이로치
    /// 1/64 등)과 비슷한 결로 "흔하진 않다" 정도만 표현한다. (부수효과 없이 xctest)
    nonisolated static func rollAbility(_ options: [PokemonAbility], roll: UInt64) -> String? {
        guard !options.isEmpty else { return nil }
        let weights = options.map { $0.isHidden ? 1 : 10 }
        var idx = Int(roll % UInt64(weights.reduce(0, +)))
        for (i, w) in weights.enumerated() {
            if idx < w { return options[i].name }
            idx -= w
        }
        return options.last?.name   // 도달하지 않음(가중 합만큼 롤) — 방어적 폴백
    }

    /// 실제 부화 로직 — isHatching 락은 호출자(hatch / hatchIfNeeded)가 소유·해제한다.
    private func hatchCore(baseID: Int, form pendingForm: PokemonForm? = nil) async {
        let generation = activeGeneration
        guard let line = try? await provider.line(baseSpeciesID: baseID) else {
            AppLog.write("hatch: line fetch failed for base \(baseID) — egg kept, retry next tick")
            return
        }
        // A Day Care egg carries its parents' traits. Its data is fetched here, before the generation
        // guard below, so a save swapped in during these awaits discards the hatch as well.
        let dayCareEgg = state.pendingDayCareEgg.flatMap { $0.babySpeciesID == baseID ? $0 : nil }
        let genderRate = (try? await provider.eggInfo(speciesID: line.baseID))?.genderRate
        var inheritedMoves: [Int] = []
        if let dayCareEgg, !dayCareEgg.parentMoves.isEmpty,
           let learnset = try? await provider.learnableMoves(speciesID: line.baseID) {
            let eggMoves = Set(learnset.filter { $0.method == .egg }.map(\.moveID))
            inheritedMoves = Array(dayCareEgg.parentMoves.filter { eggMoves.contains($0) }.prefix(MonState.maxKnownMoves))
        }
        // 라인 fetch 창(네트워크) 동안 활성 개체가 교체됐으면 이 부화 결과를 폐기한다. 세이브 불러오기가
        // 그 창에 들어오면, 여기서 멈추지 않는 한 갓 부화한 개체가 방금 불러온 개체를 덮어쓴다.
        // (loadCurrentLine·revealDitto 와 같은 세대 가드 — isHatching 락은 같은 앱 내 중복 부화만 막는다.)
        guard activeGeneration == generation else {
            AppLog.write("hatch: discarded — active subject replaced during line fetch")
            kickLineLoadIfNeeded()
            return
        }
        // 산 보증을 지키는 마지막 관문 — 진짜 등급을 아는 건 여기뿐이다(후보 인덱스엔 capture_rate 만
        // 있고 is_legendary 가 없다). 필터가 어긋났으면(인덱스 stale 등) 낮은 등급을 그냥 내주지 말고
        // 알을 유지한 채 pre-roll 만 버려 다음 틱에 다시 뽑는다 — 사용자는 산 보증을 계속 들고 있는다.
        if let tier = state.eggTier, line.rarity.sortRank < tier.sortRank {
            AppLog.write("hatch: rolled \(line.rarity) below guaranteed \(tier) — discarded, re-roll next tick")
            state.pendingHatchID = nil
            state.pendingForm = nil
            prefetchedLineID = nil
            save()
            return
        }
        currentLine = line
        // 부화 임계 초과분은 부화체 성장에 이월(낭비 없음).
        let overflow = max(0, state.eggUsage - PokemonBalance.eggHatchThreshold)
        state.eggUsage = 0
        state.eggTier = nil   // 보증은 이 부화로 소비된다(다음 알은 다시 무보증)
        // 개체 롤 — shiny(1/64)·성격(25종)은 부화 순간 확정, 진화해도 유지.
        let isShiny = Self.rollsShiny(roll: rng.next(), charmOwned: ownsShinyCharm, masuda: dayCareEgg?.masuda ?? false)
        var nature = PokemonNature.allCases[Int(rng.next() % UInt64(PokemonNature.allCases.count))]
        // 메타몽 위장 롤 — common·≥2형태에 한해 1/128. .app 게이트(&& 단락 → 비앱에선 rng 미소비로
        // 기존 테스트 RNG 시퀀스 무영향). 위장/리빌 로직은 상태 기반으로 별도 테스트한다.
        var dittoDisguise: Int?
        // A Day Care egg is exactly the species its parents make — never a disguised Ditto.
        if dittoDisguiseRollingEnabled, dayCareEgg == nil,
           Self.dittoDisguiseHit(rarity: line.rarity, totalForms: line.totalForms, roll: rng.next()) {
            dittoDisguise = line.baseID
        }
        let evolutionPlan = makeEvolutionPlan(from: line.tree, baseID: line.baseID)
        // IV — 스탯당 0~31, 부화 시 1회 확정 후 평생 고정(EV 는 아이템으로만 오르므로 부화 시 항상 0).
        // 기존 롤(shiny/nature/ditto/진화 분기 선택) 전부 뒤에 이어 붙인다 — 그 사이에 끼워 넣으면 seed 로
        // 결과(성격·분기 경로 등)를 고정 검증하는 기존 테스트가 전부 어긋난다.
        var ivs = StatSpread(hp: Self.rollIV(rng.next()), attack: Self.rollIV(rng.next()),
                             defense: Self.rollIV(rng.next()), specialAttack: Self.rollIV(rng.next()),
                             specialDefense: Self.rollIV(rng.next()), speed: Self.rollIV(rng.next()))
        // 특성 — 종의 실제 특성 후보(pokemon-species 가 아니라 /pokemon/{id} 에만 있음)를 별도 fetch 해야
        // 롤할 수 있다. line fetch 와 달리 이 fetch 가 실패해도 부화 자체는 막지 않는다 — 전투 전엔
        // 장식 정보라(특성 미상 = nil) 부화 신뢰성을 이 fetch 에 묶을 이유가 없다.
        let abilityOptions = (try? await provider.baseStats(speciesID: line.baseID))?.abilities ?? []
        var ability = Self.rollAbility(abilityOptions, roll: rng.next())
        // Inheritance and gender roll after every existing roll, so seeded tests keep their sequence.
        if let dayCareEgg {
            for (stat, parent) in DayCare.inheritedStats(count: dayCareEgg.inheritedIVCount, draw: { rng.next() })
            where dayCareEgg.parentIVs.indices.contains(parent) {
                ivs[keyPath: stat.keyPath] = dayCareEgg.parentIVs[parent][keyPath: stat.keyPath]
            }
            if let everstone = dayCareEgg.everstoneNature { nature = everstone }
            ability = DayCare.inheritedAbility(rolled: ability, options: abilityOptions,
                                               hiddenAbilityParent: dayCareEgg.hiddenAbilityParent, draw: { rng.next() })
        }
        let gender = genderRate.map { Gender.roll(genderRate: $0, roll: rng.next()) }
        // Last draw, and only for lines with forms, so seeded sequences of every other roll hold.
        // `resolved` maps nil to the default form, so only a prepared form goes through it.
        let form = pendingForm.flatMap { PokemonForm.resolved(baseID: line.baseID, form: $0) } ?? rollLineForm(baseID: line.baseID)
        // 위장 중엔 이로치를 숨긴다 — 부화 알림·연출도 일반체로(정체는 리빌 때 공개).
        let showShiny = isShiny && dittoDisguise == nil
        activeGeneration += 1
        let newMon = MonState(baseID: line.baseID, pathIDs: [line.baseID], plannedPathIDs: evolutionPlan,
                              stageIndex: 0, usedAtStage: 0, rarity: line.rarity, totalForms: evolutionPlan.count,
                              isShiny: isShiny, nature: nature, ability: ability, ivs: ivs, dittoDisguise: dittoDisguise,
                              acquiredAt: clock(), acquiredVia: .egg, knownMoves: inheritedMoves, gender: gender, form: form)
        state.pendingDayCareEgg = nil
        state.party.append(newMon)
        carryFloatingToNewTraining(from: state.trainingSlotID, to: newMon.id)
        state.trainingSlotID = newMon.id
        unlockSpecies(line.baseID, baseID: line.baseID, rarity: line.rarity, isShiny: showShiny, line: line)
        state.dex.append(DexEntry(baseID: line.baseID, finalID: line.baseID, chainOrder: [line.baseID],
                                  rarity: line.rarity, caughtAt: clock(), isShiny: showShiny, nature: nature,
                                  names: line.names[line.baseID].map { [line.baseID: $0] },
                                  monID: newMon.id, source: .egg, form: newMon.form))
        AppLog.write("hatch: base=\(line.baseID) rarity=\(line.rarity) shiny=\(isShiny) forms=\(evolutionPlan.count) ditto=\(dittoDisguise != nil) dayCare=\(dayCareEgg != nil)")
        let name = formDisplayName(line.localizedName(line.baseID, state.language), speciesID: line.baseID, form: newMon.form)
        notifyCompanionEvent(showShiny ? l.notifShinyHatchTitle : l.notifHatchTitle,
                             showShiny ? l.notifShinyHatchBody(name) : l.notifHatchBody(name))
        justEvolvedTo = nil        // 새 부화는 "성장" 문구(진화 아님) — 직전 진화명이 남아 표시되지 않게
        displayState = .levelUp
        eventUntil = clock().addingTimeInterval(4)
        if overflow > 0 { applyUsage(overflow) }   // 이월분 즉시 반영(필요 시 진화/리빌까지)
        // 연출은 이월 진화 뒤에 발화 — 이월 evolve 가 shiny 부화 버스트를 덮지 않도록
        // 마지막 이벤트를 hatch 로 유지한다. 이월로 즉시 졸업한 극단 케이스면 생략(이미 훈련 슬롯이 풀림).
        if state.trainingSlotID != nil { fireCelebration(.hatch(shiny: showShiny)) }
        // Starting moveset for a freshly hatched mon — fill it right away, don't wait for the next usage tick.
        if overflow == 0 { await autoFillKnownMoves(for: newMon.id) }
        save()
    }

    /// 위장 → 리빌: 진화 못 하는 메타몽이 "첫 진화 임계"에서 진화 대신 정체를 드러내는 순간.
    /// Ditto 라인 로드 후 상태 변환(rare·단일형태·초과분 이월, isShiny/nature 유지) + 연출·알림.
    private func revealDitto() async {
        guard let a = trainingMon, a.dittoDisguise != nil, !a.dittoRevealed, !isRevealingDitto else { return }
        let generation = activeGeneration
        let firstEvoThr = PokemonBalance.phaseThreshold(rarity: a.rarity, totalForms: a.totalForms, stageIndex: 0)
        guard a.usedAtStage >= firstEvoThr else { return }   // 임계 미달 방어
        isRevealingDitto = true
        defer { isRevealingDitto = false }
        guard let dittoLine = try? await provider.line(baseSpeciesID: PokemonOdds.dittoSpeciesID) else {
            AppLog.write("ditto reveal: line fetch failed — retry next tick"); return
        }
        guard activeGeneration == generation,
              var m = trainingMon, m.dittoDisguise != nil, !m.dittoRevealed else { return }
        let latestFirstEvoThr = PokemonBalance.phaseThreshold(rarity: m.rarity, totalForms: m.totalForms, stageIndex: 0)
        guard m.usedAtStage >= latestFirstEvoThr else { return }
        let disguiseName = currentLine?.localizedName(m.baseID, state.language) ?? "#\(m.baseID)"
        let carryOver = max(0, m.usedAtStage - latestFirstEvoThr)   // 위장체 첫 진화 초과분 → 메타몽 성장 이월
        // 메타몽으로 전환 — rarity/forms 는 로드한 라인에서, isShiny/nature/dittoDisguise 는 유지.
        m.baseID = dittoLine.baseID
        let evolutionPlan = makeEvolutionPlan(from: dittoLine.tree, baseID: dittoLine.baseID)
        m.pathIDs = [dittoLine.baseID]
        m.plannedPathIDs = evolutionPlan
        m.stageIndex = 0
        m.rarity = dittoLine.rarity
        m.totalForms = evolutionPlan.count
        m.usedAtStage = carryOver
        m.dittoRevealed = true
        m.form = PokemonForm.resolved(baseID: dittoLine.baseID, form: m.form)
        let shiny = m.isShiny
        let monID = m.id
        mutateTraining { $0 = m }
        currentLine = dittoLine
        unlockSpecies(dittoLine.baseID, baseID: dittoLine.baseID, rarity: dittoLine.rarity, isShiny: shiny, line: dittoLine)
        syncTrainingDexEntry(monID: monID, line: dittoLine)
        AppLog.write("ditto reveal: disguise=\(m.dittoDisguise ?? -1) → ditto rarity=\(dittoLine.rarity) shiny=\(shiny)")
        fireCelebration(.dittoReveal(shiny: shiny))
        displayState = .levelUp
        eventUntil = clock().addingTimeInterval(5)
        notifyCompanionEvent(shiny ? l.notifShinyDittoRevealTitle : l.notifDittoRevealTitle,
                             shiny ? l.notifShinyDittoRevealBody(disguiseName) : l.notifDittoRevealBody(disguiseName))
        save()
        applyUsage(0)   // 이월분으로 메타몽 졸업 재평가(rare 3B라 보통 즉시 졸업 아님)
    }

    /// catchUp=true replays "usage accumulated while the line wasn't loaded yet may already be past
    /// the threshold — evolve/graduate now" (app restart, a hatch/fetch race resolving). That's only
    /// correct for a mon that's been the training mon continuously — its usedAtStage is real pending
    /// progress. setTrainingSlot passes catchUp=false: switching to a *different*, already-owned
    /// party member (freshly benched, or received via trade) can leave usedAtStage sitting at or
    /// past its current stage's threshold as a legitimate resting value (a maxed-out bench mon, or
    /// an already-fully-evolved trade gift) — replaying catch-up there would immediately re-fire
    /// graduation and hand out a bonus egg the moment you merely looked at the mon. [Bug found by
    /// selecting an already-completed Pokémon from the PC.]
    private func loadCurrentLine(catchUp: Bool = true) async {
        guard let a = trainingMon, currentLine == nil, !isHatching else { return }
        let generation = activeGeneration
        isHatching = true
        defer { isHatching = false }
        if let line = try? await provider.line(baseSpeciesID: a.baseID) {
            // await 중 사용량·민트 등 활성 상태는 계속 바뀔 수 있다. 요청 당시 스냅샷을 다시 쓰지 말고
            // 같은 개체가 아직 활성인 경우에만 최신 상태를 정규화한다.
            guard activeGeneration == generation,
                  let latest = trainingMon, latest.baseID == a.baseID, currentLine == nil else { return }
            // normalizedEvolutionState → makeEvolutionPlan → pickPlannedChild 가 state.collectedFinals 를
            // 읽는다. mutateTraining 의 클로저 안에서 그 호출을 하면 state.party[idx] 를 inout 으로 잡은
            // 채로 같은 state 의 다른 저장 프로퍼티를 읽어 Swift 상호배타성 위반이 난다(revealDitto 처럼
            // 클로저 진입 **전**에 계산을 끝내 둔다).
            let normalized = normalizedEvolutionState(latest, from: line.tree)
            mutateTraining { $0 = normalized }
            currentLine = line
            save()   // 마이그레이션 선택을 사용량 재평가 전에 영속화해 재시작마다 다시 롤리지 않는다.
            if catchUp { applyUsage(0) }   // 라인 미로딩 동안 적립된 사용량이 임계를 넘었으면 지금 진화 판정
            if latest.form != nil { await loadFormNames(baseID: line.baseID) }
        }
    }

    /// Warms the localized form names the title, evolution and graduation messages of a line show.
    /// App bundle only, like sprite prefetch, so unit tests never reach the network.
    func loadFormNames(baseID: Int) async {
        guard AppEnv.isBundledApp else { return }
        for speciesID in PokemonForm.formSpecies(baseID: baseID) { await FormNameStore.shared.load(speciesID: speciesID) }
    }

    /// 부화 종 선정 — 하드코딩 풀 없이 PokéAPI 1~5세대 base 전체(329종)에서 가중 선택.
    ///   ① base 인덱스(id + capture_rate)를 GraphQL 1쿼리로 취득(30일 디스크 캐시 → 보통 0콜)
    ///   ② 가중치 = 공식 capture_rate 그대로(캐터피 255 vs 뮤츠 3 = 85:1, 전설군 ≈ 0.77%)
    ///      단, 이미 수집한 base 는 가중치 ½(미수집 부스트 — 재부화/shiny 사냥은 열어둠)
    ///   ③ 누적 가중치에서 정확히 1롤 — 루프/재롤 없음, 시간 상한 확정적
    /// 인덱스 취득 실패(오프라인 + 캐시 없음) 시 nil → 알 유지, 다음 갱신 틱 재시도.
    private func chooseBase() async -> Int? {
        let tier = state.eggTier
        let region = state.eggRegion
        if let full = try? await provider.baseSpeciesIndex(), !full.isEmpty {
            // 등급 보증 알은 후보를 먼저 좁힌다 — capture_rate 상한이 곧 등급 하한이므로
            // (Rarity.captureRateCeiling) 전설도 자연히 포함된다("희귀 이상"에 전설이 들어가는 게 정상).
            // 지역 필터도 같은 방식으로 좁힌다(Region.speciesRange). 좁힌 결과가 비면 보증/제한을
            // 못 지키므로 전체 풀로 폴백하지 말고 알을 유지한다(다음 틱 재시도).
            var index = full
            if let tier { index = index.filter { tier.includes(captureRate: $0.captureRate) } }
            if let region { index = index.filter { region.includes(speciesID: $0.id) } }
            guard !index.isEmpty else {
                AppLog.write("hatch: no candidate for guaranteed \(tier?.rawValue ?? "none") region \(region?.rawValue ?? "none") — egg kept, retry next tick")
                return nil
            }
            let weights = index.map { e in
                state.collectedFinals.contains(where: { $0.hasPrefix("\(e.id):") })
                    ? max(1, e.captureRate / 2) : max(1, e.captureRate)
            }
            let total = weights.reduce(0, +)
            var r = Int(rng.next() % UInt64(total))
            for (i, w) in weights.enumerated() {
                r -= w
                if r < 0 { return index[i].id }
            }
            return index.last?.id   // 도달 불가(방어)
        }
        // GraphQL base 인덱스 엔드포인트 장애 → REST 폴백. 부화가 한 엔드포인트에 묶이지 않게.
        AppLog.write("hatch: base index unavailable — REST fallback")
        return await chooseBaseViaREST()
    }

    /// REST 폴백 — animated 에셋 지원 범위에서 무작위 id 를 뽑아 base 인지 확인(rejection sampling).
    /// GraphQL 인덱스가 죽어도 부화가 되게 한다. 가중치(capture_rate)는 생략 — 희귀도는 부화 후
    /// line() 이 실제 capture_rate 로 계산하므로 결과 개체의 등급은 정확하다. 인덱스 복구 시 가중 선택 재개.
    private func chooseBaseViaREST() async -> Int? {
        let tier = state.eggTier
        // 지역 제한이 있으면 그 range 안에서만 굴린다 — Region 의 range 는 이미 animatedSpeciesIDs
        // 부분집합이라(하나까지만 정의됨) 별도 교집합이 필요 없다.
        let ids = state.eggRegion?.speciesRange ?? PokemonAssets.animatedSpeciesIDs
        for attempt in 1...16 {
            let id = Int(rng.next() % UInt64(ids.count)) + ids.lowerBound
            do {
                if let bs = try await provider.baseSpecies(id: id) {
                    // 등급 보증은 가중 경로와 **같은 기준**으로 여기서도 걸러야 한다 — 이 폴백만 빠지면
                    // GraphQL 인덱스 장애 때 보증이 조용히 깨진다. 못 찾으면 알 유지(구매 소멸 금지).
                    if let tier, !tier.includes(captureRate: bs.captureRate) { continue }
                    AppLog.write("hatch: REST fallback picked base \(id) (cap \(bs.captureRate), \(attempt) tries)")
                    return id
                }
                // nil = base 아님(진화 중간체) → 다음 시도
            } catch {
                AppLog.write("hatch: REST fallback network error — retry next tick: \(error)")
                return nil   // REST 도 불가 → 알 유지, 다음 update 틱 재시도
            }
        }
        AppLog.write("hatch: REST fallback exhausted 16 tries")
        return nil
    }

    private func computeState(burnTier: BurnTier, limitWarning: Bool, hasUsageData: Bool, today: Int) -> CompanionStateKind {
        if trainingMon == nil { return .egg }
        if justGraduated != nil || (eventUntil != nil && clock() < eventUntil!) { return .levelUp }
        if limitWarning { return .tired }
        if !hasUsageData || today == 0 { return .sleep }
        switch burnTier {
        case .idle: return .idle
        case .normal: return .working
        case .fast, .blazing: return .focus
        }
    }

    // MARK: 세이브 이전 (기기 교체)

    /// 덮어쓰기 확인에 쓸 "이 기기의 현재 진행" 요약.
    var transferSummary: SaveSummary { SaveSummary(state: state) }

    /// 저장 패널에 채울 기본 파일명. 봉투의 `exportedAt` 과 **같은 시계**에서 뽑는다 — 뷰가 따로
    /// `Date()` 를 부르면 파일명 날짜와 내용의 날짜가 갈릴 수 있다(자정 경계).
    var suggestedExportFileName: String { SaveTransfer.suggestedFileName(date: clock()) }

    /// 내보내기 페이로드. 파일 쓰기는 호출자(UI)가 사용자가 고른 위치에 수행한다.
    func exportedSaveData(appVersion: String, deviceName: String) throws -> Data {
        try SaveTransfer.encode(state: state, appVersion: appVersion, deviceName: deviceName, now: clock())
    }

    /// 검증된 세이브를 이 기기에 적용 — 기존 상태 백업 → 기기 기준 재정렬 → 저장 → 라인 재로딩.
    /// 백업을 못 남기면 **적용하지 않고** throw 한다 — 확인창이 "직전 상태가 남는다"고 약속하므로,
    /// 그 약속을 못 지키는 채로 덮어쓰면 사용자는 되돌릴 수단 없이 진행을 잃는다.
    func applySave(_ envelope: SaveEnvelope, todayTokensByProvider: [String: Int], todayDate: String,
                   hasUsageData: Bool) throws {
        try backupStateBeforeImport()
        state = SaveTransfer.rebasedForThisDevice(envelope.state,
                                                  current: state,
                                                  todayTokensByProvider: todayTokensByProvider,
                                                  todayDate: todayDate,
                                                  hasUsageData: hasUsageData)
        // 이전 개체 기준으로 진행 중이던 비동기·연출을 전부 무효화한다. activeGeneration 을 올리지
        // 않으면 먼저 떠 있던 라인 로드가 완료되며 새로 불러온 개체를 덮어쓴다.
        activeGeneration += 1
        currentLine = nil
        prefetchedLineID = nil
        justEvolvedTo = nil
        justGraduated = nil
        eventUntil = nil
        celebration = nil
        // 이전 개체 기준의 1회성 피드백(사탕 +XP·민트 성격)도 비운다 — 안 비우면 불러온 직후 남의
        // 개체에 대한 "+XP" 가 새 개체 위에 떠오른다.
        candyFeedbackAmount = 0
        mintFeedbackNature = nil
        displayState = state.trainingSlotID != nil ? .idle : .egg
        save()
        if state.trainingSlotID != nil { Task { await loadCurrentLine() } }
        AppLog.write("save imported from \(envelope.sourceDevice): dex=\(state.dex.count) lifetime=\(state.usedSinceInstall)")
    }

    /// 덮어쓰기 직전 현재 상태를 옆에 남긴다 — 잘못 불러왔을 때 되돌릴 수단.
    /// 슬롯을 하나만 쓰면 두 번째 불러오기가 **원본**을 덮어써, "잘못 불러왔으니 되돌린다"는 바로 그
    /// 상황에서 되돌릴 대상이 사라진다. 불러올 때마다 새 슬롯을 쓰고 오래된 것부터 정리한다.
    @discardableResult
    private func backupStateBeforeImport() throws -> URL {
        guard let data = try? JSONEncoder().encode(state) else { throw SaveTransferError.backupFailed }
        let dir = fileURL.deletingLastPathComponent()
        let backup = dir.appendingPathComponent(SaveTransfer.backupFileName(date: clock()))
        do {
            try data.write(to: backup, options: .atomic)
        } catch {
            AppLog.write("save import aborted — backup write failed: \(error)")
            throw SaveTransferError.backupFailed
        }
        pruneImportBackups(in: dir)
        return backup
    }

    /// 최근 N 개만 남기고 오래된 백업을 지운다. 파일명이 `yyyy-MM-dd-HHmmss` 라 사전순 = 시간순이다.
    private func pruneImportBackups(in dir: URL) {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return }
        let backups = names.filter { $0.hasPrefix(SaveTransfer.backupFilePrefix) }.sorted()
        guard backups.count > SaveTransfer.backupsToKeep else { return }
        for stale in backups.dropLast(SaveTransfer.backupsToKeep) {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(stale))
        }
    }

    // MARK: 스냅샷 (로컬 자동 백업 & 복원)

    func refreshSnapshots() {
        availableSnapshots = SaveSnapshotManager.listSnapshots(for: fileURL)
    }

    @discardableResult
    func createManualSnapshot(now: Date? = nil) throws -> SaveSnapshot {
        let timestamp = now ?? clock()
        let snapshot = try SaveSnapshotManager.createSnapshot(
            state: state,
            for: fileURL,
            date: timestamp,
            appVersion: SaveSnapshotManager.defaultAppVersion,
            deviceName: SaveSnapshotManager.defaultDeviceName
        )
        lastAutoSnapshotDate = timestamp
        refreshSnapshots()
        return snapshot
    }

    private var automaticSnapshotInterval: TimeInterval {
        SaveSnapshotManager.minAutoSnapshotInterval
    }

    func autoSnapshotIfNeeded(now: Date? = nil) {
        let timestamp = now ?? clock()
        let newest = availableSnapshots.first

        guard newest == nil ||
              timestamp.timeIntervalSince(newest!.date) >= automaticSnapshotInterval
        else {
            return
        }

        guard state.usedSinceInstall > 0 || !state.dex.isEmpty || !state.party.isEmpty else { return }

        _ = try? createManualSnapshot(now: timestamp)
    }

    func restoreSnapshot(
        _ snapshot: SaveSnapshot,
        todayTokensByProvider: [String: Int] = [:],
        todayDate: String = "",
        hasUsageData: Bool = false
    ) throws {
        // Read and validate the selected snapshot before taking the safety snapshot: at the retention
        // limit, that extra file prunes the oldest one, which may be the snapshot being restored.
        // A snapshot that no longer decodes also fails here, before anything is written or pruned.
        let envelope = try SaveSnapshotManager.loadEnvelope(from: snapshot.fileURL)
        _ = try? createManualSnapshot()
        try applySave(envelope,
                      todayTokensByProvider: todayTokensByProvider,
                      todayDate: todayDate,
                      hasUsageData: hasUsageData)
        refreshSnapshots()
        AppLog.write("snapshot restored: \(snapshot.id)")
    }

    // MARK: 영속
    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }   // 파일 없음 = 신규 설치
        guard let s = try? JSONDecoder().decode(CompanionState.self, from: data) else {
            // 디코드 실패(전면 손상/미래 스키마) → 원본을 .corrupt 로 백업 후 유효한 스냅샷으로 복구 시도.
            let backup = fileURL.appendingPathExtension("corrupt")
            try? FileManager.default.removeItem(at: backup)
            do {
                try FileManager.default.moveItem(at: fileURL, to: backup)
                AppLog.write("companion state decode failed — original backed up to \(backup.lastPathComponent)")
            } catch {
                AppLog.write("failed to move corrupt state file to \(backup.lastPathComponent): \(error)")
            }

            if let recovered = SaveSnapshotManager.loadLatestValidSnapshot(for: fileURL) {
                state = SaveTransfer.sanitized(recovered)
                AppLog.write("automatically recovered companion state from snapshot")
                save()
            } else {
                state = CompanionState()
                AppLog.write("no snapshot available, starting fresh")
            }
            return
        }
        // 불러오기 경계와 같은 정규화를 디스크에서 읽을 때도 건다. 불러오기만 막으면 **이미 저장된**
        // 극단값은 그대로 남아, 앱이 매 기동마다 같은 값을 읽어 산술 트랩으로 죽는 상태를 못 벗어난다
        // (디코드는 *성공*하므로 위의 .corrupt 복구도 발동하지 않는다). 여기서 걸면 자가 복구된다.
        state = SaveTransfer.sanitized(s)
    }
    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)   // 부분 쓰기 손상 방지(펫 상태)
    }
}
