import SwiftUI

func rarityColor(_ r: Rarity?) -> Color {
    switch r {
    case .uncommon: return .green
    case .rare: return .blue
    case .legendary: return .orange
    default: return .gray
    }
}

/// 타입 뱃지 배경색 — 팬 커뮤니티에서 널리 쓰이는 관례색(공식 게임 UI 색과는 별개, 어디에도 고정
/// 스펙이 없다). 흰 글자가 모두 위에서 읽히도록 중채도로 골랐다.
func typeColor(_ t: PokemonType) -> Color {
    switch t {
    case .normal:   return Color(red: 0.66, green: 0.65, blue: 0.48)
    case .fire:     return Color(red: 0.93, green: 0.51, blue: 0.19)
    case .water:    return Color(red: 0.39, green: 0.56, blue: 0.94)
    case .electric: return Color(red: 0.97, green: 0.82, blue: 0.17)
    case .grass:    return Color(red: 0.48, green: 0.78, blue: 0.30)
    case .ice:      return Color(red: 0.59, green: 0.85, blue: 0.84)
    case .fighting: return Color(red: 0.76, green: 0.18, blue: 0.16)
    case .poison:   return Color(red: 0.64, green: 0.24, blue: 0.63)
    case .ground:   return Color(red: 0.89, green: 0.75, blue: 0.40)
    case .flying:   return Color(red: 0.66, green: 0.56, blue: 0.95)
    case .psychic:  return Color(red: 0.98, green: 0.33, blue: 0.53)
    case .bug:      return Color(red: 0.65, green: 0.73, blue: 0.10)
    case .rock:     return Color(red: 0.71, green: 0.63, blue: 0.21)
    case .ghost:    return Color(red: 0.45, green: 0.34, blue: 0.59)
    case .dragon:   return Color(red: 0.44, green: 0.21, blue: 0.98)
    case .dark:     return Color(red: 0.44, green: 0.34, blue: 0.27)
    case .steel:    return Color(red: 0.72, green: 0.72, blue: 0.81)
    case .fairy:    return Color(red: 0.84, green: 0.52, blue: 0.68)
    }
}

/// Shared between the Collection tab's badge grid (BadgeChip) and BattleView's "badge earned"
/// banner — a type-gym badge borrows typeColor (same vocabulary as move/type chips elsewhere);
/// an Elite Four/Champion badge has no single type to borrow (mixed-team criterion), so it gets a
/// flat accent instead.
func gymBadgeAccentColor(_ badge: GymBadge) -> Color {
    switch badge.info.criterion {
    case .allOpponentType(let type, _): return typeColor(type)
    case .opponentRosterContainsAny: return .indigo
    }
}


/// 희귀도 캡슐을 늘어놓는 순서(귀한 것부터) — 포획 로그 요약 헤더와 도감 헤더가 공유한다.
/// 순수 표시 순서다. 목록 정렬에는 쓰지 않는다.
let rarityDisplayOrder: [Rarity] = [.legendary, .rare, .uncommon, .common]

/// 아이템 아이콘 — 실제 스프라이트(런타임 로드+캐시) 우선, 로딩 전/미제공/실패 시 이모지 폴백.
struct ItemIconView: View {
    let kind: ItemKind
    var size: CGFloat = 30
    @State private var img: NSImage?

    init(kind: ItemKind, size: CGFloat = 30) {
        self.kind = kind
        self.size = size
        // 캐시에 있으면 즉시(동기) 표시 — 재렌더 플래시 방지.
        _img = State(initialValue: kind.spriteName.flatMap { SpriteLoader.cachedItemImage(name: $0) })
    }

    var body: some View {
        Group {
            if let img {
                // 아이템 PNG 는 대체로 정사각(30×30)이라 늘려도 티가 안 났지만, 소스가 외부(PokeAPI
                // items)라 비정사각이 섞이면 그대로 왜곡된다 — 스프라이트와 같은 SpriteFit 규율.
                let fit = SpriteFit.size(for: img.size, box: size)
                Image(nsImage: img).resizable().interpolation(.none)
                    .frame(width: fit.width, height: fit.height)
                    .frame(width: size, height: size)
            } else {
                Text(kind.fallbackEmoji).font(.system(size: size))
                    .frame(width: size, height: size)
            }
        }
        .task(id: kind.spriteName ?? "") {
            guard img == nil, let name = kind.spriteName else { return }
            img = await SpriteLoader.itemImage(name: name)
        }
    }
}

/// SpriteView 가 그리는 주체(정적 이미지 + 그 이미지가 어느 종의 것인지)의 전이 규칙.
///
/// SwiftUI `.task` 는 호스트 없이 돌릴 수 없어 규칙만 순수 값 전이로 빼 둔다(`GIFDecoder.capFrameRate` 와 같은 방식).
/// 여기 담긴 규칙은 둘 다 "화면에 남은 픽셀이 지금 주체의 것인가"를 지킨다.
struct SpriteSubject: Equatable {
    var image: NSImage?
    /// image 가 어느 speciesID 것인지. nil = 알(또는 로드된 개체 없음).
    var loadedID: Int?

    /// 주체가 알로 바뀌었다(졸업·새 알). 이전 **개체**의 이미지는 다른 주체의 픽셀이라 버린다.
    /// 이미 알이던 경우(loadedID == nil)엔 손대지 않는다 — 시드된 알 이미지를 지워 🥚 글리프로 깜빡이게 하지 않기 위해.
    func becomingEgg(cachedEgg: NSImage?) -> SpriteSubject {
        guard loadedID != nil else { return self }
        return SpriteSubject(image: cachedEgg, loadedID: nil)
    }

    /// 로드된 정적 스프라이트를 반영한 결과. **취소된 로드는 nil — 상태를 아예 건드리지 않는다.**
    /// 취소는 곧 주체가 바뀌었다는 뜻이고, 협조적 취소라 continuation 은 그대로 실행되므로 후속 `.task`
    /// 가 이미 새 주체로 잡아 둔 상태를 뒤늦게 덮어쓸 수 있다. 그러면 알 위에 옛 개체가 되살아나고
    /// (#135 와 같은 증상), 실패한 로드가 `loadedID` 만 남기면 다음에 그 종이 다시 활성일 때
    /// "이미 로드됨"으로 판단해 🥚 글리프가 고정된다.
    /// (nil 로 돌려주는 이유: 같은 값을 되쓰면 @State 무효화가 한 번 더 돌아 항상 떠 있는 펫에 불필요한 재렌더가 생긴다.)
    func applyingLoad(_ image: NSImage?, for id: Int, cancelled: Bool) -> SpriteSubject? {
        cancelled ? nil : SpriteSubject(image: image, loadedID: id)
    }

    /// 로드된 알 스프라이트를 반영한 결과(같은 이유로 취소면 nil). 알은 종이 없으므로 loadedID 는 그대로.
    func applyingEgg(_ image: NSImage?, cancelled: Bool) -> SpriteSubject? {
        cancelled ? nil : SpriteSubject(image: image, loadedID: loadedID)
    }
}

/// 스프라이트 1개(런타임 로드 + 캐시). 없으면 알 글리프. bob 으로 가벼운 상하 움직임.
/// animated=true 면 Gen-V GIF 프레임을 순환(미지원/오프라인이면 정적+bob 으로 폴백).
struct SpriteView: View {
    let speciesID: Int?
    var size: CGFloat = 84
    var bob: Bool = false
    var animated: Bool = false
    var shiny: Bool = false
    /// Front (everywhere) or back (battle screen's own mon; also user-toggleable per-mon on the
    /// floating pet). Part of needsReload/the .task identity below, same axis as shiny.
    var facing: SpriteFacing = .front
    /// GIF 프레임 지속의 하한(초). 0=원본 delay 그대로. >0 이면 fps 상한 + wakeup 코얼레싱을 적용해
    /// idle 배터리를 통제한다 — 항상 떠 있는 플로팅 펫과 메뉴바 GIF 가 **같은 규율**을 쓰게.
    /// 규율 = "캡이 존재한다(>0)"이며, 두 표면은 지금 같은 사용자 설정
    /// (`UsageStore.AnimationQuality.frameFloor`)을 읽는다. 값이 표면별로 갈릴 수는 있다 —
    /// 22px 메뉴바보다 큰 펫은 같은 fps 에서도 끊김이 더 보인다.
    /// 팝오버 등 일시적 표시는 0(기본)으로 두어 네이티브 fps 유지.
    var minFrameDelay: TimeInterval = 0
    /// Alternate appearance (Unown letter, Burmy cloak...). nil = the species' default look.
    var form: PokemonForm? = nil
    @State private var img: NSImage?
    @State private var up = false
    @State private var loadedID: Int?   // img 가 어느 speciesID 것인지(id 변경 시 갱신 판단)
    /// img 가 이로치 스프라이트인지 — 재로드 판정의 두 번째 축(근거는 needsReload).
    @State private var loadedShiny = false
    /// img 가 어느 facing 인지 — 재로드 판정의 세 번째 축(근거는 needsReload).
    @State private var loadedFacing: SpriteFacing = .front
    /// Which form img shows, the fourth reload axis (same trap as shiny and facing).
    @State private var loadedForm: PokemonForm?
    @State private var frames: [(image: NSImage, delay: TimeInterval)] = []
    @State private var frameIndex = 0

    init(speciesID: Int?, size: CGFloat = 84, bob: Bool = false, animated: Bool = false,
         shiny: Bool = false, facing: SpriteFacing = .front, minFrameDelay: TimeInterval = 0,
         form: PokemonForm? = nil) {
        self.speciesID = speciesID
        self.form = speciesID.flatMap { PokemonForm.resolved(speciesID: $0, form: form) }
        self.size = size
        self.bob = bob
        self.animated = animated
        self.shiny = shiny
        self.facing = facing
        self.minFrameDelay = minFrameDelay
        // 캐시에 있으면 즉시(동기) 표시 — 재렌더 플래시 방지 + 정적 스냅샷에서도 보임.
        // speciesID==nil(알 상태)이면 알 스프라이트를 시드(없으면 body 가 🥚 폴백).
        let cached = speciesID.map { SpriteLoader.cachedImage(speciesID: $0, shiny: shiny, facing: facing, form: self.form) } ?? SpriteLoader.cachedEggImage()
        _img = State(initialValue: cached)
        _loadedID = State(initialValue: (speciesID != nil && cached != nil) ? speciesID : nil)
        _loadedShiny = State(initialValue: shiny)
        _loadedFacing = State(initialValue: facing)
        _loadedForm = State(initialValue: self.form)
    }

    /// GIF 프레임 로드 task 의 정체성 — 바뀌면 재디코드·재솎아내기. **하한을 포함한다**:
    /// 프레임은 하한에 맞춰 솎아낸 결과물이라, 빠지면 fps 설정 변경이 종 교체까지 안 먹는다
    /// (`AppDelegate.menuSpriteKey` 와 같은 이유). 순수·테스트용.
    static func frameTaskID(speciesID: Int?, shiny: Bool, floor: TimeInterval) -> String {
        "\(speciesID.map(String.init) ?? "nil")-\(shiny)-\(floor)"
    }

    /// 디코드된 GIF 프레임 중 실제로 재생할 것 — 취소됐거나 2프레임 미만이면 빈 배열(정적 폴백).
    /// 취소 검사가 여기 있는 이유: `frames` 는 body 에서 `img` 보다 먼저 그려지므로, 취소된 로드가
    /// 뒤늦게 대입되면 새 주체(알) 위에 옛 개체의 GIF 가 정지 상태로 올라온다.
    static func framesToApply(_ decoded: [(image: NSImage, delay: TimeInterval)],
                              cancelled: Bool) -> [(image: NSImage, delay: TimeInterval)] {
        (cancelled || decoded.count < 2) ? [] : decoded
    }

    /// 현재 그리는 주체(순수 전이 입력).
    private var subject: SpriteSubject { SpriteSubject(image: img, loadedID: loadedID) }

    /// 전이 결과를 @State 로 되돌린다(State 세터는 nonmutating). 값이 그대로면 쓰지 않는다 —
    /// @State 는 같은 값을 써도 무효화가 돌아, 항상 떠 있는 펫에 불필요한 재렌더가 생긴다.
    private func apply(_ next: SpriteSubject) {
        guard next != subject else { return }
        img = next.image
        loadedID = next.loadedID
    }
    /// 정적 스프라이트를 다시 불러야 하는가 — 종이 바뀌었거나 **이로치 여부**나 **facing 이 뒤집혔을 때**.
    /// 순수·테스트용(frameDelay 와 같은 이유). 종만 비교하던 과거 판정은 도감의 이로치 토글에서
    /// .task 가 다시 돌아도 "이미 그 종을 로드했다"로 판정해 색이 안 바뀌는 회귀를 낳았다 — facing 도
    /// 같은 함정(플로팅 펫 앞/뒤 토글이 같은 종·이로치인 채 안 바뀌는 것처럼 보이는 회귀)이라 같이 본다.
    static func needsReload(loadedID: Int?, loadedShiny: Bool, id: Int, shiny: Bool,
                             loadedFacing: SpriteFacing = .front, facing: SpriteFacing = .front,
                             loadedForm: PokemonForm? = nil, form: PokemonForm? = nil) -> Bool {
        loadedID != id || loadedShiny != shiny || loadedFacing != facing || loadedForm != form
    }

    /// size×size 슬롯 안에서 이 이미지가 실제로 차지할 크기 — 원본 비율 유지(SpriteFit).
    /// 순수·테스트용. `.resizable()` 은 프레임을 그대로 채우므로(늘어남) 프레임을 미리 재서 넘긴다.
    /// 정사각 원본(정적 96×96·아이템 30×30)은 size×size 그대로라 기존 레이아웃과 동일하다.
    static func imageSize(for image: NSImage, box: CGFloat) -> CGSize {
        SpriteFit.size(for: image.size, box: box)
    }

    /// 비율 유지로 잰 이미지 프레임 + 바깥 size×size 슬롯. 바깥 슬롯을 유지하는 이유: 진화 라인·도감
    /// 그리드의 폭 계산(EvoLineView.rowWidth 등)이 칸을 정사각으로 전제한다 — 안쪽만 줄여야 안 흔들린다.
    @ViewBuilder
    private func fitted(_ image: NSImage) -> some View {
        let fit = Self.imageSize(for: image, box: size)
        Image(nsImage: image).resizable().interpolation(.none)
            .frame(width: fit.width, height: fit.height)
            .frame(width: size, height: size)
    }

    var body: some View {
        Group {
            if !frames.isEmpty {
                // GIF 애니메이션 경로 — 현재 프레임만 렌더. Gen-V GIF 캔버스는 종마다 비정사각이라
                // (잭키 36×66) 정사각으로 늘리면 뚱뚱해진다 → fitted 로 비율 유지.
                fitted(frames[frameIndex % frames.count].image)
            } else if let img {
                fitted(img)
            } else {
                Text("🥚").font(.system(size: size * 0.62)).frame(width: size, height: size)
            }
        }
        // GIF 재생 중엔 bob 정지(프레임 자체가 움직임) — 폴백/정적일 때만 상하 움직임
        .offset(y: bob && frames.isEmpty && up ? -3 : 0)
        .task(id: Self.frameTaskID(speciesID: speciesID, shiny: shiny, floor: minFrameDelay) + "-\(facing)-\(form?.rawValue ?? "")") {
            // animated 프레임은 id/shiny/facing 변경 시 항상 초기화(이전 개체 프레임 잔상 방지)
            frames = []
            frameIndex = 0
            guard let id = speciesID else {
                // 알 상태 — 정적 알 스프라이트 로드(애니메이션 알은 없음). 실패/오프라인이면 body 가 🥚 폴백.
                // 종 → 알(졸업·새 알)이면 이전 개체 이미지를 버려야 한다 — img 는 뷰 identity 가 살아있는 동안
                // 유지되고 플로팅 펫 패널은 졸업 때 재생성되지 않아, 안 버리면 옛 포켓몬이 계속 떠 있다.
                apply(subject.becomingEgg(cachedEgg: SpriteLoader.cachedEggImage()))
                if img == nil {
                    let egg = await SpriteLoader.eggImage()
                    if let next = subject.applyingEgg(egg, cancelled: Task.isCancelled) { apply(next) }
                }
                return
            }
            // 정적 스프라이트 먼저(즉시 표시 + 폴백 보장).
            // 캐시 시드로 이미 같은 종·같은 이로치 여부·같은 facing이면 재요청 생략(플래시 방지)
            if Self.needsReload(loadedID: loadedID, loadedShiny: loadedShiny, id: id, shiny: shiny,
                                 loadedFacing: loadedFacing, facing: facing, loadedForm: loadedForm, form: form) {
                let loaded = await SpriteLoader.image(speciesID: id, animated: false, shiny: shiny, facing: facing, form: form)
                // 취소된 로드는 반영하지 않는다(#138). 이로치·facing 축은 **반영될 때만** 기록해
                // subject(종)와 loadedShiny/loadedFacing 이 어긋나 다음 판정이 틀어지는 것을 막는다.
                if let next = subject.applyingLoad(loaded, for: id, cancelled: Task.isCancelled) {
                    apply(next)
                    loadedShiny = shiny
                    loadedFacing = facing
                    loadedForm = form
                }
            }
            guard animated else { return }
            // animated GIF 시도(shiny 미제공 종은 일반 GIF 폴백) → 프레임 2개 이상이면 순환 루프
            guard let data = await SpriteStore.shared.recoveringAnimatedData(speciesID: id, shiny: shiny,
                                                                             facing: facing, form: form) else { return }
            // 단일 프레임/디코드 실패 → 정적 폴백. 취소됐으면 아예 반영하지 않는다(빈 배열이라 아래서 종료).
            let ready = Self.framesToApply(GIFDecoder.frames(from: data), cancelled: Task.isCancelled)
            guard !ready.isEmpty else { return }
            // fps 캡을 여기서 한 번 적용한다(루프에서 프레임마다 늘리면 재생 속도가 느려진다 —
            // `GIFDecoder.capFrameRate` 주석 참조). floor=0(팝오버)이면 그대로 통과한다.
            frames = GIFDecoder.capFrameRate(ready, floor: minFrameDelay)
            // delay 기반 프레임 advance. .task 취소 시(speciesID 변경/뷰 소멸) 루프 종료 — 누수 없음
            while !Task.isCancelled {
                let delay = frames[frameIndex % frames.count].delay
                // minFrameDelay>0(플로팅 펫): tolerance 로 wakeup 코얼레싱 — 메뉴바 `Timer.tolerance`
                // 와 같은 규율(항상 뜬 표면의 idle 배터리 통제). 0 이면 코얼레싱 없이 네이티브.
                // 코얼레싱 배수는 메뉴바와 공유한다 — 늦게만 발화하므로 크게 두면 재생이 늘어진다
                // (`AppDelegate.menuFrameTolerance` 주석).
                try? await Task.sleep(
                    for: .seconds(delay),
                    tolerance: minFrameDelay > 0 ? .seconds(delay * AppDelegate.menuFrameTolerance) : .zero)
                if Task.isCancelled { break }
                frameIndex = (frameIndex + 1) % frames.count
            }
        }
        .onAppear {
            guard bob else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { up = true }
        }
    }
}

/// 진화 라인(초기→최종, 다음 후보 미리보기). done/cur/future.
///
/// 분기 라인은 "현재 경로 + 다음 후보 전부"라 길다(이브이 = 본체 1 + 후보 8 → 40pt 기준 472pt).
/// 폭 제한 없는 HStack 은 팝오버 콘텐츠 폭(332pt)을 넘고, **넘친 자식이 부모 VStack 폭을 부풀려
/// 팝오버 전체가 좌우로 잘린다**(진화줄뿐 아니라 탭바·합계까지). `maxWidth` 를 주면 그 폭 안에서
/// 가로 스크롤한다 — 썸네일 크기는 유지하고, 가장자리 페이드 + 셰브론으로 스크롤 가능함을 알린다.
/// Search, shiny-only and sort controls shared by the Pokédex grid and the catch log (upstream #329).
/// Generic over the sort, since the grid sorts species and the log sorts individuals.
struct DexFilterBar<Sort: CaseIterable & Identifiable & Hashable>: View where Sort.AllCases: RandomAccessCollection {
    let l: L
    @Binding var query: String
    @Binding var shinyOnly: Bool
    @Binding var sort: Sort
    let defaultSort: Sort
    let label: (Sort) -> String

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).font(.system(size: 11))
                TextField(l.dexSearchPlaceholder, text: $query)
                    .textFieldStyle(.plain).font(.system(size: 11))
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(l.clearFilters)
                }
            }
            .padding(.horizontal, 6).padding(.vertical, 4)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.2), lineWidth: 0.5))

            Button { shinyOnly.toggle() } label: {
                Image(systemName: shinyOnly ? "sparkles" : "sparkle")
                    .font(.system(size: 11, weight: shinyOnly ? .bold : .regular))
                    .foregroundStyle(shinyOnly ? Color.yellow : Color.secondary)
                    .frame(width: 16, height: 16)
                    .padding(.horizontal, 6).padding(.vertical, 4)
                    .background(shinyOnly ? Color.yellow.opacity(0.18) : Color(nsColor: .controlBackgroundColor),
                                in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(shinyOnly ? Color.yellow.opacity(0.6) : Color.secondary.opacity(0.2), lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .help(l.filterShinyOnly)
            .accessibilityLabel(l.filterShinyOnly)

            Menu {
                ForEach(Array(Sort.allCases)) { option in
                    Button { sort = option } label: {
                        if sort == option { Label(label(option), systemImage: "checkmark") } else { Text(label(option)) }
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 11))
                    .foregroundStyle(sort != defaultSort ? Color.accentColor : Color.secondary)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(l.sortTitle)
            .accessibilityLabel(l.sortTitle)
        }
    }
}

/// A page arrow with a 22pt square hit area around the ~7x12pt glyph, which clicks often missed
/// (upstream #380). The frame's own padding is the gap to the page number (the footer drops its
/// spacing to match), and the fixed 18pt footer lets the taller hit area overflow without moving
/// anything. Checked in the running app: clicks 7 and 10pt from the glyph's centre page, 12pt don't.
/// No negative padding: clicks only land inside a view's layout frame, so it would undo this.
struct PagerButton: View {
    let forward: Bool
    let label: String
    let action: () -> Void
    static let hitSize: CGFloat = 22

    var body: some View {
        Button(action: action) {
            Image(systemName: forward ? "chevron.right" : "chevron.left")
                .frame(width: Self.hitSize, height: Self.hitSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A sprite that opens its species' Pokédex page, or plain content when `action` is nil.
struct DexLink<Content: View>: View {
    let action: (() -> Void)?
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        if let action {
            Button(action: action) { content }
                .buttonStyle(.plain)
                .help(label)
                .accessibilityHint(label)
        } else {
            content
        }
    }
}

struct EvoLineView: View {
    let nodes: [EvoLineItem]
    let mysteryLabel: String
    var thumb: CGFloat = 40
    var shiny: Bool = false     // 개체가 shiny 면 라인 전체를 shiny 스프라이트로
    var names: [Int: String]? = nil   // 제공되면 각 스프라이트 밑에 작은 이름 라벨(도감 단계별 이름)
    /// 한 줄이 쓸 수 있는 가로 폭. 기본 .infinity = 제한 없음(스크롤 없이 나열).
    var maxWidth: CGFloat = .infinity
    /// Opens a species' Pokédex page. Only species `canOpen` allows become links; eggs, "?" and
    /// stages not reached yet stay inert.
    var onOpenSpecies: ((Int) -> Void)? = nil
    var canOpen: (Int) -> Bool = { _ in false }
    var openLabel = ""
    /// The individual's form, resolved per stage (a later stage without forms shows its usual look).
    var form: PokemonForm? = nil

    private static let spacing: CGFloat = 2
    /// 화살표 칸 폭 = 썸네일 × 이 비율. 고정 frame 을 줘 SF Symbol 글리프 폭에 의존하지 않게 한다 —
    /// rowWidth 가 실제 렌더 폭과 어긋나면 스크롤 판정이 틀어진다.
    private static let arrowRatio: CGFloat = 0.25
    /// 이름 라벨이 썸네일보다 넓어질 수 있는 최대치.
    private static let nameSlack: CGFloat = 6
    private static let fadeWidth: CGFloat = 24

    @State private var scrollX: CGFloat = 0        // 현재 가로 스크롤 오프셋
    @State private var contentWidth: CGFloat = 0   // 실제 렌더된 한 줄 폭(측정값)

    /// 한 줄이 차지하는 가로 폭. 레이아웃과 같은 식을 쓰는 순수 함수 — 이름 라벨은 상한만 알 수
    /// 있어(`.frame(maxWidth:)`) names 가 있으면 실제 폭이 이 값 이하일 수 있다.
    static func rowWidth(count: Int, thumb: CGFloat, hasNames: Bool) -> CGFloat {
        guard count > 0 else { return 0 }
        let column = thumb + (hasNames ? nameSlack : 0)
        let arrows = CGFloat(count - 1) * thumb * arrowRatio
        // 아이템 수 = 썸네일 count + 화살표 (count-1) → 사이 간격은 (2*count - 2)개
        let gaps = CGFloat(2 * count - 2) * spacing
        return CGFloat(count) * column + arrows + gaps
    }

    /// 스크롤 컨테이너가 필요한가 — 한 줄이 `maxWidth` 를 넘는가. 순수 함수(오버플로 회귀 테스트 대상).
    /// 안 넘으면 기존과 완전히 동일한 평범한 HStack 을 그린다(대부분의 2~3단계 라인).
    static func needsScroll(count: Int, thumb: CGFloat, hasNames: Bool, maxWidth: CGFloat) -> Bool {
        guard maxWidth.isFinite, maxWidth > 0 else { return false }
        return rowWidth(count: count, thumb: thumb, hasNames: hasNames) > maxWidth
    }

    var body: some View {
        if Self.needsScroll(count: nodes.count, thumb: thumb,
                            hasNames: names != nil, maxWidth: maxWidth) {
            scrollableRow
        } else {
            row
        }
    }

    // MARK: 스크롤 라인 + 스크롤 가능 신호

    /// 어느 쪽에 스크롤 여지가 남았는지 — 페이드와 셰브론이 공유하는 순수 판정.
    /// 남은 쪽에만 띄워야 끝에 도달한 뒤 "눌러도 안 움직이는 셰브론"이 남지 않는다.
    static func scrollAffordance(scrollX: CGFloat, contentWidth: CGFloat,
                                 maxWidth: CGFloat) -> (back: Bool, forward: Bool) {
        guard contentWidth > maxWidth + 0.5 else { return (false, false) }
        return (scrollX > 0.5, scrollX < contentWidth - maxWidth - 0.5)
    }

    /// 페이드/셰브론 판정에 쓸 한 줄 폭. 측정 전(첫 프레임)엔 rowWidth 추정치를 쓴다 — 측정값만
    /// 믿으면 팝오버를 연 직후 한 프레임 동안 "스크롤 가능" 신호가 없어 그냥 잘린 것처럼 보인다.
    private var effectiveContentWidth: CGFloat {
        contentWidth > 0 ? contentWidth
                         : Self.rowWidth(count: nodes.count, thumb: thumb, hasNames: names != nil)
    }
    private var canScrollBack: Bool {
        Self.scrollAffordance(scrollX: scrollX, contentWidth: effectiveContentWidth,
                              maxWidth: maxWidth).back
    }
    private var canScrollForward: Bool {
        Self.scrollAffordance(scrollX: scrollX, contentWidth: effectiveContentWidth,
                              maxWidth: maxWidth).forward
    }

    private var scrollableRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                row
                    .background(
                        GeometryReader { geo in
                            let frame = geo.frame(in: .named(Self.scrollSpace))
                            Color.clear
                                .onChange(of: frame.minX, initial: true) { _, minX in scrollX = -minX }
                                .onChange(of: frame.width, initial: true) { _, w in contentWidth = w }
                        }
                    )
            }
            // 페이드+셰브론이 같은 역할을 하고, "스크롤 막대 항상 표시" 설정에선 두꺼운 legacy
            // 스크롤러가 줄 높이까지 먹는다. `.hidden` 은 그 경우를 못 막아 `.never` 여야 한다.
            .scrollIndicators(.never)
            .coordinateSpace(name: Self.scrollSpace)
            .frame(maxWidth: maxWidth, alignment: .leading)
            // 넘치는 쪽 가장자리를 흐리게 — 잘린 게 아니라 "이어진다"는 표시.
            .mask(edgeFade)
            .overlay(alignment: .topLeading) { chevron(forward: false, proxy: proxy) }
            .overlay(alignment: .topTrailing) { chevron(forward: true, proxy: proxy) }
            .animation(.easeInOut(duration: 0.15), value: canScrollBack)
            .animation(.easeInOut(duration: 0.15), value: canScrollForward)
        }
    }

    private static let scrollSpace = "evoLineScroll"

    /// 스크롤 여지가 있는 쪽만 페이드아웃하는 마스크(가운데는 불투명).
    private var edgeFade: some View {
        let f = Self.fadeWidth / maxWidth   // 이 경로는 needsScroll 통과 = maxWidth 유한·양수
        return LinearGradient(
            stops: [
                .init(color: canScrollBack ? .clear : .black, location: 0),
                .init(color: .black, location: f),
                .init(color: .black, location: 1 - f),
                .init(color: canScrollForward ? .clear : .black, location: 1),
            ],
            startPoint: .leading, endPoint: .trailing)
    }

    /// 한 화면씩 넘기는 셰브론. 스크롤 여지가 있는 쪽에만 떠서 신호를 겸한다
    /// (스크롤바를 껐으므로 이게 유일한 시각 단서이자 마우스 사용자의 조작 수단).
    @ViewBuilder
    private func chevron(forward: Bool, proxy: ScrollViewProxy) -> some View {
        if forward ? canScrollForward : canScrollBack {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    // 앵커는 항상 .leading — 콘텐츠 끝을 넘는 요청이 clamp 되어 끝에 정확히 닿는다.
                    // .trailing 은 마지막 칸에서 끝에 못 미쳐 멈췄다(실측).
                    proxy.scrollTo(pageTarget(forward: forward), anchor: .leading)
                }
            } label: {
                Image(systemName: forward ? "chevron.right" : "chevron.left")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, height: 16)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .padding(forward ? .trailing : .leading, 1)
            .padding(.top, max(0, thumb / 2 - 8))   // 16pt 버튼의 중심을 스프라이트 중심에
            .transition(.opacity)
        }
    }

    private func pageTarget(forward: Bool) -> Int {
        Self.pageTarget(forward: forward, scrollX: scrollX, count: nodes.count,
                        thumb: thumb, hasNames: names != nil, maxWidth: maxWidth)
    }

    /// 셰브론 한 번에 이동할 칸 인덱스 — 왼쪽 끝 칸에서 "한 화면에 보이는 칸 수"만큼 앞/뒤로.
    /// 현재 위치 기준이라 누를 때마다 목표가 바뀐다(고정 목표는 재클릭 시 제자리 — 겪은 회귀).
    static func pageTarget(forward: Bool, scrollX: CGFloat, count: Int,
                           thumb: CGFloat, hasNames: Bool, maxWidth: CGFloat) -> Int {
        guard count > 0 else { return 0 }
        let stride = thumb + (hasNames ? nameSlack : 0) + thumb * arrowRatio + spacing * 2
        let visible = max(1, Int(maxWidth / stride))
        let first = max(0, Int((scrollX / stride).rounded()))
        return min(max(0, first + (forward ? visible : -visible)), count - 1)
    }

    // MARK: 라인 본체

    private var row: some View {
        HStack(alignment: .top, spacing: Self.spacing) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { i, node in
                if i > 0 {
                    Image(systemName: "arrow.right").font(.system(size: thumb * 0.2))
                        .foregroundStyle(.tertiary)
                        .frame(width: thumb * Self.arrowRatio)
                        .padding(.top, thumb * 0.4)   // 스프라이트 세로 중앙에 정렬
                }
                VStack(spacing: 1) {
                    Group {
                        switch node.content {
                        case .species(let id):
                            DexLink(action: node.state == .future || !canOpen(id) ? nil : onOpenSpecies.map { open in { open(id) } },
                                    label: openLabel) {
                                SpriteView(speciesID: id, size: thumb, shiny: shiny, form: form)
                            }
                        case .mystery:
                            Text("?")
                                .font(.system(size: thumb * 0.55, weight: .bold, design: .rounded))
                                .frame(width: thumb, height: thumb)
                                .accessibilityLabel(Text(mysteryLabel))
                        }
                    }
                        .opacity(node.state == .future ? 0.32 : 1)
                        .saturation(node.state == .future ? 0.4 : 1)
                        .overlay(alignment: .bottom) {
                            if node.state == .current {
                                Circle().fill(Color.accentColor).frame(width: 4, height: 4).offset(y: 2)
                            }
                        }
                    if let names, case .species(let id) = node.content {
                        Text(names[id] ?? "…")
                            .font(.system(size: 8)).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: thumb + Self.nameSlack)
                    }
                }
                .frame(width: thumb + (names == nil ? 0 : Self.nameSlack))
                .id(i)   // 셰브론 페이징(ScrollViewProxy.scrollTo) 대상
            }
        }
    }
}

/// 팝오버 상단 — 현재 포켓몬 + 진화 진행 + 부화/진화 연출.
/// Growth bar. Hovering 300 ms grows it with a small spring "plop" and reveals the exact numbers
/// ("X / Y · Z%") inside; leaving shrinks it back. The expanded height is always reserved, so the
/// hover never moves the layout or resizes the popover.
@MainActor
struct LabeledProgressBar: View {
    let value: Double
    let label: String
    @State private var expanded = false
    @State private var hoverTask: Task<Void, Never>?

    private static let collapsedHeight: CGFloat = 6
    private static let expandedHeight: CGFloat = 12

    var body: some View {
        Capsule().fill(Color.secondary.opacity(0.2))
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule().fill(Color.orange).frame(width: geo.size.width * min(1, max(0, value)))
                }
            }
            .overlay {
                Text(label)
                    .font(.system(size: 9, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 6)
                    .opacity(expanded ? 1 : 0)
                    // In after the bar has grown; out at once so it never squeezes into the thin bar.
                    .animation(expanded ? .easeIn(duration: 0.12).delay(0.12) : .easeOut(duration: 0.06),
                               value: expanded)
            }
            .clipShape(Capsule())
            .frame(height: expanded ? Self.expandedHeight : Self.collapsedHeight)
            .frame(height: Self.expandedHeight)
            .contentShape(Rectangle())
            .onHover { hovering in
                hoverTask?.cancel()
                if hovering {
                    hoverTask = Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        guard !Task.isCancelled else { return }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { expanded = true }
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.18)) { expanded = false }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityValue(label)
    }
}


struct CompanionHeader: View {
    /// Hover tooltip for the growth bars: "X / Y · Z%". Used is clamped to total (egg usage can
    /// overshoot while a hatch retry is pending) and the percent floors, so 100% means done.
    nonisolated static func progressDetail(used: Int, total: Int) -> String {
        let used = min(used, total)
        let percent = total > 0 ? used * 100 / total : 0
        return "\(TokenFormatter.compact(used)) / \(TokenFormatter.compact(total)) · \(percent)%"
    }


    let store: CompanionStore
    @Environment(PopoverNavigation.self) private var nav
    // 연출 상태 — 부화/진화 순간 흰 플래시 + 스프링 스케일(본가 진화 신 오마주)
    @State private var flashOpacity: Double = 0
    @State private var celebScale: CGFloat = 1
    @State private var shinyBurst = false
    @State private var dittoBurst = false   // 메타몽 리빌 🎭 버스트
    @State private var seenSeq = -1     // 재생 완료한 celebrationSeq (팝오버 재오픈 시 1회 재생 보장)
    @State private var eggWiggle = false
    // 사탕 "+XP" 순간 표시 (진화 없이 부분 진행일 때도 피드백)
    @State private var seenCandySeq = -1
    @State private var candyXPShown = false
    @State private var candyXPAmount = 0     // 표시 순간 캡처(consume 후에도 텍스트 유지)
    // 민트 사용 시 "반짝" 스파클 (성격 변경 피드백 — 텍스트 없이 짧은 이펙트)
    @State private var seenMintSeq = -1
    @State private var mintSparkle = false

    /// 부화 임박(90%+) — 알이 흔들리고 문구가 바뀐다.
    private var eggImminent: Bool { store.isEgg && store.eggProgress >= 0.9 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                DexLink(action: store.trainingSpeciesID.flatMap { id in
                            store.state.ownsSpecies(id) ? { nav.openDex(id) } : nil },
                        label: store.l.openInPokedex) {
                    SpriteView(speciesID: store.trainingSpeciesID, size: 76, bob: true, animated: true,
                               shiny: store.trainingIsShiny, form: store.trainingForm)
                }
                    .frame(width: 76, height: 76)
                    .background(Color.secondary.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .rotationEffect(.degrees(eggImminent && eggWiggle ? 5 : (eggImminent ? -5 : 0)))
                    .scaleEffect(celebScale)
                    .overlay(RoundedRectangle(cornerRadius: 12).fill(.white).opacity(flashOpacity))
                    .overlay(alignment: .topTrailing) {
                        if shinyBurst {
                            Text("✨").font(.system(size: 22))
                                .transition(.scale.combined(with: .opacity))
                                .offset(x: 6, y: -6)
                        }
                    }
                    .overlay(alignment: .top) {
                        if dittoBurst {
                            Text("🎭").font(.system(size: 26))
                                .transition(.scale.combined(with: .opacity))
                                .offset(y: -12)
                        }
                    }
                    .overlay(alignment: .top) {
                        if candyXPShown {
                            Text("+\(TokenFormatter.compact(candyXPAmount)) XP")
                                .font(.caption.weight(.bold)).foregroundStyle(.orange)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(.regularMaterial, in: Capsule())
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                                .offset(y: -16)
                        }
                    }
                    .overlay {
                        if mintSparkle {
                            ZStack {
                                Text("✨").font(.system(size: 22)).offset(x: -11, y: -9)
                                Text("✨").font(.system(size: 15)).offset(x: 13, y: 5)
                                Text("✨").font(.system(size: 12)).offset(x: 1, y: 13)
                            }
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.displayName).font(.callout.weight(.semibold))
                        if let level = store.currentLevel {
                            Text(store.l.pcLevel(level)).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        if store.trainingIsShiny { Text("✨").font(.system(size: 11)) }
                        if let r = store.rarity {
                            Text(store.l.rarityLabel(r).uppercased()).font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(rarityColor(r)).foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        Spacer(minLength: 4)
                        // 알 인큐베이션 중엔 안 보인다 — 플로팅 펫은 개체(MonState) 단위라 아직 핀할
                        // 대상이 없다(부화하면 활성 개체가 생기고 그때 나타난다).
                        if let mon = store.trainingMon {
                            Button {
                                store.setFloating(!mon.isFloating, for: mon.id)
                            } label: {
                                Image(systemName: mon.isFloating ? "pin.slash" : "pin")
                                    .font(.system(size: 10))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(mon.isFloating ? Color.accentColor : Color.secondary)
                            .help(mon.isFloating ? store.l.pcUnsetFloating : store.l.pcSetFloating)
                        }
                    }
                    if store.hasActive {
                        // 단계 + 성격(부화 시 확정된 개체 아이덴티티)
                        let nature = store.currentNature.map { " · \($0.name(store.language))" } ?? ""
                        HStack(spacing: 4) {
                            Text(store.stageText + nature).font(.caption2).foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            // Locking a fully-evolved mon has nothing left to block, so the toggle
                            // only shows up while there's still a next form to hold back.
                            if !store.isFinalStage, let mon = store.trainingMon {
                                Button {
                                    store.setEvolutionLocked(!mon.evolutionLocked, for: mon.id)
                                } label: {
                                    Image(systemName: mon.evolutionLocked ? "lock.fill" : "lock.open")
                                        .font(.system(size: 10))
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(mon.evolutionLocked ? Color.orange : Color.secondary)
                                .help(mon.evolutionLocked ? store.l.evolutionLockedHelp : store.l.evolutionUnlockedHelp)
                            }
                        }
                        LabeledProgressBar(value: store.progress,
                                           label: Self.progressDetail(used: store.trainingMon?.usedAtStage ?? 0,
                                                                      total: store.threshold))
                        if store.tokensToNext > 0 {
                            let amount = TokenFormatter.compact(store.tokensToNext)
                            Text(store.isFinalStage ? store.l.toGraduation(amount) : store.l.toNextEvolution(amount))
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                    } else {
                        // 알 인큐베이션 — 부화까지 진행 (임박 시 문구·색 전환)
                        HStack(spacing: 6) {
                            Text(eggImminent ? store.l.eggImminent : store.l.eggIncubating)
                                .font(.caption2)
                                .foregroundStyle(eggImminent ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                            // 등급 보증 알이면 무엇을 품고 있는지 — 도감 칩과 같은 라벨·색.
                            // 알 스프라이트는 한 장뿐이라 등급 구분은 이 배지가 유일한 신호다.
                            if let guarantee = store.eggGuarantee {
                                Text(store.l.eggGuaranteeHint(guarantee)).font(.system(size: 8, weight: .bold))
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(rarityColor(guarantee)).foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            if store.activeEggIsFromDayCare {
                                Label(store.l.dayCareEggHint, systemImage: "house.fill")
                                    .font(.system(size: 8, weight: .bold)).foregroundStyle(.green)
                            }
                        }
                        LabeledProgressBar(value: store.eggProgress,
                                           label: Self.progressDetail(used: store.state.eggUsage,
                                                                      total: PokemonBalance.eggHatchThreshold))
                        Text(store.l.eggToHatch(TokenFormatter.compact(store.eggTokensToHatch)))
                            .font(.caption2).foregroundStyle(.tertiary)
                        // 첫 실행(적립 0) — 정적 알 앞에서 "고장났나" 오해 방지용 한 줄 안내
                        if !store.eggStarted {
                            Text(store.l.eggFirstRunHint)
                                .font(.caption2).foregroundStyle(.tertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text(store.statusLine).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
            }
            if store.hasActive, !store.lineNodes.isEmpty {
                // 폭을 안 주면 분기 라인(이브이)이 넘쳐 팝오버 콘텐츠 전체가 좌우로 잘린다.
                EvoLineView(nodes: store.lineNodes, mysteryLabel: store.l.unknownNextEvolution, shiny: store.trainingIsShiny,
                            maxWidth: PopoverMetrics.contentWidth,
                            onOpenSpecies: { nav.openDex($0) }, canOpen: { store.state.ownsSpecies($0) },
                            openLabel: store.l.openInPokedex, form: store.trainingMon?.form)
            }
            if let g = store.justGraduated {
                Text(store.l.graduated(g))
                    .font(.caption2).foregroundStyle(.orange)
            }
            if store.hasReadyDayCareEgg {
                Label(store.l.dayCareEggReadyBanner, systemImage: "house.fill")
                    .font(.caption2.weight(.semibold)).foregroundStyle(.green)
            }
        }
        .onAppear {
            playCelebrationIfNeeded()
            showCandyXPIfNeeded()
            showMintIfNeeded()
            syncEggWiggle()
        }
        .onChange(of: store.celebrationSeq) { playCelebrationIfNeeded() }
        .onChange(of: store.candyFeedbackSeq) { showCandyXPIfNeeded() }
        .onChange(of: store.mintFeedbackSeq) { showMintIfNeeded() }
        .onChange(of: eggImminent) { syncEggWiggle() }
    }

    /// 부화/진화 연출 1회 재생 — 흰 플래시 페이드아웃 + 스프링 팝. shiny 부화는 ✨ 버스트 추가.
    private func playCelebrationIfNeeded() {
        guard let c = store.celebration, store.celebrationSeq != seenSeq else { return }
        seenSeq = store.celebrationSeq
        store.consumeCelebration()
        flashOpacity = 0.85
        celebScale = 0.6
        withAnimation(.easeOut(duration: 0.8)) { flashOpacity = 0 }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { celebScale = 1 }
        if case .hatch(shiny: true) = c {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.5).delay(0.3)) { shinyBurst = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                withAnimation(.easeOut(duration: 0.5)) { shinyBurst = false }
            }
        }
        // 메타몽 리빌 — 위장체→메타몽 스프라이트 교체를 플래시가 덮고, 🎭 버스트(이로치면 ✨ 동반).
        if case .dittoReveal(let shiny) = c {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.5).delay(0.25)) { dittoBurst = true }
            if shiny {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5).delay(0.45)) { shinyBurst = true }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                withAnimation(.easeOut(duration: 0.5)) { dittoBurst = false; shinyBurst = false }
            }
        }
    }

    /// 사탕 사용 "+XP" 1회 표시. store 를 consume 해 1회성 보장 — 다른 탭 갔다 홈 재진입해
    /// CompanionHeader 가 재마운트(@State 초기화)돼도 다시 뜨지 않는다(회귀 수정).
    private func showCandyXPIfNeeded() {
        guard store.candyFeedbackAmount > 0, store.candyFeedbackSeq != seenCandySeq else { return }
        seenCandySeq = store.candyFeedbackSeq
        candyXPAmount = store.candyFeedbackAmount
        store.consumeCandyFeedback()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { candyXPShown = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            withAnimation(.easeOut(duration: 0.4)) { candyXPShown = false }
        }
    }

    /// 민트 사용 "반짝" 스파클 1회 재생 — 사탕과 동일 1회성 계약(consume 로 재마운트 재생 방지). 텍스트 없음.
    private func showMintIfNeeded() {
        guard store.mintFeedbackNature != nil, store.mintFeedbackSeq != seenMintSeq else { return }
        seenMintSeq = store.mintFeedbackSeq
        store.consumeMintFeedback()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { mintSparkle = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(.easeOut(duration: 0.4)) { mintSparkle = false }
        }
    }

    private func syncEggWiggle() {
        if eggImminent {
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) { eggWiggle = true }
        } else {
            withAnimation(.default) { eggWiggle = false }
        }
    }

}

/// 희귀도 1종 캡슐 — 색 점 + 라벨 + 개수. 선택 시 원색 링 + 체크마크로 강조.
/// (solid 채움 대신 링+체크 — green/orange 위 흰 텍스트 대비 문제 회피 + 라이트/다크 양쪽 가독.
///  텍스트는 .primary 라 모드 자동 적응, 색 정체성은 점·링·체크로 유지 → 엔트리 배지와 안 어긋남.)
/// 0이면 흐리게(필터 불가).
struct RarityTally: View {
    let label: String
    let count: Int
    let color: Color
    var isSelected: Bool = false      // 이 희귀도로 필터 활성 → 원색 링 + 체크
    var body: some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.system(size: 9, weight: isSelected ? .semibold : .medium))
            Text("\(count)").font(.system(size: 9, weight: .bold))
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 7, weight: .bold)).foregroundStyle(color)
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(color.opacity(isSelected ? 0.22 : 0.12))
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(isSelected ? color : color.opacity(0.35),
                                        lineWidth: isSelected ? 1.5 : 0.5))
        .opacity(count == 0 ? 0.4 : 1)
    }
}

/// 포획 로그 요약 헤더 — 총 개체 수 + 희귀도별 개체 수 캡슐.
/// 개수 단위가 개체(store.dexCount)라 종 단위인 도감 헤더와 공유하지 않는다.
struct DexSummaryHeader: View {
    let store: CompanionStore
    let selected: Rarity?                  // nil = 필터 없음(전체)
    let onSelect: (Rarity) -> Void         // 캡슐 탭 → 토글
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(store.l.catchLogTitle).font(.callout.weight(.semibold))
                Text(store.l.dexTotal(store.dexEntries.count))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                ForEach(rarityDisplayOrder, id: \.self) { r in
                    let count = store.dexCount(r)
                    Button { onSelect(r) } label: {
                        RarityTally(
                            label: store.l.rarityLabel(r), count: count, color: rarityColor(r),
                            isSelected: selected == r)
                    }
                    .buttonStyle(.plain)
                    .disabled(count == 0)          // 0마리 희귀도는 필터 불가
                    .help(store.l.dexFilterHint)
                }
            }
        }
    }
}

/// 컬렉션 탭 세그먼트 — 도감(종 단위 영구 언락) / PC(소유한 모든 개체) / 포획 로그(합류 기록).
private enum CollectionSegment: Hashable { case dex, pc, log, badges }

/// 컬렉션 탭 — 도감·PC·포획 로그·배지를 하위 세그먼트로 전환한다.
///
/// 네 화면은 같은 데이터를 다른 축으로 본다:
///  - **도감**: 종 1개 = 1칸, 영구 언락(개체를 나중에 잃어도 안 지워진다). 같은 라인을 여러 번
///    키워도 한 칸으로 접힌다(종 정보만).
///  - **PC**: 지금 소유한 개체 1마리 = 1칸(도감과 같은 4×6 격자). 칸을 탭하면 개체 상세 화면이
///    열리고, 거기서 진화 잠금·훈련 전환을 한다.
///  - **로그**: 파티에 합류한 개체 1마리 = 1행(합류 시각순, 알/거래 표시). 같은 라인이 여러 행으로
///    나오는 게 정상 — 성격·합류 시각처럼 개체에 딸린 정보는 여기에만 있다.
///  - **배지**: 배틀에서 딴 GymBadge — 지역별로 묶은 고정 목록(65개 전부 항상 보임, 잠김/획득
///    상태만 다름). 다른 세 세그먼트와 달리 페이지가 없다 — 종/개체처럼 늘어나는 컬렉션이 아니라
///    고정된 체크리스트라 스크롤 하나로 충분하다.
/// 상위 탭(PopoverTab)은 그대로 4개 — 세그먼트 폭(332/4)도 짧은 라벨엔 여전히 넉넉하다.
struct CollectionView: View {
    let store: CompanionStore
    @Environment(PopoverNavigation.self) private var nav
    @State private var segment: CollectionSegment = .pc
    /// 로그 전용 희귀도 필터. 도감은 개수 단위가 종이라 자기 필터를 따로 갖는다(DexGridView).
    @State private var selectedRarity: Rarity?
    @State private var logQuery = ""
    @State private var logShinyOnly = false
    @State private var logSort: CompanionStore.CatchLogSortOption = .recentFirst

    /// 세 세그먼트 공통 높이 — 상점·가방과 같은 520. 세그먼트를 전환할 때도, 탭을 넘나들 때도
    /// 팝오버가 리사이즈되지 않는다.
    ///
    /// 예산: 520 − 세그먼트 24 − 헤더 39 − 하단 줄 18 − 간격 24 = 격자 415. 6행 spacing 4 면
    /// 행이 65.8 이고, 칸 여백 6 과 이름 12 를 빼면 스프라이트에 47.8 이 남는다(현재 44).
    ///
    /// PC 개체 상세 화면(MonDetailView)은 이 예산보다 콘텐츠가 길어질 수 있지만(스탯·IV/EV 레이더·
    /// 비타민까지 다 쌓으면), 그렇다고 이 상수를 키우진 않는다 — 도감/로그처럼 그 화면도 자체
    /// ScrollView 로 넘치는 만큼만 스크롤하게 해서, 격자·로그는 원래 예산 그대로 유지한다.
    private static let contentHeight: CGFloat = 520

    /// 선택된 희귀도만 노출(없으면 전체). 상단 캡슐 토글로 설정.
    private var visibleEntries: [DexEntry] {
        store.filteredDexEntries(query: logQuery, rarity: selectedRarity, shinyOnly: logShinyOnly, sort: logSort)
    }

    var body: some View {
        if store.dexEntries.isEmpty {
            emptyState   // 셋 다 비어 있으니 세그먼트를 그리지 않는다
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Picker("", selection: $segment) {
                    Text(store.l.pcTitle).tag(CollectionSegment.pc)
                    Text(store.l.dexTitle).tag(CollectionSegment.dex)
                    Text(store.l.catchLogTitle).tag(CollectionSegment.log)
                    Text(store.l.gymBadgesTitle).tag(CollectionSegment.badges)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                switch segment {
                case .dex: DexGridView(store: store, link: Bindable(nav).dexSpeciesLink)
                case .pc: PartyGridView(store: store)
                case .log: catchLog
                case .badges: BadgesGridView(store: store)
                }
            }
            .frame(height: Self.contentHeight)
            .onChange(of: nav.dexSpeciesLink, initial: true) {
                if nav.dexSpeciesLink != nil { segment = .dex }
            }
        }
    }

    /// 포획 로그 — 개체 단위 기록. 필터(요약 헤더)는 고정, 목록만 스크롤한다
    /// (아래로 내리는 중에도 희귀도 필터를 토글할 수 있다).
    private var catchLog: some View {
        VStack(alignment: .leading, spacing: 8) {
            DexSummaryHeader(store: store, selected: selectedRarity) { r in
                withAnimation(.easeInOut(duration: 0.15)) {
                    selectedRarity = (selectedRarity == r) ? nil : r
                }
            }
            // maxHeight 는 팝오버 재오픈 시 ScrollView fitting size 가 작게 잡혀 크기가 줄어드는
            // 문제가 있어, 바깥 VStack 을 height 로 고정해 스크롤 영역이 나머지를 채우게 한다.
            DexFilterBar(l: store.l, query: $logQuery, shinyOnly: $logShinyOnly, sort: $logSort,
                         defaultSort: .recentFirst, label: { store.l.label(for: $0) })
            if visibleEntries.isEmpty {
                Text(store.l.noSearchResults).font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    // The log only grows. Building every row up front loads every row's evolution-line
                    // sprites on entry, so rows are built as they scroll into view (upstream 184c5f41).
                    LazyVStack(alignment: .leading, spacing: 8) {
                        Color.clear.frame(height: 0).id("dexTop")   // 스크롤 최상단 앵커
                        ForEach(visibleEntries) { entry in
                            DexEntryRow(store: store, entry: entry)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
                // 필터 토글 시 목록 최상단으로 — 이전 스크롤 위치가 새 필터 결과 밖이어도 처음부터 보이게.
                .onChange(of: selectedRarity) {
                    withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo("dexTop", anchor: .top) }
                }
            }
        }
    }

    /// 빈 도감 — 안내 마스코트(피카츄, PokéAPI) + 포켓몬을 모으라는 문구.
    private var emptyState: some View {
        VStack(spacing: 10) {
            SpriteView(speciesID: 25, size: 96, animated: true)   // 피카츄(움직임)
            Text(store.l.dexEmptyTitle).font(.callout.weight(.semibold))
            Text(store.l.dexEmptyHint)
                .font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

/// 배지 — GymBadge 65개를 지역별로 묶어 늘 전부 보여주는 고정 체크리스트(잠김/획득만 갈린다).
/// 도감/PC 처럼 늘어나는 컬렉션이 아니라 개수가 고정이라 페이지 대신 스크롤 하나로 충분하다
/// (포획 로그와 같은 이유·같은 ScrollView 패턴).
private struct BadgesGridView: View {
    let store: CompanionStore
    /// Tapped chip — pushes BadgeDetailView in its place, same pattern PartyGridView/DexGridView
    /// use for their own cell → detail transition.
    @State private var selectedBadge: GymBadge?

    /// 선언 순서 그대로 지역별로 묶는다(GymBadge 가 지역별로 연달아 선언돼 있어 안전 — 지역이
    /// 바뀌는 지점마다 새 그룹을 연다). Dictionary(grouping:) 을 안 쓰는 이유: 그건 원래 선언
    /// 순서(간토→조토→…)를 보장하지 않는다.
    private static let badgesByRegion: [(region: String, badges: [GymBadge])] = {
        var result: [(region: String, badges: [GymBadge])] = []
        for badge in GymBadge.allCases {
            let region = badge.info.region
            if let last = result.indices.last, result[last].region == region {
                result[last].badges.append(badge)
            } else {
                result.append((region, [badge]))
            }
        }
        return result
    }()

    var body: some View {
        if let badge = selectedBadge {
            BadgeDetailView(store: store, badge: badge) { selectedBadge = nil }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(store.l.gymBadgesTitle).font(.callout.weight(.semibold))
                    Text(store.l.gymBadgesTotal(store.gymBadges.count, GymBadge.allCases.count))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Self.badgesByRegion, id: \.region) { entry in
                            regionSection(entry.region, entry.badges)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    /// A region's 13 badges are always 8 gym leaders + 4 Elite Four + 1 Champion, in that declared
    /// order (see GymBadge's case order) — split into two background cards (Gym Badges; Elite
    /// Four+Champion together, each with its own sub-label) instead of one flat wrapping grid, so
    /// the Elite Four/Champion group (no real artwork — see BadgeGlyph) reads as its own labeled
    /// section rather than blending into the real-art gym badges above it.
    private func regionSection(_ region: String, _ badges: [GymBadge]) -> some View {
        let earned = badges.lazy.filter { store.gymBadges.contains($0) }.count
        let gymBadges = Array(badges.prefix(8))
        let eliteFour = Array(badges.dropFirst(8).prefix(4))
        let champion = badges.dropFirst(12).first
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(region).font(.caption.weight(.semibold))
                Text("\(earned)/\(badges.count)").font(.caption2).foregroundStyle(.secondary)
            }
            badgeCard {
                subLabel(store.l.gymBadgeGroupGyms)
                badgeRow(Array(gymBadges.prefix(4)))
                badgeRow(Array(gymBadges.dropFirst(4)))
            }
            badgeCard {
                subLabel(store.l.gymBadgeGroupEliteFour)
                badgeRow(eliteFour)
                if let champion {
                    subLabel(store.l.gymBadgeGroupChampion)
                    HStack(spacing: 8) {
                        BadgeChip(store: store, badge: champion, earned: store.gymBadges.contains(champion)) {
                            selectedBadge = champion
                        }
                        .frame(width: 60)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private func subLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
    }

    /// Same card language ShopView's groupTile already uses (`Color.secondary.opacity(0.06)` +
    /// 10pt corner radius) — reused here so the Badges tab doesn't introduce its own card style.
    private func badgeCard(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6, content: content)
            .padding(8)
            .background(Color.secondary.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func badgeRow(_ badges: [GymBadge]) -> some View {
        HStack(spacing: 8) {
            ForEach(badges, id: \.self) { badge in
                BadgeChip(store: store, badge: badge, earned: store.gymBadges.contains(badge)) {
                    selectedBadge = badge
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// One glyph, any size — real PokeAPI/sprites artwork fetched at runtime (see
/// `SpriteLoader.badgeImage`) for the 40 real gym-leader badges, the plain seal SF Symbol fallback
/// otherwise (the 25 Elite Four/Champion badges the source set has no art for — see
/// `GymBadge.artworkSpriteNumber`). Locked badges desaturate + dim regardless of which glyph they
/// end up as — same "opacity + grayscale" language
/// DexSpeciesDetailView's spriteSlot already uses for a locked shiny slot.
struct BadgeGlyph: View {
    let badge: GymBadge
    let earned: Bool
    var size: CGFloat = 20
    @State private var img: NSImage?

    init(badge: GymBadge, earned: Bool, size: CGFloat = 20) {
        self.badge = badge
        self.earned = earned
        self.size = size
        // 캐시에 있으면 즉시(동기) 표시 — ItemIconView 와 같은 재렌더 플래시 방지.
        _img = State(initialValue: badge.artworkSpriteNumber.flatMap { SpriteLoader.cachedBadgeImage(spriteNumber: $0) })
    }

    var body: some View {
        Group {
            if let img {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .saturation(earned ? 1 : 0)
                    .opacity(earned ? 1 : 0.35)
            } else {
                Image(systemName: earned ? "seal.fill" : "seal")
                    .font(.system(size: size * 0.85))
                    .foregroundStyle(earned ? gymBadgeAccentColor(badge) : Color.secondary.opacity(0.3))
            }
        }
        .frame(width: size, height: size)
        .task(id: badge) {
            guard img == nil, let number = badge.artworkSpriteNumber else { return }
            img = await SpriteLoader.badgeImage(spriteNumber: number)
        }
    }
}

private struct BadgeChip: View {
    let store: CompanionStore
    let badge: GymBadge
    let earned: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 3) {
                BadgeGlyph(badge: badge, earned: earned, size: 22)
                Text(badge.info.trainerName)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(earned ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .help(earned ? badge.info.title : "\(badge.info.title) — \(store.l.gymBadgeLocked)")
    }
}

/// Tapped from BadgeChip — same "push a detail screen in place of the grid" shape
/// DexSpeciesDetailView/MonDetailView already use. Its whole reason to exist is answering "how do
/// I get this one" (GymBadgeCriterion.unlockHint, phrased via the L templates below) — the grid
/// itself only ever shows a locked/earned seal, never the criterion.
private struct BadgeDetailView: View {
    let store: CompanionStore
    let badge: GymBadge
    var onClose: () -> Void

    private var earned: Bool { store.gymBadges.contains(badge) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            VStack(spacing: 8) {
                BadgeGlyph(badge: badge, earned: earned, size: 56)
                Text(badge.info.title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                Text("\(badge.info.trainerName) · \(badge.info.region)")
                    .font(.subheadline).foregroundStyle(.secondary)
                statusPill
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.l.gymBadgeHowToUnlock).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(unlockHint).font(.caption)
            }
            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        HStack {
            Button(action: onClose) { Image(systemName: "chevron.left") }
                .buttonStyle(.borderless)
                .accessibilityLabel(store.l.back)
            Text(store.l.gymBadgesTitle).font(.callout.weight(.semibold))
            Spacer()
        }
    }

    private var statusPill: some View {
        Text(earned ? store.l.gymBadgeEarnedStatus : store.l.gymBadgeLocked)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(earned ? Color.green.opacity(0.15) : Color.secondary.opacity(0.15), in: Capsule())
            .foregroundStyle(earned ? .green : .secondary)
    }

    /// GymBadgeCriterion carries no localized text of its own (Core has no L dependency) — this is
    /// where its two shapes turn into a sentence, using typeName for the one proper-noun-adjacent
    /// piece that already has real translations.
    private var unlockHint: String {
        switch badge.info.criterion {
        case .allOpponentType(let type, let minRosterSize):
            return store.l.gymBadgeUnlockHintType(store.l.typeName(type), minRosterSize)
        case .opponentRosterContainsAny(let names):
            return store.l.gymBadgeUnlockHintSignature(names.joined(separator: ", "))
        }
    }
}

/// PC — 소유한 모든 개체. 도감과 같은 4×6 페이지 격자(칸 크기 통일). 칸을 탭하면 개체 상세 화면
/// (MonDetailView)을 연다 — 예전엔 탭이 곧 훈련 전환이었지만, 그 동작은 상세 화면의 버튼으로 옮겨졌다
/// (잠금 토글도 같은 화면에 있어야 하므로 자연스러운 위치).
private struct PartyGridView: View {
    let store: CompanionStore
    @State private var page = 0
    @State private var selectedMonID: MonState.ID?
    @State private var showDayCare = false
    // Same controls as the Pokédex and Catch Log (DexFilterBar + rarity chips).
    @State private var query = ""
    @State private var shinyOnly = false
    @State private var sort: CompanionStore.PCSortOption = .pcDefault
    @State private var selectedRarity: Rarity?
    /// Competitive grade (S–F) filter — a menu beside the search bar, not a second chip row: the PC
    /// is already down to 5 rows to fit the rarity chips, and another row would cost a sixth.
    @State private var selectedGrade: CompetitiveTier?

    /// 5 rows, not the Pokédex's 6: PC cells are taller (they carry a progress bar), and with the
    /// rarity chips and search bar a 6th row overflows `CollectionView.contentHeight`, which pushes
    /// the screen up over the popover's tab bar.
    private static let columns = 4
    private static let rows = 5
    private static let pageSize = columns * rows
    private static let spacing: CGFloat = 4

    var body: some View {
        if showDayCare {
            DayCareView(store: store) { showDayCare = false }
        } else if let id = selectedMonID, let mon = store.party.first(where: { $0.id == id }) {
            MonDetailView(store: store, mon: mon) { selectedMonID = nil }
        } else {
            let party = store.party
            let visible = store.filteredParty(query: query, rarity: selectedRarity, grade: selectedGrade,
                                              shinyOnly: shinyOnly, sort: sort)
            let pageCount = max(1, (visible.count + Self.pageSize - 1) / Self.pageSize)
            let current = min(page, pageCount - 1)
            let slice = Array(visible.dropFirst(current * Self.pageSize).prefix(Self.pageSize))
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(store.l.pcTitle).font(.callout.weight(.semibold))
                        Text(store.l.dexTotal(party.count)).font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        Button { showDayCare = true } label: {
                            Label(store.l.dayCareTitle, systemImage: "house.fill")
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                        .overlay(alignment: .topTrailing) {
                            if store.hasReadyDayCareEgg {
                                Circle().fill(.green).frame(width: 7, height: 7).offset(x: 2, y: -2)
                                    .accessibilityLabel(store.l.dayCareEggReadyBanner)
                            }
                        }
                    }
                    rarityChips(party)
                }
                HStack(spacing: 6) {
                    DexFilterBar(l: store.l, query: $query, shinyOnly: $shinyOnly, sort: $sort,
                                 defaultSort: .pcDefault, label: { store.l.label(for: $0) })
                    gradeMenu(party)
                }
                if visible.isEmpty {
                    Text(store.l.noSearchResults).font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    grid(slice)
                }
                footer(current: current, pageCount: pageCount)
            }
            // A new filter or sort changes the page range — always start from the first page.
            .onChange(of: query) { page = 0 }
            .onChange(of: shinyOnly) { page = 0 }
            .onChange(of: sort) { page = 0 }
            .onChange(of: selectedGrade) { page = 0 }
            // Names are searched from the Pokédex's saved names — fill any that are missing.
            .task { await store.backfillMissingDexNames() }
        }
    }

    /// Grade filter — one entry per S–F tier with the count of PC members at that grade; grades no
    /// member holds are listed but disabled, so the ladder always reads the same. The button shows
    /// the chosen grade's badge, or a neutral rosette when nothing is filtered (like the sort button's
    /// accent-when-active rule).
    private func gradeMenu(_ party: [MonState]) -> some View {
        let counts = Dictionary(grouping: party.compactMap { store.grade(of: $0) }, by: { $0 }).mapValues(\.count)
        return Menu {
            Button { selectedGrade = nil } label: {
                if selectedGrade == nil { Label(store.l.pcGradeFilterAll, systemImage: "checkmark") }
                else { Text(store.l.pcGradeFilterAll) }
            }
            Divider()
            ForEach(CompetitiveTier.allCases, id: \.self) { tier in
                let count = counts[tier] ?? 0
                Button { selectedGrade = tier } label: {
                    let text = "\(store.l.pcGradeLabel(tier)) · \(count)"
                    if selectedGrade == tier { Label(text, systemImage: "checkmark") } else { Text(text) }
                }
                .disabled(count == 0)
            }
        } label: {
            if let selectedGrade {
                TierBadge(tier: selectedGrade)
            } else {
                Image(systemName: "rosette").font(.system(size: 11)).foregroundStyle(Color.secondary)
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help(store.l.pcGradeFilterHint)
        .accessibilityLabel(selectedGrade.map(store.l.pcGradeLabel) ?? store.l.pcGradeFilterTitle)
    }

    /// Rarity filter — counts are individuals in the PC, like the Catch Log's chips.
    private func rarityChips(_ party: [MonState]) -> some View {
        HStack(spacing: 4) {
            ForEach(rarityDisplayOrder, id: \.self) { r in
                let count = party.lazy.filter { $0.rarity == r }.count
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedRarity = (selectedRarity == r) ? nil : r
                        page = 0
                    }
                } label: {
                    RarityTally(label: store.l.rarityLabel(r), count: count,
                                color: rarityColor(r), isSelected: selectedRarity == r)
                }
                .buttonStyle(.plain)
                .disabled(count == 0)
                .help(store.l.dexFilterHint)
            }
        }
    }

    /// 도감 격자와 같은 고정 4×6 — 빈 칸은 투명(테두리 없이 정렬만 유지).
    private func grid(_ slice: [MonState]) -> some View {
        VStack(spacing: Self.spacing) {
            ForEach(0..<Self.rows, id: \.self) { row in
                HStack(spacing: Self.spacing) {
                    ForEach(0..<Self.columns, id: \.self) { col in
                        let i = row * Self.columns + col
                        if i < slice.count {
                            let mon = slice[i]
                            PartyMemberCell(store: store, mon: mon, isTraining: mon.id == store.trainingMon?.id) {
                                selectedMonID = mon.id
                            }
                            .frame(maxWidth: .infinity)
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func footer(current: Int, pageCount: Int) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 4)
            if pageCount > 1 {
                HStack(spacing: 0) {
                    PagerButton(forward: false, label: store.l.dexPagePrev) { page = max(0, current - 1) }
                        .disabled(current == 0)
                    Text("\(current + 1) / \(pageCount)")
                        .font(.system(size: 10, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(store.l.dexPageLabel(current + 1, pageCount))
                    PagerButton(forward: true, label: store.l.dexPageNext) { page = min(pageCount - 1, current + 1) }
                        .disabled(current == pageCount - 1)
                }
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .frame(height: 18)
    }
}

/// PC 격자 한 칸 — DexSpeciesCell 과 같은 크기/구조. 이름 대신 레벨(동기 값, 종 이름과 달리 조회가
/// 필요 없다)을 보여준다. 훈련 중인 개체는 accent 링으로 표시(Dex 칸의 선택 링과 같은 시각 언어).
private struct PartyMemberCell: View {
    let store: CompanionStore
    let mon: MonState
    let isTraining: Bool
    let onTap: () -> Void

    private static let thumb: CGFloat = 44

    /// Progress toward this mon's next evolution/graduation — same calc as MonDetailView's header
    /// progress bar, just computed straight off the individual (no need for a loaded EvoLine).
    private var progress: Double {
        let threshold = PokemonBalance.phaseThreshold(rarity: mon.rarity, totalForms: mon.totalForms, stageIndex: mon.stageIndex)
        guard threshold > 0 else { return 0 }
        return min(1, max(0, Double(mon.usedAtStage) / Double(threshold)))
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 1) {
                SpriteView(speciesID: mon.currentID, size: Self.thumb, shiny: mon.isShiny, form: mon.form)
                    .frame(width: Self.thumb, height: Self.thumb)
                // Gender beside the name, as on the trade and battle pickers. Same 9pt as the name,
                // so the cell keeps its height.
                HStack(spacing: 2) {
                    Text(store.speciesName(mon.currentID))
                        .font(.system(size: 9, weight: .semibold))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    MonGenderMark(store: store, mon: mon, size: 9)
                }
                ProgressView(value: progress).controlSize(.mini).tint(.orange)
            }
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topLeading) {
                if mon.evolutionLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(.orange)
                        .padding(2)
                        .background(.regularMaterial, in: Circle())
                        .accessibilityLabel(store.l.evolutionLockedBadge)
                }
            }
            .overlay(alignment: .topTrailing) {
                if mon.isShiny {
                    Text("✨")
                        .font(.system(size: 8))
                        .padding(.horizontal, 2)
                        .background(.regularMaterial, in: Capsule())
                        .accessibilityLabel(store.l.dexShinyLabel)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if store.isAtDayCare(mon.id) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(.green)
                        .padding(2)
                        .background(.regularMaterial, in: Circle())
                        .offset(y: -10)
                        .accessibilityLabel(store.l.dayCareAtDayCare)
                }
            }
            // Competitive grade of the current species — the same letter the Pokédex's Battle info
            // gives it. Sits above the progress bar like the day-care badge, on the opposite corner.
            .overlay(alignment: .bottomLeading) {
                if let grade = store.grade(of: mon) {
                    TierBadge(tier: grade, size: 7)
                        .offset(y: -10)
                        .accessibilityHidden(true)   // the tooltip/accessibility label already says it
                }
            }
            .padding(3)
            .background(Color.secondary.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                if isTraining {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.accentColor, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(.plain)
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }

    private var tooltip: String {
        var parts = [store.speciesName(mon.currentID), store.l.pcLevel(mon.level), store.l.rarityLabel(mon.rarity)]
        if let grade = store.grade(of: mon) { parts.append(store.l.pcGradeLabel(grade)) }
        if mon.isShiny { parts.append(store.l.dexShinyLabel) }
        if isTraining { parts.append(store.l.dexRaising) }
        if mon.evolutionLocked { parts.append(store.l.evolutionLockedBadge) }
        if store.isAtDayCare(mon.id) { parts.append(store.l.dayCareAtDayCare) }
        return parts.joined(separator: " · ")
    }
}

/// PC 개체 상세 — 이름/레벨/희귀도/성격 + 진화 경로 + 잠금 토글 + 훈련 전환. 통계는 이번 범위 밖
/// (사용자: "나중에 스탯을 추가할 것" — 보여줄 데이터가 없는 지금은 빈 섹션을 만들지 않는다).
///
/// `line` 은 훈련 중이 아닌 개체여도 조회한다(store.line(baseID:) — currentLine 과 분리돼 훈련 대상을
/// 안 건드린다). 로드 전엔 실현된 경로만(realizedLineItems), isFinalStage 는 오판을 피하려 nil(=버튼 숨김).
private struct MonDetailView: View {
    let store: CompanionStore
    let mon: MonState
    var onClose: () -> Void

    @State private var line: EvoLine?
    @State private var baseStats: BaseStats?
    @State private var abilityDisplayName: String?
    @State private var learnset: [LearnableMove] = []
    /// Set while picking a slot to replace, after tapping learn/teach with the moveset already full.
    @State private var pendingLearn: PendingLearn?
    struct PendingLearn: Equatable { let moveID: Int; let isTM: Bool }
    /// The species whose Pokédex page is showing in this screen's place — this mon's own species
    /// from the header button, or another one reached through that page's "better options".
    @State private var dexSpeciesID: Int?
    @State private var gender: Gender?
    @State private var eggGroups: [String] = []

    private var isTraining: Bool { mon.id == store.trainingMon?.id }
    /// 실제로 보여줄 특성 슬러그 — 진짜 롤이 있으면 그것, 없으면(특성 도입 전 개체) baseStats 가
    /// 로딩된 뒤 종의 실제 후보에서 id 로 결정적 대체(MonState.effectiveAbility). baseStats 미로딩
    /// 이면 후보가 없어 nil — 로딩 완료 시 재계산돼 채워진다.
    private var effectiveAbility: String? { mon.effectiveAbility(candidates: baseStats?.abilities ?? []) }
    /// 히든 특성이면 "(H)" 표기(경쟁 표기·본가 요약화면과 같은 관례). 진화로 특성 후보가 달라진 드문
    /// 경우엔 못 찾을 수 있어(nil) 그때는 표기 없이 이름만 보여준다.
    private var abilityIsHidden: Bool {
        guard let ability = effectiveAbility else { return false }
        return baseStats?.abilities.first(where: { $0.name == ability })?.isHidden ?? false
    }

    /// CompanionView.swift 의 store.isFinalStage 와 동일한 판정(임의 개체용). 라인 미로딩이면 nil.
    private var isFinalStage: Bool? {
        guard let line else { return nil }
        return line.tree.node(withID: mon.currentID)?.children.isEmpty ?? true
    }

    private var lineNodes: [EvoLineItem] {
        if let line {
            return CompanionStore.lineItems(pathIDs: mon.pathIDs, stageIndex: mon.stageIndex,
                                            currentID: mon.currentID, line: line)
        }
        return CompanionStore.realizedLineItems(pathIDs: mon.pathIDs, stageIndex: mon.stageIndex)
    }

    private var displayName: String {
        guard let line else { return "#\(mon.currentID)" }
        return store.formDisplayName(line.localizedName(mon.currentID, store.language), speciesID: mon.currentID, form: mon.form)
    }

    var body: some View {
        if let dexSpeciesID, let species = CompanionStore.dexList(
            seen: store.dexSpecies, includingUnseen: true, catalog: .shared
        ).first(where: { $0.id == dexSpeciesID }) {
            // Back from the dex page returns to this mon, not to the PC grid.
            DexSpeciesDetailView(store: store, species: species,
                                 onOpenSpecies: { self.dexSpeciesID = $0 }) { self.dexSpeciesID = nil }
                .id(species.id)
        } else {
            details
        }
    }

    private var details: some View {
        // 스탯·IV/EV 레이더·비타민까지 다 쌓이면 도감/PC 격자용 고정 높이(CollectionView.contentHeight)
        // 를 넘길 수 있다 — 그렇다고 그 공유 높이를 키우면 안 쓰는 격자·로그까지 밑에 빈 공간이 남으므로,
        // 이 화면만 ScrollView 로 넘치는 만큼 스크롤하게 한다(상점/가방/로그와 같은 기존 패턴).
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header
                hero
                // Right below the normal level/evolution progress bar (in `hero`) — the two
                // "progress toward something" displays for this mon read together, rather than
                // hyper training's bar being buried down past stats/IV-EV/vitamins.
                hyperTrainingSection
                EvoLineView(nodes: lineNodes, mysteryLabel: store.l.unknownNextEvolution,
                            shiny: mon.isShiny, maxWidth: PopoverMetrics.contentWidth, form: mon.form)
                statsSection
                ivEvRadarSection
                vitaminsSection
                movesSection
                actions
            }
        }
        // The learn/teach buttons and the slot picker's cancel button reach all the way to the
        // trailing edge, and under "always show scroll bars" the thick legacy scroller sits right
        // on top of them (same reason as EvoLineView — `.hidden` can't stop that thick scroller, it
        // has to be `.never`).
        .scrollIndicators(.never)
        .task(id: mon.baseID) { line = await store.line(baseID: mon.baseID) }
        .task(id: mon.id) { gender = await store.gender(of: mon) }
        .task(id: mon.currentID) { await FormNameStore.shared.load(speciesID: mon.currentID) }
        .task(id: mon.currentID) { eggGroups = await store.eggInfo(speciesID: mon.currentID)?.eggGroups ?? [] }
        // currentID(폼/진화 단계)로 키 — baseID 와 달리 진화하면 바뀌어 기준 스탯도 다시 받아야 한다.
        // 특성 표시명은 baseStats(특성 후보 목록)가 있어야 effectiveAbility 를 정할 수 있으므로 그
        // 뒤에 이어서 조회한다(별개 .task 로 나누면 baseStats 가 아직 없을 때 경쟁 상태가 생긴다).
        // 언어도 같이 키에 넣는다 — 특성 표시명은 언어별로 다시 조회해야 한다(species/move 이름과 동일).
        .task(id: "\(mon.currentID)-\(store.language.rawValue)") {
            baseStats = await store.baseStats(speciesID: mon.currentID)
            abilityDisplayName = await store.abilityName(effectiveAbility)
        }
        // The learnset doesn't depend on language (just id/level) — key on currentID alone.
        .task(id: mon.currentID) {
            learnset = await store.learnableMoves(speciesID: mon.currentID, pathIDs: mon.reachedPathIDs)
            pendingLearn = nil   // Switching mons (re-selecting in the grid) drops any in-progress slot pick for the old one
        }
    }

    /// 스탯 막대 정규화 상한 — 레벨 100 실전 스탯 대부분이 이 안에 들어와 막대 길이가 유의미하게 갈린다.
    /// ponytail: 고정 상수, 종별 실제 최댓값 대비 보정 없음 — 극단치(전설 스피드 등)는 막대가 꽉 차 보임.
    private static let statBarMax = 200.0

    @ViewBuilder
    private var statsSection: some View {
        if let baseStats {
            let computed = StatCalc.compute(base: baseStats, ivs: mon.effectiveIVs, evs: mon.evs,
                                            level: mon.level, nature: mon.nature, speciesID: mon.currentID)
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.pcStatsTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                statRow(store.l.statHP, computed.hp, hyperTrained: mon.hyperTrainedStats.contains(.hp))
                statRow(store.l.statAttack, computed.attack, hyperTrained: mon.hyperTrainedStats.contains(.attack))
                statRow(store.l.statDefense, computed.defense, hyperTrained: mon.hyperTrainedStats.contains(.defense))
                statRow(store.l.statSpecialAttack, computed.specialAttack, hyperTrained: mon.hyperTrainedStats.contains(.specialAttack))
                statRow(store.l.statSpecialDefense, computed.specialDefense, hyperTrained: mon.hyperTrainedStats.contains(.specialDefense))
                statRow(store.l.statSpeed, computed.speed, hyperTrained: mon.hyperTrainedStats.contains(.speed))
            }
        }
    }

    /// `hyperTrained` reads as different the way the real games do — a distinct color on the value,
    /// not just a number that happens to be as high as a natural 31 IV would produce (a maxed
    /// display must be visibly attributable to hyper training, not indistinguishable from luck).
    private func statRow(_ label: String, _ value: Int, hyperTrained: Bool = false) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.caption2).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
            ProgressView(value: min(1, Double(value) / Self.statBarMax)).controlSize(.small)
                .tint(hyperTrained ? .blue : nil)
            Text(hyperTrained ? "\(value)H" : "\(value)")
                .font(.caption2.monospacedDigit()).foregroundStyle(hyperTrained ? .blue : .primary)
                .frame(width: 34, alignment: .trailing)
                .help(hyperTrained ? store.l.pcHyperTrainTitle : "")
        }
    }

    /// IV/EV 겹쳐 그린 레이더 — 스케일이 다른 둘(IV 0~31, EV 0~252)을 각자 자기 최댓값 기준으로
    /// 정규화해 같은 6축에 겹치므로, 절대값이 아니라 "이 개체가 어느 스탯에 강한가"의 모양을 바로 비교할 수 있다.
    /// 축 순서는 본가 스탯 요약 화면과 동일(HP→공격→방어→스피드→특방→특공, 시계방향).
    private var ivEvRadarSection: some View {
        let ivs = mon.effectiveIVs
        let evs = mon.evs
        let labels = [store.l.statHP, store.l.statAttack, store.l.statDefense,
                     store.l.statSpeed, store.l.statSpecialDefense, store.l.statSpecialAttack]
        let ivValues: [Int] = [ivs.hp, ivs.attack, ivs.defense, ivs.speed, ivs.specialDefense, ivs.specialAttack]
        let evValues: [Int] = [evs.hp, evs.attack, evs.defense, evs.speed, evs.specialDefense, evs.specialAttack]
        let ivSeries = RadarChartView.Series(values: ivValues.map { Double($0) / 31 }, color: .blue)
        let evSeries = RadarChartView.Series(values: evValues.map { Double($0) / Double(Vitamin.evCapPerStat) }, color: .orange)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(store.l.pcIvEvTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                legendDot(.blue, "\(store.l.ivLabel) \(ivValues.reduce(0, +))/186")
                legendDot(.orange, "\(store.l.evLabel) \(evValues.reduce(0, +))/\(Vitamin.evCapTotal)")
            }
            RadarChartView(axisLabels: labels, series: [ivSeries, evSeries])
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private func legendDot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(.caption2).foregroundStyle(.secondary)
        }
    }

    /// 보유한 비타민만 보여준다(가방과 같은 규칙 — count>0). 탭 한 번으로 즉시 적용(사탕/민트와 달리
    /// 인라인 확인 없음 — 효과가 작고 되돌릴 위험도 없어 2단계 확인이 과함).
    @ViewBuilder
    private var vitaminsSection: some View {
        let owned = ItemKind.allCases.filter { $0.vitaminStat != nil && store.itemCount($0) > 0 }
        if !owned.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.pcVitaminsTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(owned, id: \.self) { kind in vitaminButton(kind) }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func vitaminButton(_ kind: ItemKind) -> some View {
        Button {
            store.useVitamin(kind, for: mon.id)
        } label: {
            HStack(spacing: 3) {
                ItemIconView(kind: kind, size: 16)
                Text("×\(store.itemCount(kind))").font(.caption2.weight(.bold)).monospacedDigit()
            }
        }
        .buttonStyle(.bordered).controlSize(.small)
        .disabled(!store.canUseVitamin(kind, on: mon.id))
        .help(store.l.itemName(kind))
    }

    // MARK: Hyper Training — bottlecaps. Same "PC detail picks the target" principle as vitamins
    // (BagView.useControls' `useFromPcDetail` hint), but the target isn't just "this mon" — silver
    // also needs a stat pick, so this section owns its own inline picker rather than reusing
    // vitaminButton's one-tap shape.

    @ViewBuilder
    private var hyperTrainingSection: some View {
        if let target = mon.hyperTrainTarget {
            let fraction = target.threshold > 0 ? Double(mon.hyperTrainProgress) / Double(target.threshold) : 1
            VStack(alignment: .leading, spacing: 4) {
                Text(store.l.pcHyperTrainTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(hyperTrainTargetLabel(target)).font(.caption2)
                    ProgressView(value: min(1, fraction)).controlSize(.small)
                    Text(store.l.hyperTrainProgressLabel(TokenFormatter.compact(mon.hyperTrainProgress),
                                                          TokenFormatter.compact(target.threshold)))
                        .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        } else {
            let owned = ItemKind.allCases.filter { $0.isBottlecap && store.itemCount($0) > 0 }
            if !owned.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.l.pcHyperTrainTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    if mon.hyperTrainedStats.count == StatKind.allCases.count {
                        Text(store.l.hyperTrainAllDone).font(.caption2).foregroundStyle(.tertiary)
                    } else {
                        ForEach(owned, id: \.self) { kind in bottlecapRow(kind) }
                    }
                }
            }
        }
    }

    private func hyperTrainTargetLabel(_ target: HyperTrainTarget) -> String {
        switch target {
        case .stat(let stat): return statLabel(stat)
        case .all: return store.l.itemName(.bottlecapGold)
        }
    }

    private func statLabel(_ stat: StatKind) -> String {
        switch stat {
        case .hp: return store.l.statHP
        case .attack: return store.l.statAttack
        case .defense: return store.l.statDefense
        case .specialAttack: return store.l.statSpecialAttack
        case .specialDefense: return store.l.statSpecialDefense
        case .speed: return store.l.statSpeed
        }
    }

    @State private var pickingStatFor: ItemKind?

    /// The up-front cost hint — shown next to the button/picker so it's known before spending the
    /// item, not just discovered mid-grind via the progress bar.
    private func costLabel(_ target: HyperTrainTarget) -> some View {
        Text(store.l.hyperTrainCostLabel(TokenFormatter.compact(target.threshold)))
            .font(.caption2).foregroundStyle(.tertiary).monospacedDigit()
    }

    @ViewBuilder
    private func bottlecapRow(_ kind: ItemKind) -> some View {
        if kind == .bottlecapGold {
            HStack(spacing: 6) {
                Button {
                    store.startHyperTraining(kind, target: .all, on: mon.id)
                } label: {
                    HStack(spacing: 3) {
                        ItemIconView(kind: kind, size: 16)
                        Text("×\(store.itemCount(kind))").font(.caption2.weight(.bold)).monospacedDigit()
                    }
                }
                .buttonStyle(.bordered).controlSize(.small)
                .disabled(!store.canStartHyperTraining(kind, target: .all, on: mon.id))
                .help(store.l.itemName(kind))
                costLabel(.all)
            }
        } else if pickingStatFor == kind {
            HStack(spacing: 4) {
                Text(store.l.hyperTrainPickStat).font(.caption2).foregroundStyle(.secondary)
                ForEach(StatKind.allCases, id: \.self) { stat in
                    Button(statLabel(stat)) {
                        store.startHyperTraining(kind, target: .stat(stat), on: mon.id)
                        pickingStatFor = nil
                    }
                    .buttonStyle(.bordered).controlSize(.mini)
                    .disabled(!store.canStartHyperTraining(kind, target: .stat(stat), on: mon.id))
                }
                costLabel(.stat(.hp))   // same threshold regardless of which stat is picked
                Button(store.l.cancel) { pickingStatFor = nil }
                    .buttonStyle(.borderless).controlSize(.mini)
            }
        } else {
            // Reachable only when at least one stat still isn't hyper-trained on this mon (the
            // caller hides this whole section once `hyperTrainedStats` covers all six) and this
            // bottlecap is owned (the `owned` filter above) — so opening the picker is always valid;
            // the per-stat buttons inside it are what actually gate on which stats remain.
            HStack(spacing: 6) {
                Button {
                    pickingStatFor = kind
                } label: {
                    HStack(spacing: 3) {
                        ItemIconView(kind: kind, size: 16)
                        Text("×\(store.itemCount(kind))").font(.caption2.weight(.bold)).monospacedDigit()
                    }
                }
                .buttonStyle(.bordered).controlSize(.small)
                .help(store.l.itemName(kind))
                costLabel(.stat(.hp))
            }
        }
    }

    // MARK: Moves — the 4 known slots + level-up moves learnable right now + teaching from owned TMs.
    // Level-up moves auto-fill open slots (CompanionStore.autoFillKnownMoves); once all 4 are full,
    // both level-up and TM both become the player's manual pick of what to replace (same principle
    // as the evolution lock — the player controls this, not the app).

    private var movesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(store.l.pcMovesTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            knownMovesTable
            learnableSection
            freeMovesSection(.egg, title: store.l.dexMovesEggTitle, subtitle: store.l.moveEggSubtitle)
            freeMovesSection(.tutor, title: store.l.dexMovesTutorTitle, subtitle: store.l.moveTutorSubtitle)
            freeMovesSection(.legacy, title: store.l.dexMovesLegacyTitle, subtitle: store.l.moveLegacySubtitle)
            teachTMSection
        }
    }

    /// The 4 known slots — a 2×2 table like the real games' move summary screen (not a vertical list).
    private var knownMovesTable: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) { moveSlotCell(0); moveSlotCell(1) }
            HStack(spacing: 4) { moveSlotCell(2); moveSlotCell(3) }
        }
    }

    private func moveSlotCell(_ slot: Int) -> some View {
        KnownMoveCell(store: store, moveID: slot < mon.knownMoves.count ? mon.knownMoves[slot] : nil)
    }

    /// Level-up moves learnable at the current level that aren't known yet — lowest level first.
    /// In practice this mostly only has entries once the 4 slots are already full (auto-fill already
    /// grabs anything eligible while a slot is open), at which point tapping one opens the slot picker.
    private var pendingLevelUpMoves: [LearnableMove] {
        learnset
            .filter { $0.method == .levelUp && $0.level <= mon.level && !mon.knownMoves.contains($0.moveID) }
            .sorted { $0.level < $1.level }
    }

    /// Hides the whole section when there's nothing to learn (same rule as the vitamins section) —
    /// level-up opportunities naturally come and go on their own.
    @ViewBuilder
    private var learnableSection: some View {
        if !pendingLevelUpMoves.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.moveLearnableTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(pendingLevelUpMoves, id: \.moveID) { lm in
                    learnRow(moveID: lm.moveID, isTM: false, subtitle: store.l.moveLearnAtLevel(lm.level))
                }
            }
        }
    }

    /// Egg, tutor or older-game moves not known yet — free at any level (`LearnMethod.isFree`). Hidden when there are none.
    @ViewBuilder
    private func freeMovesSection(_ method: LearnMethod, title: String, subtitle: String) -> some View {
        let moves = learnset.filter { $0.method == method && !mon.knownMoves.contains($0.moveID) }
        if !moves.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(moves, id: \.moveID) { lm in
                    learnRow(moveID: lm.moveID, isTM: false, subtitle: subtitle)
                }
            }
        }
    }

    /// Owned TMs this species can learn and doesn't already know.
    private var teachableTMIDs: [Int] {
        let machineIDs = Set(learnset.filter { $0.method == .machine }.map(\.moveID))
        return store.ownedTMIDs.filter { machineIDs.contains($0) && !mon.knownMoves.contains($0) }
    }

    /// Unlike the level-up section, this one exists partly to surface that a TM shop exists, so it
    /// stays visible with a hint even when no TMs are owned instead of hiding entirely.
    private var teachTMSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(store.l.moveTeachTMTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            if teachableTMIDs.isEmpty {
                Text(store.l.moveNoTMsOwned).font(.caption2).foregroundStyle(.tertiary)
            } else {
                ForEach(teachableTMIDs, id: \.self) { moveID in
                    learnRow(moveID: moveID, isTM: true, subtitle: store.l.tmOwnedCount(store.tmCount(moveID)))
                }
            }
        }
    }

    /// One learn/teach row — swaps the button for a slot picker once the 4 slots are already full
    /// (the same inline-confirm pattern as the shop/bag, no `.sheet`).
    @ViewBuilder
    private func learnRow(moveID: Int, isTM: Bool, subtitle: String) -> some View {
        if pendingLearn == PendingLearn(moveID: moveID, isTM: isTM) {
            slotPicker(moveID: moveID, isTM: isTM)
        } else {
            HStack(spacing: 6) {
                MoveRow(store: store, moveID: moveID)
                Text(subtitle).font(.caption2).foregroundStyle(.tertiary)
                Spacer(minLength: 4)
                Button(isTM ? store.l.moveTeachButton : store.l.moveLearnButton) {
                    if mon.knownMoves.count < MonState.maxKnownMoves {
                        performLearn(moveID: moveID, isTM: isTM, slot: nil)
                    } else {
                        pendingLearn = PendingLearn(moveID: moveID, isTM: isTM)
                    }
                }
                .buttonStyle(.bordered).controlSize(.small)
            }
        }
    }

    /// Same 2×2 layout as `knownMovesTable` — this picker *is* those same 4 slots, so it should look
    /// like them, not like a generic list. Each cell shows the move it would overwrite (red border +
    /// swap badge, `KnownMoveCell(replacing: true)`) rather than the move being learned — the thing
    /// that's about to disappear is the useful thing to see before tapping.
    private func slotPicker(moveID: Int, isTM: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // Names the incoming move — the row that used to show it (learnRow) is gone once this
            // picker takes over, so without this the picker names nothing that's actually new.
            VStack(alignment: .leading, spacing: 2) {
                Text(store.l.moveLearningLabel).font(.system(size: 9, weight: .bold)).foregroundStyle(.green)
                MoveRow(store: store, moveID: moveID)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
            .background(Color.green.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            Image(systemName: "arrow.down").font(.caption2).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
            Text(store.l.moveFullPickSlot).font(.caption2).foregroundStyle(.secondary)
            VStack(spacing: 4) {
                HStack(spacing: 4) { replaceSlotCell(0, newMoveID: moveID, isTM: isTM); replaceSlotCell(1, newMoveID: moveID, isTM: isTM) }
                HStack(spacing: 4) { replaceSlotCell(2, newMoveID: moveID, isTM: isTM); replaceSlotCell(3, newMoveID: moveID, isTM: isTM) }
            }
            Button(store.l.cancel) { pendingLearn = nil }
                .buttonStyle(.borderless).controlSize(.small)
        }
        // The whole picker is one pending action (replacing a move is as committal as evolving) —
        // an outer border encloses the incoming move, the arrow, and the 4-slot grid as a single
        // unit, distinct from the plain list rows around it, the same way `confirming` states
        // elsewhere (BagView's ItemCard) visually set themselves apart before a commit.
        .padding(8)
        .background(Color.secondary.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.orange, lineWidth: 1.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func replaceSlotCell(_ slot: Int, newMoveID: Int, isTM: Bool) -> some View {
        Button {
            performLearn(moveID: newMoveID, isTM: isTM, slot: slot)
        } label: {
            KnownMoveCell(store: store, moveID: slot < mon.knownMoves.count ? mon.knownMoves[slot] : nil, replacing: true)
        }
        .buttonStyle(.plain)
    }

    private func performLearn(moveID: Int, isTM: Bool, slot: Int?) {
        if isTM {
            store.teachTM(moveID, to: mon.id, learnset: learnset, replacingSlot: slot)
        } else {
            store.learnLevelUpMove(moveID, for: mon.id, learnset: learnset, replacingSlot: slot)
        }
        pendingLearn = nil
    }

    private var header: some View {
        HStack {
            Button(action: onClose) { Image(systemName: "chevron.left") }
                .buttonStyle(.borderless)
                .accessibilityLabel(store.l.back)
            Text(store.l.pcTitle).font(.callout.weight(.semibold))
            Spacer()
            Button { dexSpeciesID = mon.currentID } label: {
                Label(store.l.pcOpenDexEntry, systemImage: "book.closed")
            }
            .buttonStyle(.borderless).controlSize(.small)
            .help(store.l.pcOpenDexEntryHint)
        }
    }

    /// 홈 화면(CompanionHeader)과 같은 계산 — threshold/progress/tokensToNext 는 개체 자체 필드
    /// (rarity/totalForms/stageIndex/usedAtStage)만으로 정해지므로 훈련 중이 아니어도 그대로 쓴다.
    private var threshold: Int {
        PokemonBalance.phaseThreshold(rarity: mon.rarity, totalForms: mon.totalForms, stageIndex: mon.stageIndex)
    }
    private var progress: Double {
        guard threshold > 0 else { return 0 }
        return min(1, max(0, Double(mon.usedAtStage) / Double(threshold)))
    }
    private var tokensToNext: Int { max(0, threshold - mon.usedAtStage) }

    /// isFinalStage 미확정(라인 로딩 중)일 땐 "최종 진화체"라고 성급히 단정하지 않는다 — 단계 숫자로 표기.
    private var stageText: String {
        guard isFinalStage == true else { return store.l.stage(mon.stageIndex + 1, mon.totalForms) }
        return store.l.finalForm
    }

    /// 타입 뱃지 — 1~2개, baseStats 와 같은 fetch(mon.currentID 로 진화마다 갱신)에서 온다.
    @ViewBuilder
    private var typeBadges: some View {
        if let types = baseStats?.types, !types.isEmpty {
            HStack(spacing: 4) {
                ForEach(types, id: \.self) { t in
                    Text(store.l.typeName(t).uppercased()).font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(typeColor(t)).foregroundStyle(.white)
                        .clipShape(Capsule())
                }
            }
        }
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 12) {
            SpriteView(speciesID: mon.currentID, size: 64, animated: true, shiny: mon.isShiny, form: mon.form)
                .frame(width: 64, height: 64)
                .background(Color.secondary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(displayName).font(.callout.weight(.semibold))
                    GenderMark(gender: gender, l: store.l)
                    Text(store.l.pcLevel(mon.level)).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    if mon.isShiny { Text("✨").font(.system(size: 11)) }
                    Text(store.l.rarityLabel(mon.rarity).uppercased()).font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(rarityColor(mon.rarity)).foregroundStyle(.white)
                        .clipShape(Capsule())
                    if isTraining {
                        RaisingBadge(label: store.l.dexRaising)
                    }
                }
                typeBadges
                if !eggGroups.isEmpty {
                    HStack(spacing: 3) {
                        Text(store.l.dayCareEggGroupsLabel).font(.system(size: 9)).foregroundStyle(.tertiary)
                        ForEach(eggGroups, id: \.self) { EggGroupChip(slug: $0, l: store.l) }
                    }
                }
                // 홈 화면과 같은 구성: 단계·성격·특성 → 진행바 → 다음까지 남은 토큰 → (훈련 중이면) 상태 문구.
                let nature = mon.nature.map { " · \($0.name(store.language))" } ?? ""
                let ability = abilityDisplayName.map { " · \($0)" + (abilityIsHidden ? " (H)" : "") } ?? ""
                Text(stageText + nature + ability).font(.caption2).foregroundStyle(.secondary)
                ProgressView(value: progress).controlSize(.small).tint(.orange)
                if let isFinalStage, tokensToNext > 0 {
                    let amount = TokenFormatter.compact(tokensToNext)
                    Text(isFinalStage ? store.l.toGraduation(amount) : store.l.toNextEvolution(amount))
                        .font(.caption2).foregroundStyle(.tertiary)
                }
                if isTraining {
                    Text(store.statusLine).font(.caption2).foregroundStyle(.secondary)
                }
                if store.isAtDayCare(mon.id) {
                    Label(store.l.dayCareAtDayCare, systemImage: "house.fill")
                        .font(.caption2.weight(.semibold)).foregroundStyle(.green)
                        .help(store.l.dayCareLockedHint)
                }
            }
            Spacer()
        }
    }

    /// 최종 진화체엔 잠글 게 없고(isFinalStage), 이미 훈련 중인 개체엔 전환할 곳이 없다(isTraining)
    /// — 둘 다 해당하면(예: 다 큰 훈련 중인 개체) 버튼을 아예 안 그린다. 홈 화면도 그 경우 버튼이 없다.
    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 8) {
            if isFinalStage == false {
                Button {
                    store.setEvolutionLocked(!mon.evolutionLocked, for: mon.id)
                } label: {
                    Label(mon.evolutionLocked ? store.l.pcUnlockEvolution : store.l.pcLockEvolution,
                          systemImage: mon.evolutionLocked ? "lock.open" : "lock.fill")
                }
                .buttonStyle(.bordered)
            }
            // Final stage + nothing left to next threshold = nothing left to train toward — offering
            // "make this your training focus" here is just noise (user report: confusing on a maxed mon).
            if !isTraining, !(isFinalStage == true && tokensToNext == 0) {
                Button(store.l.pcSetTraining) {
                    store.setTrainingSlot(to: mon.id)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.isAtDayCare(mon.id))
                .help(store.isAtDayCare(mon.id) ? store.l.dayCareLockedHint : "")
            }
            Spacer(minLength: 0)
            // Icon-only (vs. the labeled buttons above) — this one applies to every mon regardless of
            // training/evolution state, so it needs to stay compact even when both other buttons show.
            Button {
                store.setFloating(!mon.isFloating, for: mon.id)
            } label: {
                Label(mon.isFloating ? store.l.pcUnsetFloating : store.l.pcSetFloating,
                      systemImage: mon.isFloating ? "pin.slash" : "pin")
            }
            .buttonStyle(.bordered)
            .labelStyle(.iconOnly)
            .foregroundStyle(mon.isFloating ? Color.accentColor : Color.primary)
            .help(mon.isFloating ? store.l.pcUnsetFloating : store.l.pcSetFloating)
        }
    }
}

/// One move line — name + type badge (reuses the typeColor palette). No power/PP here (too tight
/// alongside the learn button) — the TM shop catalog (TMDetailView) shows the full detail.
private struct MoveRow: View {
    let store: CompanionStore
    let moveID: Int
    @State private var move: Move?

    var body: some View {
        HStack(spacing: 4) {
            if let move {
                Text(move.localizedName(store.language)).font(.caption2).lineLimit(1)
                Text(store.l.typeName(move.type).uppercased()).font(.system(size: 7, weight: .bold))
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(typeColor(move.type)).foregroundStyle(.white).clipShape(Capsule())
            } else {
                Text("···").font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .task(id: moveID) { move = await store.moveDetail(id: moveID) }
    }
}

/// One cell in the 4-known-slots grid — a 2-row table (name⋯type / damage class⋯PP, edge-aligned).
/// Neutral card background with standard adaptive text (readable in both themes) — the type shows as
/// a colored outline + colored type label instead of a solid fill, since white-on-type-color reads
/// poorly for lighter types (electric, ice, etc). An empty slot (moveID nil) gets a plain placeholder.
private struct KnownMoveCell: View {
    let store: CompanionStore
    let moveID: Int?
    /// True when this cell is rendered inside the full-moveset slot picker (`slotPicker`) — tapping
    /// it overwrites whatever's shown, so the border goes red instead of by-type and a swap badge
    /// overlays the corner, instead of relying on position in the grid alone to imply "replace."
    var replacing: Bool = false
    @State private var move: Move?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if moveID == nil {
                Text(store.l.moveEmptySlot).font(.system(size: 11)).foregroundStyle(.tertiary)
            } else if let move {
                // NAME ⋯ TYPE / damage class ⋯ PP — a 2-row table, edge-aligned left/right.
                HStack {
                    Text(move.localizedName(store.language))
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Text(store.l.typeName(move.type).uppercased())
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(typeColor(move.type))
                }
                HStack {
                    Text(store.l.moveDamageClassName(move.damageClass))
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text("\(store.l.movePPLabel) \(move.pp)")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("···").font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .padding(6)
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(replacing ? Color.red : (move.map { typeColor($0.type) } ?? .clear), lineWidth: 1.5)
        }
        .overlay(alignment: .topTrailing) {
            if replacing {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.system(size: 13))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .red)
                    .background(Circle().fill(.white))
                    .offset(x: 5, y: -5)
            }
        }
        .task(id: moveID) {
            guard let moveID else { return }
            move = await store.moveDetail(id: moveID)
        }
    }
}

/// 도감 — 보유 종만 도감 번호순으로, 한 페이지 24칸(4열×6행) 고정 격자.
///
/// 페이지식이라 ScrollView 를 쓰지 않는다 — 팝오버 재오픈 시 fitting size 가 줄어드는 기존 결함을
/// 우회(고정 높이 + maxHeight)가 아니라 회피로 피한다. 페이지 크기가 고정이라 모든 칸이 항상
/// 렌더되므로 지연 격자(LazyVGrid)도 필요 없다 — 평범한 VStack/HStack 으로 동기 렌더한다.
/// 미보유 종은 아예 그리지 않는다(물음표·실루엣 칸 없음).
/// Turns scroll-wheel / trackpad events into single page steps for the Dex grid.
/// `scrollingDeltaY` already reflects the natural-scrolling setting, so a negative delta always
/// means "move the content up" (reveal what comes next), exactly like a list would.
struct DexScrollPager {
    /// Accumulated trackpad distance (pt) before a gesture flips the page.
    static let preciseThreshold: CGFloat = 24

    private var accumulated: CGFloat = 0
    private var firedThisGesture = false

    /// +1 = next page, -1 = previous page, 0 = no change.
    mutating func step(deltaY: CGFloat, precise: Bool,
                       phase: NSEvent.Phase, momentumPhase: NSEvent.Phase) -> Int {
        // Wheel notch: one event per notch, one page per notch.
        guard precise else { return Self.direction(deltaY) }
        // The momentum tail belongs to a gesture that has already paged.
        guard momentumPhase.isEmpty else { return 0 }
        if phase.contains(.began) || phase.contains(.mayBegin) {
            accumulated = 0
            firedThisGesture = false
        }
        if phase.contains(.ended) || phase.contains(.cancelled) {
            accumulated = 0
            firedThisGesture = false
            return 0
        }
        guard !firedThisGesture else { return 0 }
        accumulated += deltaY
        guard abs(accumulated) >= Self.preciseThreshold else { return 0 }
        let result = Self.direction(accumulated)
        accumulated = 0
        // Phase-less precise devices have no gesture boundary, so only latch real gestures.
        firedThisGesture = !phase.isEmpty
        return result
    }

    static func pageAfterScroll(current: Int, pageCount: Int, step: Int) -> Int {
        min(max(0, current + step), max(0, pageCount - 1))
    }

    private static func direction(_ deltaY: CGFloat) -> Int {
        deltaY < 0 ? 1 : (deltaY > 0 ? -1 : 0)
    }
}

/// Background view that feeds scroll events over its bounds to `onStep`. A local monitor (not a
/// `scrollWheel(with:)` override) keeps clicks and hover on the cells above it untouched.
private struct ScrollWheelPager: NSViewRepresentable {
    let onStep: (Int) -> Void

    func makeNSView(context: Context) -> PagerView { PagerView() }
    func updateNSView(_ view: PagerView, context: Context) { view.onStep = onStep }

    final class PagerView: NSView {
        var onStep: ((Int) -> Void)?
        private var pager = DexScrollPager()
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, let window = self.window, event.window === window,
                      self.bounds.contains(self.convert(event.locationInWindow, from: nil))
                else { return event }
                let step = self.pager.step(deltaY: event.scrollingDeltaY,
                                           precise: event.hasPreciseScrollingDeltas,
                                           phase: event.phase, momentumPhase: event.momentumPhase)
                if step != 0 { self.onStep?(step) }
                return nil
            }
        }
    }
}


struct DexGridView: View {
    let store: CompanionStore
    /// A species opened from a sprite link elsewhere. Consumed (set back to nil) once shown.
    @Binding var link: Int?
    @State private var selectedRarity: Rarity?
    @State private var page = 0

    /// 탭한 칸 — 그리드 대신 그 종의 개요 화면(DexSpeciesDetailView)을 연다(PartyGridView 와 같은 push 패턴).
    @State private var selectedSpeciesID: Int?
    /// "Show all": pad the grid out to every species, greying the ones not met yet. Remembered
    /// across popover opens — it's a viewing preference, not navigation.
    @AppStorage("dexShowAll") private var showAll = false
    @State private var query = ""
    @State private var shinyOnly = false
    @State private var sort: CompanionStore.DexSortOption = .numberAsc

    private static let columns = 4
    private static let rows = 6
    private static let pageSize = columns * rows      // 24
    private static let spacing: CGFloat = 4

    var body: some View {
        content.onChange(of: link, initial: true) {
            guard let id = link else { return }
            selectedSpeciesID = id
            link = nil
        }
    }

    @ViewBuilder
    private var content: some View {
        // The detail can open any species (a "better option" may be one not met yet), so it looks
        // the species up in the full list whether or not the grid is showing all.
        let seen = store.dexSpecies
        let everyone = CompanionStore.dexList(seen: seen, includingUnseen: true, catalog: .shared)
        if let id = selectedSpeciesID, let species = everyone.first(where: { $0.id == id }) {
            DexSpeciesDetailView(store: store, species: species,
                                 onOpenSpecies: { selectedSpeciesID = $0 }) { selectedSpeciesID = nil }
                .id(species.id)   // a fresh view per species — opening another resets scroll and move detail
        } else {
            // 종별 집계는 한 번만 훑고 하위로 넘긴다 — 칸마다 재집계하면 도감이 O(칸×도감) 이 된다.
            let all = showAll ? everyone : seen
            let visible = store.filteredDexSpecies(all, query: query, rarity: selectedRarity,
                                                   shinyOnly: shinyOnly, sort: sort)
            let pageCount = max(1, (visible.count + Self.pageSize - 1) / Self.pageSize)
            let current = min(page, pageCount - 1)   // 보유 종이 줄어든 경우(필터 등) 범위 방어
            let slice = Array(visible.dropFirst(current * Self.pageSize).prefix(Self.pageSize))
            VStack(alignment: .leading, spacing: 8) {
                header(all, seenCount: seen.count)
                DexFilterBar(l: store.l, query: $query, shinyOnly: $shinyOnly, sort: $sort,
                             defaultSort: .numberAsc, label: { store.l.label(for: $0) })
                if visible.isEmpty {
                    Text(store.l.noSearchResults).font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    grid(slice)
                    .background(ScrollWheelPager { step in
                        let next = DexScrollPager.pageAfterScroll(current: current, pageCount: pageCount, step: step)
                        if next != current { page = next }
                    })
                }
                footer(current: current, pageCount: pageCount)
            }
            // 이름이 저장돼 있지 않은 구버전 졸업분을 채운다 — 격자는 저장분만 읽으므로 이게 없으면
            // 칸이 `#41` 로 남는다. 저장된 항목은 조회하지 않으므로 채워진 뒤로는 아무 일도 하지 않는다.
            .task { await store.backfillMissingDexNames() }
        }
    }

    /// 희귀도 필터 — 로그와 같은 RarityTally 를 쓰되 개수는 **종 단위**다.
    /// (DexSummaryHeader 는 개체 수 dexCount 를 내부에서 직접 부르므로 재사용하려면 시그니처를 바꿔
    ///  로그 경로까지 건드려야 한다. 캡슐 4개짜리 헤더라 여기서는 인라인으로 둔다.)
    private func header(_ all: [CompanionStore.DexSpecies], seenCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(store.l.dexTitle).font(.callout.weight(.semibold))
                // 총계는 필터와 무관한 전체 종 수 — 로그 헤더(dexTotal)와 같은 규칙.
                // 필터 중인 희귀도의 개수는 아래 캡슐이 이미 보여준다.
                // Always the met count — "Show all" changes what's listed, not what's been caught.
                Text(store.l.dexSpeciesTotal(seenCount, PokemonAssets.animatedSpeciesIDs.count))
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Toggle(store.l.dexShowAll, isOn: $showAll)
                    .toggleStyle(.switch).controlSize(.mini)
                    .font(.caption2)
                    .help(store.l.dexShowAllHint)
                    .onChange(of: showAll) { page = 0 }   // the page range changes with the list
            }
            HStack(spacing: 4) {
                ForEach(rarityDisplayOrder, id: \.self) { r in
                    let count = all.lazy.filter { $0.rarity == r }.count
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedRarity = (selectedRarity == r) ? nil : r
                            page = 0        // 필터가 바뀌면 페이지 범위도 바뀐다 — 항상 첫 페이지부터
                        }
                    } label: {
                        RarityTally(label: store.l.rarityLabel(r), count: count,
                                    color: rarityColor(r), isSelected: selectedRarity == r)
                    }
                    .buttonStyle(.plain)
                    .disabled(count == 0)          // 0종 희귀도는 필터 불가
                    .help(store.l.dexFilterHint)
                }
            }
        }
    }

    /// 고정 격자 — 남는 칸은 투명(테두리·물음표 없이 정렬만 유지).
    /// 모든 행에 maxHeight 를 걸어 6행이 높이를 균등 분할하게 한다 — 빈 칸의 Color 는 유연 크기라,
    /// 행마다 안 걸면 빈 행이 늘어나 채워진 행을 짓누른다(보유 종이 적을 때 첫 줄이 찌그러짐).
    private func grid(_ slice: [CompanionStore.DexSpecies]) -> some View {
        VStack(spacing: Self.spacing) {
            ForEach(0..<Self.rows, id: \.self) { row in
                HStack(spacing: Self.spacing) {
                    ForEach(0..<Self.columns, id: \.self) { col in
                        let i = row * Self.columns + col
                        if i < slice.count {
                            let sp = slice[i]
                            DexSpeciesCell(store: store, species: sp) {
                                selectedSpeciesID = sp.id
                            }
                            // The grid is laid out by position; without this a cell keeps the name it
                            // fetched for whichever species sat in that slot before a page or filter change.
                            .id(sp.id)
                            .frame(maxWidth: .infinity)
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    /// 하단 한 줄 — 페이저만(칸 탭은 이제 상세 화면으로 넘어가므로 그리드 위에 표시할 선택 상태가 없다).
    /// 페이저가 1페이지라 안 보일 때도 이 줄을 **항상** 예약한다 — 페이지 수에 따라 격자 높이가 흔들리지 않게.
    private func footer(current: Int, pageCount: Int) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 4)
            if pageCount > 1 {
                HStack(spacing: 0) {
                    PagerButton(forward: false, label: store.l.dexPagePrev) { page = max(0, current - 1) }
                        .disabled(current == 0)
                    Text("\(current + 1) / \(pageCount)")
                        .font(.system(size: 10, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(store.l.dexPageLabel(current + 1, pageCount))
                    PagerButton(forward: true, label: store.l.dexPageNext) { page = min(pageCount - 1, current + 1) }
                        .disabled(current == pageCount - 1)
                }
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .frame(height: 18)
    }
}

/// 도감 종 개요 — 특정 개체(MonDetailView)가 아니라 **종 자체**가 낼 수 있는 범위를 보여준다.
/// 일반형·이로치 스프라이트를 나란히(이로치는 잡은 적 있을 때만), 타입, 레벨 100 기준 능력치 최소~최대.
struct DexSpeciesDetailView: View {
    let store: CompanionStore
    let species: CompanionStore.DexSpecies
    /// Opens another species' detail in place — a "better option" row.
    var onOpenSpecies: (Int) -> Void = { _ in }
    var onClose: () -> Void
    /// False only for offscreen renders (`ScreenshotGenTests`): `ImageRenderer` draws a ScrollView blank.
    var scrolls = true

    /// A tapped move (suggested build or a learnset row) — shows MoveDetailView in this screen's place.
    @State private var selectedMoveID: Int?

    @State private var baseStats: BaseStats?
    /// 특성 슬러그 → 표시명. baseStats.abilities 를 다 채운 뒤 한 번에 조회한다(종당 1~3개뿐이라
    /// 병렬화할 정도는 아니다).
    @State private var abilityNames: [String: String] = [:]
    @State private var line: EvoLine?
    @State private var flavorText: String?
    @State private var genus: String?
    /// The species' full possible learnset (every level-up/TM move it could ever learn) — unlike
    /// MonDetailView's learnset use, this is never gated by an individual's level; it's a reference
    /// list of everything the species can learn.
    @State private var learnset: [LearnableMove] = []
    /// The appearance shown and pinned. Starts on the pinned form, else the first collected one.
    @State private var selectedForm: PokemonForm?

    private var collectedForms: [PokemonForm] { store.collectedForms(speciesID: species.id) }
    private var shownForm: PokemonForm? {
        selectedForm ?? (store.representativeSpeciesID == species.id ? store.representativeForm : nil)
            ?? collectedForms.first
    }
    private var shownFormIsShiny: Bool {
        PokemonForm.hasForms(speciesID: species.id)
            ? store.ownsShinyForm(speciesID: species.id, form: shownForm) : species.isShiny
    }

    /// A species never met has no saved name (the bundle carries none); the evolution line this page
    /// already loads has it, so no extra request.
    private var displayName: String {
        let name = (!species.isSeen ? line?.localizedName(species.id, store.language) : nil) ?? species.name
        return store.formDisplayName(name, speciesID: species.id, form: shownForm)
    }

    /// species.id 까지의 조상 경로를 트리에서 찾아 CompanionStore.lineItems 에 그대로 넘긴다 — 개체용
    /// pathIDs 가 없어도 같은 계산을 재사용할 수 있다(EvoNode.pathToNode 주석 참고: 종에 도달했다는
    /// 사실 자체가 그 경로 전체를 지나왔다는 증거라 조상 구간은 항상 .done 으로 취급해도 안전하다).
    private var lineNodes: [EvoLineItem] {
        guard let line, let pathIDs = line.tree.pathToNode(species.id) else { return [] }
        return CompanionStore.lineItems(pathIDs: pathIDs, stageIndex: pathIDs.count - 1,
                                        currentID: species.id, line: line)
    }

    var body: some View {
        if let selectedMoveID {
            MoveDetailView(store: store, moveID: selectedMoveID) { self.selectedMoveID = nil }
        } else {
            content
        }
    }

    private var content: some View {
        // 진화 라인·도감 설명까지 붙으니 길이가 종/언어마다 들쭉날쭉하다(설명 길이 편차가 특히 크다) —
        // MonDetailView 와 같은 이유로 고정 높이 예산 대신 이 화면만 스크롤하게 한다.
        let sections = VStack(alignment: .leading, spacing: 10) {
                header
                hero
                if !species.isSeen {
                    Label(store.l.dexNotSeen, systemImage: "eye.slash")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                flavorTextView
                if !lineNodes.isEmpty {
                    EvoLineView(nodes: lineNodes, mysteryLabel: store.l.unknownNextEvolution,
                                shiny: shownFormIsShiny, maxWidth: PopoverMetrics.contentWidth, form: shownForm)
                }
                if collectedForms.count > 1 { formPicker }
                // Pinning needs the species owned (`setRepresentative` refuses otherwise).
                if species.isSeen { representativeRow }
                if let entry = CompetitiveDex.shared.entries[species.id] {
                    BattleInfoSection(store: store, entry: entry,
                                      onOpenSpecies: onOpenSpecies, onOpenMove: { selectedMoveID = $0 })
                }
                abilitiesSection
                statsRangeSection
                levelUpMovesSection
                methodMovesSection(.egg, title: store.l.dexMovesEggTitle)
                methodMovesSection(.tutor, title: store.l.dexMovesTutorTitle)
                methodMovesSection(.legacy, title: store.l.dexMovesLegacyTitle)
                tmMovesSection
            }
        return Group {
            if scrolls { ScrollView { sections } } else { sections }
        }
        .task(id: species.baseID) { line = await store.line(baseID: species.baseID) }
        .task(id: species.id) { await FormNameStore.shared.load(speciesID: species.id) }
        .task(id: "\(species.id)-\(store.language.rawValue)") {
            let stats = await store.baseStats(speciesID: species.id)
            baseStats = stats
            var names: [String: String] = [:]
            for a in stats?.abilities ?? [] { names[a.name] = await store.abilityName(a.name) ?? a.name }
            abilityNames = names
            flavorText = await store.flavorText(speciesID: species.id)
            genus = await store.genus(speciesID: species.id)
        }
        // Learnset doesn't depend on language (just id/level) — key on species.id alone.
        .task(id: species.id) {
            // Egg moves come from the earlier stages of the line (see LearnMethod.egg).
            let path = await store.line(baseID: species.baseID)?.tree.pathToNode(species.id) ?? [species.id]
            learnset = await store.learnableMoves(speciesID: species.id, pathIDs: path)
        }
    }

    /// Every level-up move this species can ever learn, lowest level first — a reference list, not
    /// gated by any individual's current level (that gating lives in MonDetailView instead).
    private var levelUpMoves: [LearnableMove] {
        learnset.filter { $0.method == .levelUp }.sorted { $0.level < $1.level }
    }
    private var machineMoves: [LearnableMove] {
        learnset.filter { $0.method == .machine }
    }
    @ViewBuilder
    private func methodMovesSection(_ method: LearnMethod, title: String) -> some View {
        let moves = learnset.filter { $0.method == method }
        if !moves.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(moves, id: \.moveID) { lm in
                    moveButton(lm.moveID) {
                        HStack { MoveRow(store: store, moveID: lm.moveID); Spacer(minLength: 4) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var levelUpMovesSection: some View {
        if !levelUpMoves.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.dexMovesLevelUpTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(levelUpMoves, id: \.moveID) { lm in
                    moveButton(lm.moveID) {
                        HStack(spacing: 6) {
                            MoveRow(store: store, moveID: lm.moveID)
                            Spacer(minLength: 4)
                            Text(store.l.moveLearnAtLevel(lm.level)).font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var tmMovesSection: some View {
        if !machineMoves.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.dexMovesTMTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(machineMoves, id: \.moveID) { lm in
                    moveButton(lm.moveID) {
                        HStack { MoveRow(store: store, moveID: lm.moveID); Spacer(minLength: 4) }
                    }
                }
            }
        }
    }

    /// A learnset row that opens the move's detail — the whole row is the hit target.
    private func moveButton(_ moveID: Int, @ViewBuilder _ label: () -> some View) -> some View {
        Button { selectedMoveID = moveID } label: {
            HStack(spacing: 4) {
                label()
                Image(systemName: "info.circle").font(.caption2).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(store.l.moveDetailHint)
    }

    /// 메뉴바 고정 토글. 종 단위 선택이라 개체 화면(MonDetailView)이 아니라 도감 상세에 둔다 —
    /// 고를 수 있는 범위가 곧 도감이다.
    @ViewBuilder
    private var representativeRow: some View {
        let isPinned = store.representativeSpeciesID == species.id
            && (!PokemonForm.hasForms(speciesID: species.id) || store.representativeForm == shownForm)
        HStack(spacing: 6) {
            Image(systemName: isPinned ? "pin.fill" : "pin")
                .font(.caption).foregroundStyle(isPinned ? Color.accentColor : .secondary)
            Text(store.l.representativeTitle).font(.caption)
            Spacer()
            Button(isPinned ? store.l.representativeUnpin : store.l.representativePin) {
                if isPinned { store.clearRepresentative() } else { store.setRepresentative(species.id, form: shownForm) }
            }
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }

    /// Collected appearances of a species with forms; the choice drives the sprites and the pin.
    private var formPicker: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(store.l.chooseForm).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Text(store.l.formsCollected(collectedForms.count, of: PokemonForm.forms(speciesID: species.id).count))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            // Wraps instead of scrolling sideways: Unown alone has 28 letters.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 36, maximum: 36), spacing: 4)], alignment: .leading, spacing: 4) {
                    ForEach(collectedForms, id: \.self) { form in
                        let label = PokemonForm.label(speciesID: species.id, form: form, language: store.language) ?? form.rawValue
                        Button { selectedForm = form } label: {
                            SpriteView(speciesID: species.id, size: 32, form: form)
                                .frame(width: 36, height: 36)
                                .background(form == shownForm ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(label)
                        .accessibilityLabel(label)
                    }
            }
        }
    }

    @ViewBuilder
    private var flavorTextView: some View {
        if let flavorText {
            Text(flavorText).font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var header: some View {
        HStack {
            Button(action: onClose) { Image(systemName: "chevron.left") }
                .buttonStyle(.borderless)
                .accessibilityLabel(store.l.back)
            Text(store.l.dexTitle).font(.callout.weight(.semibold))
            Spacer()
        }
    }

    private var hero: some View {
        HStack(alignment: .top, spacing: 10) {
            spriteSlot(shiny: false, label: store.l.dexNormalLabel, locked: false)
            // 이로치는 실제로 잡은 적 있을 때만 색이 보인다 — 안 잡았으면 잠금 표시(EvoLineView 의
            // "mystery" 미리보기 미표시 규칙과 같은 결: 아직 못 본 것을 그대로 보여주지 않는다).
            spriteSlot(shiny: true, label: store.l.dexShinyLabel, locked: !shownFormIsShiny)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(displayName).font(.callout.weight(.semibold))
                    Text("#\(species.id)").font(.caption2).foregroundStyle(.secondary)
                    Text(store.l.rarityLabel(species.rarity).uppercased()).font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(rarityColor(species.rarity)).foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                if let genus {
                    Text(genus).font(.caption2).foregroundStyle(.secondary)
                }
                if let types = baseStats?.types, !types.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(types, id: \.self) { t in
                            Text(store.l.typeName(t).uppercased()).font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(typeColor(t)).foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                }
                if let baseStats {
                    Text(String(format: "%.1fm · %.1fkg", baseStats.heightM, baseStats.weightKg))
                        .font(.caption2).foregroundStyle(.secondary)
                    if !PokemonForm.isDefault(shownForm, speciesID: species.id) {
                        Text(store.l.defaultFormDataNote)
                            .font(.caption2).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer()
        }
    }

    private func spriteSlot(shiny: Bool, label: String, locked: Bool) -> some View {
        VStack(spacing: 2) {
            SpriteView(speciesID: species.id, size: 48, animated: true, shiny: shiny, form: shownForm)
                .frame(width: 48, height: 48)
                .background(Color.secondary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .opacity(locked ? 0.2 : 1)
                .overlay { if locked { Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary) } }
            Text(label).font(.system(size: 8)).foregroundStyle(.secondary)
        }
        .help(locked ? store.l.dexShinyLocked : label)
    }

    /// 이 종이 가질 수 있는 특성 후보 전부(일반 + 히든) — 부화하면 이 중 하나로 확정된다(개체 하나가
    /// 아니라 종 전체의 가능성을 보여주는 개요라 statsRangeSection 과 같은 결).
    @ViewBuilder
    private var abilitiesSection: some View {
        if let abilities = baseStats?.abilities, !abilities.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.dexAbilitiesTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(abilities, id: \.name) { a in
                    HStack(spacing: 4) {
                        Text(abilityNames[a.name] ?? a.name).font(.caption2)
                        if a.isHidden {
                            Text("(H)").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statsRangeSection: some View {
        if let baseStats {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.l.dexStatRangeTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                rangeRow(store.l.statHP, StatCalc.statRange(base: baseStats.hp, isHP: true))
                rangeRow(store.l.statAttack, StatCalc.statRange(base: baseStats.attack, isHP: false))
                rangeRow(store.l.statDefense, StatCalc.statRange(base: baseStats.defense, isHP: false))
                rangeRow(store.l.statSpecialAttack, StatCalc.statRange(base: baseStats.specialAttack, isHP: false))
                rangeRow(store.l.statSpecialDefense, StatCalc.statRange(base: baseStats.specialDefense, isHP: false))
                rangeRow(store.l.statSpeed, StatCalc.statRange(base: baseStats.speed, isHP: false))
            }
        }
    }

    /// 능력치 범위 막대 정규화 상한 — 레벨 100 최대치(IV31·EV252·상승성격) 대부분이 이 안에 들어온다.
    private static let rangeBarMax = 420.0

    private func rangeRow(_ label: String, _ range: (min: Int, max: Int)) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.caption2).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
            RangeBarView(lo: range.min, hi: range.max, scaleMax: Self.rangeBarMax)
            Text("\(range.min)–\(range.max)").font(.caption2.monospacedDigit())
                .frame(width: 56, alignment: .trailing)
        }
    }
}

/// The dex's "is it worth it?" block for one species: tier and what it means, why the tier was
/// lowered (if it was), role, a suggested build whose moves open their own detail, and up to ten
/// higher-rated Pokémon that could do the same job. All from the bundled `CompetitiveDex`.
private struct BattleInfoSection: View {
    let store: CompanionStore
    let entry: CompetitiveEntry
    var onOpenSpecies: (Int) -> Void
    var onOpenMove: (Int) -> Void

    @State private var abilityName: String?
    @State private var lostMoveNames: [String] = []
    /// Names for the line peak and the alternatives. The bundle has no names, so they come from the
    /// save (met species) or PokéAPI; until then a row shows its Dex number.
    @State private var speciesNames: [Int: String] = [:]

    private var dex: CompetitiveDex { .shared }

    private func name(_ id: Int) -> String { speciesNames[id] ?? store.speciesName(id) }

    var body: some View {
        let l = store.l
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(l.battleInfoTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                TierBadge(tier: entry.tier, size: 13)
                Text(entry.smogonTier).font(.caption2).foregroundStyle(.secondary)
            }
            .help(l.battleTierHelp(entry.smogonTier))
            Text(l.battleTierBlurb(entry.tier)).font(.caption).fixedSize(horizontal: false, vertical: true)
            if let peak = dex.linePeak(of: entry.id), peak.id != entry.id, peak.tier < entry.tier {
                Text(l.battleLinePeak(peak.tier.rawValue, name(peak.id)))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            adjustmentNotes(l)
            HStack(spacing: 4) {
                pill(l.battleRoleName(entry.role))
                pill(l.battleCategoryName(entry.category))
            }
            build(l)
            alternatives(l)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1))
        .task(id: "\(entry.id)-\(store.language.rawValue)") {
            abilityName = await store.abilityName(entry.build.ability)
            var names: [String] = []
            for id in entry.adjusted?.lostMoves ?? [] {
                if let move = await store.moveDetail(id: id) { names.append(move.localizedName(store.language)) }
            }
            lostMoveNames = names
            var resolved: [Int: String] = [:]
            let ids = [dex.linePeak(of: entry.id)?.id].compactMap { $0 } + dex.alternatives(to: entry.id).map(\.id)
            for id in ids { resolved[id] = await store.catalogSpeciesName(id) }
            speciesNames = resolved
        }
    }

    @ViewBuilder
    private func adjustmentNotes(_ l: L) -> some View {
        if let adjusted = entry.adjusted {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(adjusted.reasons, id: \.self) { reason in
                    let text = switch reason {
                    case .moves: l.battleAdjustedMoves(adjusted.from.rawValue, lostMoveNames.joined(separator: ", "))
                    case .item: l.battleAdjustedItem(adjusted.from.rawValue)
                    }
                    Label(text, systemImage: "arrow.down.circle")
                        .font(.caption2).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func pill(_ text: String) -> some View {
        Text(text.uppercased()).font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.3), lineWidth: 1))
    }

    private func build(_ l: L) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(l.battleBuildTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 6) {
                fact(l.battleAbility, Text(abilityName ?? entry.build.ability))
                fact(l.battleNature, natureText(l))
                fact(l.battleEVs, Text(evText(l)))
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                ForEach(entry.build.moves, id: \.self) { id in
                    Button { onOpenMove(id) } label: { KnownMoveCell(store: store, moveID: id) }
                        .buttonStyle(.plain)
                        .help(l.moveDetailHint)
                }
            }
            Text(l.battleMovesNote).font(.caption2).foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
            Text(sourceText(l)).font(.caption2).foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fact(_ label: String, _ value: Text) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary)
            value.font(.caption2.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// "Jolly +Spe −SpA" — the stat arrows are what the nature actually does.
    private func natureText(_ l: L) -> Text {
        let nature = entry.build.nature
        var text = Text(nature.name(store.language))
        if let up = nature.boostedStat, let down = nature.loweredStat {
            text = text + Text(" +\(statLabel(up, l))").foregroundColor(.green)
                + Text(" −\(statLabel(down, l))").foregroundColor(.red)
        }
        return text
    }

    private func statLabel(_ stat: Stat, _ l: L) -> String {
        switch stat {
        case .attack: return l.statAttack
        case .defense: return l.statDefense
        case .specialAttack: return l.statSpecialAttack
        case .specialDefense: return l.statSpecialDefense
        case .speed: return l.statSpeed
        }
    }

    private func evText(_ l: L) -> String {
        let ev = entry.build.evs
        return [(ev.hp, l.statHP), (ev.attack, l.statAttack), (ev.defense, l.statDefense),
                (ev.specialAttack, l.statSpecialAttack), (ev.specialDefense, l.statSpecialDefense),
                (ev.speed, l.statSpeed)]
            .filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " / ")
    }

    private func sourceText(_ l: L) -> String {
        guard entry.source.kind == .smogon, let format = entry.source.format, let set = entry.source.set else {
            return l.battleSourceAuto
        }
        return l.battleSourceSmogon(format.uppercased(), set)
    }

    @ViewBuilder
    private func alternatives(_ l: L) -> some View {
        let alts = dex.alternatives(to: entry.id)
        if !alts.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(l.battleBetterTitle).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Text(l.battleBetterHint).font(.caption2).foregroundStyle(.tertiary)
                ForEach(alts) { alt in
                    Button { onOpenSpecies(alt.id) } label: { alternativeRow(alt, l) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func alternativeRow(_ alt: CompetitiveEntry, _ l: L) -> some View {
        let seen = store.state.ownsSpecies(alt.id)
        let rarity = dex.rarity(of: alt.id)
        return HStack(spacing: 6) {
            SpriteView(speciesID: alt.id, size: 28)
                .frame(width: 28, height: 28)
                .grayscale(seen ? 0 : 1).opacity(seen ? 1 : 0.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(name(alt.id)).font(.caption.weight(.semibold)).lineLimit(1)
                HStack(spacing: 3) {
                    ForEach(alt.types, id: \.self) { t in
                        Text(l.typeName(t).uppercased()).font(.system(size: 7, weight: .bold))
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(typeColor(t)).foregroundStyle(.white).clipShape(Capsule())
                    }
                    Text(l.battleRoleName(alt.role)).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if let rarity {
                Text(l.rarityLabel(rarity).uppercased()).font(.system(size: 7, weight: .bold))
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(rarityColor(rarity)).foregroundStyle(.white).clipShape(Capsule())
            }
            TierBadge(tier: alt.tier)
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(4)
        .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityLabel([name(alt.id), alt.tier.rawValue, rarity.map(l.rarityLabel) ?? "",
                             seen ? "" : l.dexNotSeen].filter { !$0.isEmpty }.joined(separator: " · "))
    }
}

/// 값 하나가 아니라 [lo, hi] 구간을 0...scaleMax 축 위 막대로 그린다 — 종 스탯 범위(개요) 전용.
private struct RangeBarView: View {
    let lo: Int
    let hi: Int
    let scaleMax: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let loX = w * CGFloat(min(1, max(0, Double(lo) / scaleMax)))
            let hiX = w * CGFloat(min(1, max(0, Double(hi) / scaleMax)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.15))
                Capsule().fill(Color.accentColor.opacity(0.6))
                    .frame(width: max(2, hiX - loX))
                    .offset(x: loX)
            }
        }
        .frame(height: 6)
    }
}

/// 도감 한 칸 — 도감 번호 + 스프라이트 + 종 이름. 종 정보만 담는다(성격·획득 횟수는 로그의 몫).
/// 정적 스프라이트만 쓴다(animated 생략) — 한 페이지 24칸을 GIF 로 동시 재생하면 CPU 가 안 된다.
private struct DexSpeciesCell: View {
    let store: CompanionStore
    let species: CompanionStore.DexSpecies
    let onTap: () -> Void
    /// Name for a species never met: the bundle carries none, so it is fetched (cached per species).
    @State private var fetchedName: String?

    private var name: String { species.isSeen ? species.name : (fetchedName ?? species.name) }

    /// 로그(56)보다 작다 — 24칸 격자에 이름까지 담아야 한다. 원본 96×96 픽셀아트를
    /// interpolation(.none) 으로 축소하므로 이 크기에서도 식별에 문제없다.
    private static let thumb: CGFloat = 44

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 1) {
                SpriteView(speciesID: species.id, size: Self.thumb, form: cellForm)
                    .frame(width: Self.thumb, height: Self.thumb)
                    .grayscale(species.isSeen ? 0 : 1)
                    .opacity(species.isSeen ? 1 : 0.35)
                Text(name)
                    .font(.system(size: 9))
                    .foregroundStyle(species.isSeen ? .primary : .secondary)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            // 번호·이로치는 스프라이트(44)가 아니라 **칸 안쪽 폭**(74)에 건다 — 스프라이트에 걸면
            // 가운데 정렬된 44 기준이라 좌우 15 씩 안으로 밀려 번호가 칸 중앙 쪽에 떠 보인다.
            // 칸 기준으로 두면 양 끝으로 붙고, 픽셀아트 몸통과 겹치는 폭도 줄어든다.
            .task(id: "\(species.id)-\(store.language.rawValue)") {
                fetchedName = nil
                guard !species.isSeen else { return }
                fetchedName = await store.catalogSpeciesName(species.id)
            }
            .overlay(alignment: .topLeading) { numberTag }
            .overlay(alignment: .bottomTrailing) {
                if species.isSeen, PokemonForm.hasForms(speciesID: species.id) {
                    Text("\(collectedForms.count)/\(PokemonForm.forms(speciesID: species.id).count)")
                        .font(.system(size: 7, weight: .medium)).foregroundStyle(.secondary)
                        .padding(.horizontal, 2)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 10)
                }
            }
            .overlay(alignment: .topTrailing) {
                // ✨ = 이 종의 이로치를 잡은 적이 있다는 표식. 탭하면(상세 화면에서) 실제로 볼 수 있다.
                if species.isShiny {
                    Text("✨")
                        .font(.system(size: 8))
                        .padding(.horizontal, 2)
                        .background(.regularMaterial, in: Capsule())
                        .accessibilityLabel(store.l.dexShinyLabel)
                }
            }
            .padding(3)
            .background(Color.secondary.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }

    /// material 판 — 어두운 스프라이트 위에서도 읽히게(라이트/다크 자동).
    /// 스프라이트 위 라벨에 이미 쓰는 패턴과 동일.
    private var numberTag: some View {
        Text("#\(species.id)")
            .font(.system(size: 8, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 2)
            .background(.regularMaterial, in: Capsule())
    }

    /// 툴팁과 접근성 라벨이 같은 문장을 쓴다 — 칸이 글자로 못 보여주는 희귀도를 담는다.
    /// ✨ 는 이모지라 스크린리더가 일관되게 읽지 못하므로 명사로 함께 넣는다.
    private var collectedForms: [PokemonForm] { store.collectedForms(speciesID: species.id) }
    private var cellForm: PokemonForm? {
        guard species.isSeen else { return nil }
        if store.representativeSpeciesID == species.id, let pinned = store.representativeForm { return pinned }
        return collectedForms.first
    }

    private var tooltip: String {
        var parts = ["#\(species.id) \(name)", store.l.rarityLabel(species.rarity)]
        if species.isSeen, PokemonForm.hasForms(speciesID: species.id) {
            parts.append(store.l.formsCollected(collectedForms.count, of: PokemonForm.forms(speciesID: species.id).count))
        }
        if species.isShiny { parts.append(store.l.dexShinyLabel) }
        if !species.isSeen { parts.append(store.l.dexNotSeen) }
        return parts.joined(separator: " · ")
    }
}

/// 포획 로그 한 항목 — 희귀도·성격 헤더 + 진화 체인 스프라이트(각 밑에 종 이름) + 잡은 시각.
/// 체인 각 종의 이름은 저장분이 있으면 body 에서 즉시(플래시 없음), 없으면(구버전) .task 로 조회 후 백필.
private struct DexEntryRow: View {
    let store: CompanionStore
    let entry: DexEntry
    @Environment(PopoverNavigation.self) private var nav
    @State private var resolved: [Int: String] = [:]

    /// 카드 안쪽 여백. 진화 라인이 쓸 수 있는 폭 계산과 단일 소스를 공유한다.
    private static let cardPadding: CGFloat = 8

    var body: some View {
        // 저장분 우선(즉시·언어대응), 없으면 async 로 채운 resolved 사용.
        let names = resolved.isEmpty ? store.dexStoredChainNames(entry) : resolved
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(store.l.rarityLabel(entry.rarity).uppercased())
                    .font(.system(size: 8, weight: .bold))
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(rarityColor(entry.rarity)).foregroundStyle(.white)
                    .clipShape(Capsule())
                if store.isTrainingLogEntry(entry) {
                    RaisingBadge(label: store.l.dexRaising)
                }
                if entry.isShiny {
                    // 이모지는 스크린리더가 일관되게 읽지 못해 명사 라벨을 붙인다(도감 칸과 동일 규칙).
                    Text("✨").font(.system(size: 10))
                        .accessibilityLabel(store.l.dexShinyLabel)
                }
                if let formLabel {
                    Text(formLabel).font(.system(size: 9)).foregroundStyle(.secondary)
                }
                Spacer()
                Text(store.l.acquisitionLabel(entry.source))
                    .font(.system(size: 9)).foregroundStyle(.secondary)
            }
            EvoLineView(nodes: entry.chainOrder.map { EvoLineItem(.species($0), .done) },
                        mysteryLabel: store.l.unknownNextEvolution, thumb: 56,
                        shiny: entry.isShiny, names: names,
                        maxWidth: PopoverMetrics.contentWidth - Self.cardPadding * 2,
                        onOpenSpecies: { nav.openDex($0) }, canOpen: { store.state.ownsSpecies($0) },
                        openLabel: store.l.openInPokedex, form: entry.form)
            if let caughtAt = entry.caughtAt {
                Text(caughtAt, style: .relative).font(.system(size: 9)).foregroundStyle(.tertiary)
            }
        }
        .padding(Self.cardPadding)
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .task(id: "\(entry.id)-\(store.language.rawValue)") {
            if store.dexStoredChainNames(entry) == nil {   // 저장분 없으면(구버전) 조회
                resolved = await store.dexResolveChainNames(entry)
            }
            await FormNameStore.shared.load(speciesID: entry.finalID)
        }
    }

    /// The row's appearance, named only where the line has forms and this one needs naming.
    private var formLabel: String? {
        guard let form = PokemonForm.resolved(speciesID: entry.finalID, form: entry.form),
              entry.finalID == PokemonForm.unownSpeciesID || !PokemonForm.isDefault(form, speciesID: entry.finalID)
        else { return nil }
        return PokemonForm.label(speciesID: entry.finalID, form: form, language: store.language)
    }
}

/// Accent text on a 14% accent tint was near-invisible on the popover's grey. Primary text keeps
/// contrast in both appearances; the outline keeps it distinct from the solid rarity pill beside it.
private struct RaisingBadge: View {
    let label: String
    var body: some View {
        Text(label.uppercased())
            .font(.system(size: 8, weight: .bold))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .foregroundStyle(.primary)
            .background(Color.accentColor.opacity(0.28))
            .overlay(Capsule().strokeBorder(Color.accentColor, lineWidth: 1))
            .clipShape(Capsule())
    }
}
