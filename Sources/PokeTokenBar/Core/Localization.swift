import Foundation

/// 앱 전체 UI 문자열 — 언어별. 단일 소스(AppLanguage)에서 파생한다.
/// 뷰는 `companion.l.<key>` 로 접근하며, language 변경 시 @Observable 로 자동 재렌더된다.
/// 포켓몬 이름은 PokéAPI 다국어 데이터(EvoLine.localizedName)에서 별도로 온다.
struct L {
    let lang: AppLanguage
    init(_ lang: AppLanguage) { self.lang = lang }

    /// `fr` is optional on purpose.
    ///
    /// Upstream's own strings pass a real French value. This fork has added strings of its own,
    /// and inventing French for them would put unreviewed translations in front of users while
    /// looking exactly as authoritative as the real ones. Falling back to English is visibly
    /// untranslated, which is the honest failure. Supply `fr` when a translation is actually
    /// reviewed.
    private func t(_ ko: String, _ en: String, _ ja: String, _ es: String,
                   _ fr: String? = nil, _ pt: String? = nil) -> String {
        switch lang {
        case .ko: return ko
        case .en: return en
        case .ja: return ja
        case .es: return es
        case .fr: return fr ?? en
        case .pt: return pt ?? en
        }
    }

    // MARK: 탭
    var home: String { t("홈", "Home", "ホーム", "Inicio", "Accueil", "Início") }
    /// 상위 탭 이름 — 안에서 도감/포획 로그를 세그먼트로 전환하므로 둘을 아우르는 말이어야 한다.
    /// (ko 가 "도감"이면 탭과 세그먼트가 같은 이름이 돼 en/ja 의 Collection/コレクション 과도 어긋난다.)
    var collection: String { t("컬렉션", "Collection", "コレクション", "Colección", "Collection", "Coleção") }

    // MARK: 헤더 (오늘/주/월)
    var todayTokens: String { t("오늘 사용한 토큰", "Today's tokens", "本日のトークン", "Tokens de hoy", "Tokens du jour", "Tokens de hoje") }
    var thisWeek: String { t("이번 주", "This week", "今週", "Esta semana", "Cette semaine", "Esta semana") }
    var thisMonth: String { t("이번 달", "This month", "今月", "Este mes", "Ce mois-ci", "Este mês") }
    /// 일별 추이 막대 행의 제목. 범위가 "이번 달"임을 문구에 담는다, 롤링 30일로 읽히면 안 된다.
    /// de 는 "Täglich diesen Monat" 이 캡션 폭을 넘겨 줄바꿈된다(실측 79.5pt vs 66.5pt) →
    /// `weekly` 의 fr "Hebdo" 와 같은 이유로 줄인다. 바로 위 줄이 "Dieser Monat" 이라 문맥은 남는다.
    var dailyTrend: String { t("이번 달 일별", "Daily this month", "今月の日別",
                               "Diario de este mes", "Par jour ce mois-ci", "Diário deste mês") }
    var dailyTrendPeriod: String { t("일별 추이 기간", "Daily trend period", "日別推移の期間",
                                     "Período de tendencia diaria", "Période de tendance quotidienne", "Período de tendência diária") }
    var dailyTrend7d: String { t("최근 7일", "Last 7 days", "直近7日",
                                 "Últimos 7 días", "7 derniers jours", "Últimos 7 dias") }
    var dailyTrend14d: String { t("최근 14일", "Last 14 days", "直近14日",
                                  "Últimos 14 días", "14 derniers jours", "Últimos 14 dias") }
    var dailyTrend21d: String { t("최근 21일", "Last 21 days", "直近21日",
                                  "Últimos 21 días", "21 derniers jours", "Últimos 21 dias") }
    var dailyTrendMonth: String { t("이번 달", "This month", "今月",
                                    "Este mes", "Ce mois-ci", "Este mês") }

    func title(for window: DailyTrendWindow) -> String {
        switch window {
        case .d7: return dailyTrend7d
        case .d14: return dailyTrend14d
        case .d21: return dailyTrend21d
        case .month: return dailyTrendMonth
        }
    }
    /// 추이의 최댓값 라벨, 막대 높이가 상대값이라 절대 스케일을 한 군데는 적어줘야 한다.
    var peakDay: String { t("최다", "Peak", "最多", "Máx.", "Max.", "Máx.") }
    /// 최근 16주 히트맵의 제목. 막대 제목보다 짧게 둔다: 캡션 한 줄에 리드아웃(날짜·토큰·비용)과
    /// 최댓값이 같이 들어가야 한다. 숫자는 `ActivityHeatmapMetrics.weeks` 와 맞춘다
    /// (`ActivityVisualizationTests` 가 대조한다).
    var recentHeatmap: String {
        t("최근 16주", "16 weeks", "16週間", "16 semanas", "16 semaines", "16 semanas")
    }
    /// 활동 시각화를 클릭으로 바꿀 수 있다는 안내(툴팁). 클릭 순환은 발견성이 낮아
    /// 점(`PageDots`)과 이 툴팁이 유일한 단서다.
    var activitySwitchHint: String {
        t("클릭해서 다른 표시로 전환", "Click to switch the view", "クリックで表示を切り替え",
          "Haz clic para cambiar la vista", "Cliquez pour changer d'affichage",
          "Clique para alternar a exibição")
    }

    // MARK: 한도 섹션
    var limitsOfficial: String { t("한도 (공식)", "Limits (official)", "上限（公式）", "Límites (oficial)", "Limites (officiel)", "Limites (oficiais)") }
    var fiveHourSession: String { t("5시간 세션", "5-hour session", "5時間セッション", "Sesión de 5 horas", "Session de 5 h", "Sessão de 5 horas") }
    var weekly: String { t("주간", "Weekly", "週間", "Semanal", "Hebdo", "Semanal") }
    var weeklyOpus: String { t("주간 Opus", "Weekly Opus", "週間 Opus", "Opus semanal", "Opus hebdo", "Opus semanal") }
    var weeklySonnet: String { t("주간 Sonnet", "Weekly Sonnet", "週間 Sonnet", "Sonnet semanal", "Sonnet hebdo", "Sonnet semanal") }
    var claudeCurrentBlock: String { t("Claude 현재 5h 블록", "Claude current 5h block", "Claude 現在の5hブロック", "Bloque actual de 5h de Claude", "Bloc 5 h actuel de Claude", "Bloco atual de 5h do Claude") }
    var reset: String { t("리셋", "Reset", "リセット", "Reinicio", "Réinit.", "Renovação") }
    /// 페이스 눈금 툴팁. "적정 사용량"으로 부르지 않는다. 덜 쓰라는 권고가 아니라 "이 속도면 리셋
    /// 전에 소진된다"는 기준선이고, 창을 다 채워 쓸 이유가 없는 날에 규범으로 읽히면 안 된다.
    func paceHint(_ percent: String) -> String {
        t("페이스: 창 시간만큼 균등하게 썼다면 지금 \(percent)입니다.",
          "Pace: an even burn across this window would sit at \(percent) now.",
          "ペース：この枠を均等に使っていれば今は \(percent) です。",
          "Ritmo: un consumo uniforme en esta ventana estaría en \(percent) ahora.",
          "Rythme : une consommation régulière sur cette fenêtre serait à \(percent).",
          "Ritmo: um consumo uniforme nesta janela estaria em \(percent) agora.")
    }
    var limitReached: String { t("한도 도달", "Limit reached", "上限到達", "Límite alcanzado", "Limite atteinte", "Limite atingido") }
    var personalSpendLimit: String { t("개인 사용 한도", "Personal spend limit", "個人利用上限", "Límite de gasto personal", "Limite de dépense personnelle", "Limite de gasto pessoal") }
    var staleLimits: String { t("갱신 지연", "Stale", "更新遅延", "Desactualizado", "Périmé", "Desatualizado") }
    var refresh: String { t("갱신", "Refresh", "更新", "Actualizar", "Actualiser", "Atualizar") }
    var limitsTapToLoad: String { t("공식 한도 불러오기", "Load official limits", "公式上限を読み込む", "Cargar límites oficiales", "Charger les limites officielles", "Carregar limites oficiais") }
    /// 페이스 대비 단계 이름. paceHint 와 같은 이유로 "적정"처럼 규범적인 말은 피하고
    /// 소진 속도만 묘사한다.
    func paceTier(_ tier: PaceTier) -> String {
        switch tier {
        case .wayUnder: return t("여유 많음", "Well under pace", "かなり余裕", "Muy por debajo del ritmo", "Bien sous le rythme", "Bem abaixo do ritmo")
        case .under: return t("여유", "Under pace", "余裕あり", "Por debajo del ritmo", "Sous le rythme", "Abaixo do ritmo")
        case .onPace: return t("페이스대로", "On pace", "ペース通り", "Al ritmo", "Dans le rythme", "No ritmo")
        case .slightlyOver: return t("조금 빠름", "Slightly fast", "やや速い", "Algo rápido", "Un peu rapide", "Um pouco rápido")
        case .over: return t("빠름", "Fast", "速い", "Rápido", "Rapide", "Rápido")
        case .wayOver: return t("매우 빠름", "Very fast", "とても速い", "Muy rápido", "Très rapide", "Muito rápido")
        }
    }
    /// 페이스 대비 차이(%p). **쓴 양**으로 말한다, "앞섬/위" 같은 위치 표현은 잔량 모드에서
    /// 채움이 마커보다 짧게 그려질 때 방향이 반대로 읽힌다(#286 부류). 0 이면 문구 없음.
    /// 유럽어는 단계 이름("Under pace")이 이미 "페이스"를 말하므로 여기선 반복하지 않는다.
    func paceDelta(_ points: Int) -> String? {
        if points > 0 {
            return t("페이스보다 \(points)%p 더 씀", "\(points) pts more used", "ペースより\(points)pt多く使用",
                     "\(points) pts más de uso", "\(points) pts de plus utilisés",
                     "\(points) p.p. a mais de uso")
        }
        if points < 0 {
            let n = -points
            return t("페이스보다 \(n)%p 덜 씀", "\(n) pts less used", "ペースより\(n)pt少なく使用",
                     "\(n) pts menos de uso", "\(n) pts de moins utilisés",
                     "\(n) p.p. a menos de uso")
        }
        return nil
    }

    /// 프로바이더 상태 페이지 인시던트 지표 → 현지화 라벨(표시 전용).
    func providerStatusLabel(_ indicator: ProviderStatusIndicator) -> String {
        switch indicator {
        case .operational: return t("정상", "Operational", "正常", "Operativo", "Opérationnel", "Operacional")
        case .minor:       return t("일부 장애", "Minor issues", "一部障害", "Problemas menores", "Problèmes mineurs", "Problemas menores")
        case .major:       return t("장애", "Major outage", "障害", "Interrupción grave", "Panne majeure", "Interrupção grave")
        case .critical:    return t("심각한 장애", "Critical outage", "重大障害", "Interrupción crítica", "Panne critique", "Interrupção crítica")
        case .maintenance: return t("점검 중", "Maintenance", "メンテナンス", "Mantenimiento", "Maintenance", "Manutenção")
        case .unknown:     return t("상태 불명", "Status unknown", "状態不明", "Estado desconocido", "État inconnu", "Status desconhecido")
        }
    }
    func plan(_ p: String) -> String { t("플랜 \(p)", "Plan \(p)", "プラン \(p)", "Plan \(p)", "Forfait \(p)", "Plano \(p)") }
    func forecastReach(_ time: String) -> String {
        t("현재 속도면 \(time) 한도 도달", "At current rate, limit hit at \(time)", "現在のペースで \(time) に上限到達", "Al ritmo actual, límite alcanzado a las \(time)", "À ce rythme, limite atteinte à \(time)", "No ritmo atual, limite atingido às \(time)")
    }
    var forecastNoReach: String {
        t("현재 속도로는 리셋 전 한도 도달 없음", "Won't hit limit before reset at current rate", "現在のペースではリセット前に上限到達なし", "Al ritmo actual, no alcanzarás el límite antes del reinicio", "À ce rythme, tu n'atteindras pas la limite avant la réinit.", "No ritmo atual, você não vai bater o limite antes da renovação")
    }

    /// Claude oauth/usage 신형 limits[] 엔트리 이름 — kind + 모델 스코프 기반.
    func claudeLimitEntry(kind: String?, model: String?) -> String {
        switch kind {
        case "session": return fiveHourSession
        case "weekly_all": return weekly
        case "weekly_scoped":
            // 모델명이 없으면 레거시 "주간" 행과 이름이 겹치므로 scoped 임을 구분 표기
            guard let model else { return t("주간 (모델별)", "Weekly (scoped)", "週間（モデル別）", "Semanal (por modelo)", "Hebdo (par modèle)", "Semanal (por modelo)") }
            return t("주간 \(model)", "Weekly \(model)", "週間 \(model)", "Semanal \(model)", "Hebdo \(model)", "Semanal \(model)")
        default:
            let base = kind ?? "limit"
            let name = model.map { " \($0)" } ?? ""
            return base.replacingOccurrences(of: "_", with: " ") + name
        }
    }

    /// Codex 한도 윈도우 이름 (windowDurationMins 기반). 알림·팝오버 공통.
    func codexWindow(_ mins: Int?) -> String {
        switch mins {
        case 300: return fiveHourSession
        case 10_080: return weekly
        case let m? where m >= 60 && m % 60 == 0:
            let h = m / 60
            return t("\(h)시간", "\(h)h", "\(h)時間", "\(h)h", "\(h) h", "\(h)h")
        case let m?: return t("\(m)분", "\(m)m", "\(m)分", "\(m)m", "\(m) min", "\(m) min")
        case nil: return t("한도", "Limit", "上限", "Límite", "Limite", "Limite")
        }
    }

    /// Antigravity 한도 그룹 및 윈도우 이름
    var antigravityGeminiGroup: String { t("Gemini 모델군", "Gemini Models", "Gemini モデル群", "Modelos Gemini", "Modèles Gemini", "Modelos Gemini") }
    var antigravityThirdPartyGroup: String { t("Claude & GPT 모델군", "Claude & GPT Models", "Claude & GPT モデル群", "Modelos Claude y GPT", "Modèles Claude et GPT", "Modelos Claude e GPT") }
    func antigravityWindow(window: String?, bucketId: String) -> String {
        if window == "5h" || bucketId.contains("5h") {
            return fiveHourSession
        }
        if window == "weekly" || bucketId.contains("weekly") {
            return weekly
        }
        return t("한도", "Limit", "上限", "Límite", "Limite", "Limite")
    }

    // MARK: 푸터
    var refreshNow: String { t("지금 새로고침", "Refresh now", "今すぐ更新", "Actualizar ahora", "Actualiser maintenant", "Atualizar agora") }
    var updated: String { t("갱신", "Updated", "更新", "Actualizado", "Mis à jour", "Atualizado") }
    var settings: String { t("설정", "Settings", "設定", "Ajustes", "Réglages", "Ajustes") }
    var back: String { t("뒤로", "Back", "戻る", "Atrás", "Retour", "Voltar") }
    var generalSectionTitle: String { t("일반", "General", "一般", "General", "Général", "Geral") }
    var menuBarSectionTitle: String { t("메뉴바에 표시", "Show in menu bar", "メニューバーに表示", "Mostrar en la barra de menús", "Afficher dans la barre des menus", "Mostrar na barra de menus") }
    var advancedSectionTitle: String { t("고급", "Advanced", "詳細", "Avanzado", "Avancé", "Avançado") }
    var advancedDisclosureLabel: String { t("고급 설정 · 진단", "Advanced · diagnostics", "詳細設定・診断", "Avanzado · diagnóstico", "Avancé · diagnostics", "Avançado · diagnóstico") }
    var aboutSupportSectionTitle: String { t("정보 & 지원", "About & Support", "情報とサポート", "Acerca de y soporte", "À propos et assistance", "Sobre e suporte") }
    var quit: String { t("종료", "Quit", "終了", "Salir", "Quitter", "Encerrar") }
    var tokenInput: String { t("입력", "Input", "入力", "Entrada", "Entrée", "Entrada") }
    var tokenOutput: String { t("출력", "Output", "出力", "Salida", "Sortie", "Saída") }
    var tokenCacheWrite: String { t("캐시 쓰기", "Cache write", "キャッシュ書込", "Escritura caché", "Écriture cache", "Gravação cache") }
    var tokenCacheRead: String { t("캐시 읽기", "Cache read", "キャッシュ読込", "Lectura caché", "Lecture cache", "Leitura cache") }
    var website: String { t("웹사이트", "Website", "ウェブサイト", "Sitio web", "Site web", "Site") }
    var sponsor: String { t("후원", "Sponsor", "支援", "Apoyar", "Soutenir", "Apoiar") }
    var evolutionScrollPrevious: String { t("이전 진화 보기", "Show previous evolutions", "前の進化を見る", "Ver evoluciones anteriores", "Voir les évolutions précédentes", "Ver evoluções anteriores") }
    var evolutionScrollNext: String { t("다음 진화 보기", "Show next evolutions", "次の進化を見る", "Ver evoluciones siguientes", "Voir les évolutions suivantes", "Ver próximas evoluções") }
    // MARK: Usage recap
    var recapOpen: String { t("사용량 돌아보기", "Usage recap", "使用量のふりかえり", "Resumen de uso", "Récap d'utilisation", "Resumo de uso") }
    var recapDetails: String { t("상세", "Details", "詳細", "Detalle", "Détails", "Detalhes") }
    var recapTokensUnit: String { t("토큰", "tokens", "トークン", "tokens", "tokens", "tokens") }
    func recapScopeName(_ scope: RecapScope) -> String {
        switch scope {
        case .week: t("주간", "Week", "週", "Semana", "Semaine", "Semana")
        case .month: t("월간", "Month", "月", "Mes", "Mois", "Mês")
        case .year: t("연간", "Year", "年", "Año", "Année", "Ano")
        }
    }
    /// Shown under a running period, whose chip compares the same number of days.
    func recapCompareSoFar(_ scope: RecapScope) -> String {
        switch scope {
        case .week: t("지난주 같은 기간과 비교", "Compared with the same days last week", "先週の同じ期間と比較",
                      "Comparado con los mismos días de la semana pasada", "Comparé aux mêmes jours de la semaine dernière",
                      "Comparado com os mesmos dias da semana passada")
        case .month: t("지난달 같은 기간과 비교", "Compared with the same days last month", "先月の同じ期間と比較",
                       "Comparado con los mismos días del mes pasado", "Comparé aux mêmes jours du mois dernier",
                       "Comparado com os mesmos dias do mês passado")
        case .year: t("작년 같은 기간과 비교", "Compared with the same days last year", "昨年の同じ期間と比較",
                      "Comparado con los mismos días del año pasado", "Comparé aux mêmes jours de l'an dernier",
                      "Comparado com os mesmos dias do ano passado")
        }
    }
    var recapPrevious: String { t("이전", "Previous", "前へ", "Anterior", "Précédent", "Anterior") }
    var recapNext: String { t("다음", "Next", "次へ", "Siguiente", "Suivant", "Próximo") }
    var recapBestDay: String { t("최고의 날", "Best day", "最高の日", "Mejor día", "Meilleur jour", "Melhor dia") }
    var recapActiveDays: String { t("활동한 날", "Active days", "稼働日", "Días activos", "Jours actifs", "Dias ativos") }
    var recapBestStreak: String { t("최장 연속", "Best streak", "最長連続", "Mejor racha", "Meilleure série", "Melhor sequência") }
    /// Current-streak badge tooltip. The number sits inside the sentence, so word order is left to
    /// each language.
    func streakDays(_ count: Int) -> String {
        t("\(count)일 연속 사용", "\(count)-day streak", "\(count)日連続", "Racha de \(count) días",
          "Série de \(count) jours", "\(count) dias seguidos")
    }
    /// The same while today has no usage yet: the run is intact but ends yesterday. Says what keeps
    /// it going instead of implying it is already lost.
    func streakDaysPending(_ count: Int) -> String {
        t("\(count)일 연속: 오늘 사용하면 이어집니다", "\(count)-day streak: use it today to keep it going",
          "\(count)日連続：今日使えば続きます", "Racha de \(count) días: úsalo hoy para mantenerla",
          "Série de \(count) jours : utilisez-le aujourd'hui pour la garder",
          "\(count) dias seguidos: use hoje para manter")
    }
    var recapGraduates: String { t("졸업", "Graduated", "卒業", "Graduados", "Diplômés", "Formados") }
    var recapNoData: String { t("기록 없음", "no data", "記録なし", "sin datos", "pas de données", "sem dados") }
    func recapCurrentPeriod(_ scope: RecapScope) -> String {
        switch scope {
        case .week: thisWeek
        case .month: thisMonth
        case .year: t("올해", "This year", "今年", "Este año", "Cette année", "Este ano")
        }
    }
    func recapDays(_ count: Int) -> String {
        t("\(count)일", "\(count)d", "\(count)日", "\(count) d", "\(count) j", "\(count) d")
    }
    func recapBestDayLine(_ day: String, _ tokens: String) -> String {
        t("최고의 날은 \(day) — \(tokens) 토큰.",
          "Your best day was \(day) — \(tokens) tokens.",
          "最高の日は \(day)、\(tokens) トークン。",
          "Tu mejor día fue el \(day): \(tokens) tokens.",
          "Ton meilleur jour, c'était \(day) : \(tokens) tokens.",
          "Seu melhor dia foi \(day): \(tokens) tokens.")
    }
    var recapNoGraduates: String {
        t("이 기간에 졸업한 포켓몬이 없어요.", "No graduation in this period.", "この期間の卒業はありません。",
          "Ninguna graduación en este periodo.", "Aucun diplômé sur cette période.",
          "Nenhuma formatura neste período.")
    }

    // MARK: 설정
    var refreshInterval: String { t("새로고침 간격", "Refresh interval", "更新間隔", "Intervalo de actualización", "Intervalle d'actualisation", "Intervalo de atualização") }
    var language: String { t("언어", "Language", "言語", "Idioma", "Langue", "Idioma") }
    var menuBarItems: String { t("메뉴바 표시 항목 (복수 선택)", "Menu bar items (multi-select)", "メニューバー表示項目（複数選択）", "Elementos de la barra de menús (selección múltiple)", "Éléments de la barre des menus (sélection multiple)", "Itens da barra de menus (seleção múltipla)") }
    var todayTokensShort: String { t("오늘 토큰", "Today's tokens", "本日のトークン", "Tokens de hoy", "Tokens du jour", "Tokens de hoje") }
    var todayCost: String { t("오늘 비용 ($)", "Today's cost ($)", "本日のコスト ($)", "Coste de hoy ($)", "Coût du jour ($)", "Custo de hoje ($)") }
    var limitPercent: String { t("한도 %", "Limit %", "上限 %", "Límite %", "Limite %", "Limite %") }
    var animationQualityLabel: String { t("애니메이션", "Animation", "アニメーション", "Animación", "Animation", "Animação") }
    var menuLimitColor: String {
        t("퍼센트 색상", "Percent color", "パーセントの色", "Color del porcentaje", "Couleur du pourcentage",
          "Cor da porcentagem")
    }
    var menuLimitColorHint: String {
        t("팝오버 한도 게이지와 같은 색", "Same colors as the popover limit gauges",
          "ポップオーバーの上限ゲージと同じ色", "Los mismos colores que los medidores de límite",
          "Les mêmes couleurs que les jauges de limite", "As mesmas cores dos medidores de limite")
    }
    func menuLimitColorMode(_ mode: UsageStore.MenuLimitColorMode) -> String {
        switch mode {
        case .gauge:
            return t("게이지와 같게", "Match gauges", "ゲージと同じ", "Como los medidores",
                     "Comme les jauges", "Como os medidores")
        case .attention:
            return t("주의 단계만", "Only when fast", "速いときだけ", "Solo si va rápido",
                     "Seulement si rapide", "Só quando rápido")
        case .off:
            return t("끔", "Off", "オフ", "Desactivado", "Désactivé", "Desligado")
        }
    }
    var animationQualityHint: String {
        t("부드러울수록 배터리를 더 씁니다", "Smoother uses more battery",
          "滑らかにするとバッテリー消費が増えます", "Más fluido consume más batería",
          "Plus fluide consomme plus de batterie", "Mais fluido consome mais bateria")
    }
    var animationPowerSaver: String { t("배터리 절약", "Power saver", "バッテリー優先", "Ahorro de batería", "Économie d'énergie", "Economia de bateria") }
    var animationBalanced: String { t("기본", "Balanced", "標準", "Equilibrado", "Équilibré", "Equilibrado") }
    var animationSmooth: String { t("부드럽게", "Smooth", "滑らか", "Fluido", "Fluide", "Fluido") }
    var limitDisplayModeLabel: String { t("한도 표시 방식", "Limit display", "上限の表示", "Visualización del límite", "Affichage de la limite", "Exibição do limite") }
    var limitDisplayUsed: String { t("사용량", "Used", "使用量", "Usado", "Utilisé", "Usado") }
    var limitDisplayRemaining: String { t("남은 양", "Remaining", "残量", "Restante", "Restant", "Restante") }
    /// 팝오버 한도 행의 remaining 모드 표시 — %에 자기설명 접미사를 붙인다.
    func percentRemaining(_ percent: String) -> String {
        t("\(percent) 남음", "\(percent) left", "残り\(percent)", "\(percent) restante", "\(percent) restant", "\(percent) restante")
    }
    var allOffHint: String { t("전부 끄면 캐릭터만 표시됩니다", "All off shows only the character", "すべてオフにするとキャラクターのみ表示", "Si desactivas todo, solo se mostrará el personaje", "Tout désactiver n'affiche que le personnage", "Se desativar tudo, só o personagem aparece") }
    // MARK: 대표 포켓몬
    var floatingPetSectionTitle: String { t("플로팅 펫", "Floating Pet", "フローティングペット", "Mascota flotante", "Compagnon flottant", "Mascote flutuante") }
    var floatingPetEnableLabel: String { t("플로팅 펫 표시", "Show floating pet", "フローティングペットを表示", "Mostrar mascota flotante", "Afficher le compagnon flottant", "Mostrar mascote flutuante") }
    var floatingPetHideLabel: String { t("플로팅 펫 숨기기", "Hide floating pet", "フローティングペットを隠す", "Ocultar mascota flotante", "Masquer le compagnon flottant", "Ocultar mascote flutuante") }
    var floatingPetHint: String {
        t("포켓몬이 화면 위에 떠 있어요 — 드래그로 위치를 옮길 수 있어요",
          "Your Pokémon floats over the screen — drag to reposition",
          "ポケモンが画面の上に浮かびます — ドラッグで移動できます",
          "Tu Pokémon flota sobre la pantalla — arrástralo para moverlo",
          "Ton Pokémon flotte au-dessus de l'écran — fais-le glisser pour le déplacer",
          "Seu Pokémon flutua sobre a tela — arraste para reposicionar")
    }
    var floatingPetSizeLabel: String { t("크기", "Size", "サイズ", "Tamaño", "Taille", "Tamanho") }
    /// 지금은 한도 알림만 말풍선으로 뜨지만, 알림 종류가 늘어도 이 라벨은 그대로 쓴다.
    var floatingPetBubbleAlertsLabel: String {
        t("말풍선으로 알림 받기", "Show notifications as bubbles", "通知を吹き出しで表示", "Mostrar notificaciones como globos", "Afficher les notifications en bulles", "Mostrar notificações em balões")
    }
    var floatingPetMenuOpen: String { t("토큰 바 열기", "Open Token Bar", "トークンバーを開く", "Abrir Token Bar", "Ouvrir Token Bar", "Abrir o Token Bar") }
    var floatingPetMenuHide: String {
        t("이 플로팅 펫 고정 해제", "Unpin this floating pet", "このフローティングペットのピン留めを解除",
          "Dejar de fijar esta mascota flotante")
    }
    var floatingPetMenuShowBack: String {
        t("뒷모습 보기", "Show back sprite", "後ろ姿を表示", "Mostrar sprite trasero")
    }
    var floatingPetMenuShowFront: String {
        t("앞모습 보기", "Show front sprite", "前姿を表示", "Mostrar sprite frontal")
    }
    var floatingPetMenuFlip: String {
        t("좌우 반전", "Flip horizontally", "左右反転", "Voltear horizontalmente")
    }
    func floatingPetHoverTokensOnly(_ tokens: String) -> String {
        t("오늘 \(tokens) 토큰", "Today: \(tokens) tokens", "今日: \(tokens) トークン", "Hoy: \(tokens) tokens", "Aujourd'hui : \(tokens) tokens", "Hoje: \(tokens) tokens")
    }
    func floatingPetHoverWithLimit(_ tokens: String, _ percent: String) -> String {
        t("오늘 \(tokens) 토큰 (한도 \(percent))",
          "Today: \(tokens) tokens (limit \(percent))",
          "今日: \(tokens) トークン（上限 \(percent)）",
          "Hoy: \(tokens) tokens (límite \(percent))",
          "Aujourd'hui : \(tokens) tokens (limite \(percent))",
          "Hoje: \(tokens) tokens (limite \(percent))")
    }

    var disableKeychain: String { t("자격증명 접근 끄기", "Disable credential access", "資格情報へのアクセスを無効化", "Desactivar acceso a credenciales") }
    var disableKeychainHint: String { t("켜면 Keychain 과 .credentials.json 을 아예 읽지 않습니다 — 공식 한도(%)만 숨겨지고 토큰·비용은 그대로", "When on, reads neither the Keychain nor .credentials.json — only official limits (%) are hidden; tokens/cost stay", "オンにすると Keychain も .credentials.json も読みません — 公式上限(%)のみ非表示、トークン・費用はそのまま", "Al activarlo, no lee ni el Keychain ni .credentials.json — solo se ocultan los límites oficiales (%), los tokens y el coste se mantienen") }


    var externalCredit: String { t("Claude Code 밖 사용도 성장에 반영", "Count non-Claude-Code use toward growth", "Claude Code 以外の利用も成長に反映", "Contar el uso fuera de Claude Code para el crecimiento") }
    var externalCreditHint: String { t("끔이 기본. Claude 웹·디자인·코워크는 로컬 기록을 남기지 않아 토큰 수를 알 수 없습니다 — 대신 로컬 토큰이 전혀 늘지 않은 구간의 세션(5시간) 한도 상승분만, 이 계정 자체의 보정 로그로 환산해 성장으로 반영합니다(대략치, 통계·상점 잔액에는 안 잡힘)", "Off by default. Claude Web, Design and Cowork leave no local record, so their token count is unknowable — instead, session (five-hour) limit movement during intervals where local tokens did not move at all is converted into growth, using a rate calibrated from this account's own history (approximate; never counted into stats or the shop wallet)", "既定でオフ。Claude Web・Design・Cowork はローカル記録を残さずトークン数が分かりません — 代わりに、ローカルのトークンが全く増えなかった区間のセッション(5時間)上限の上昇分だけを、このアカウント自身のキャリブレーションログから導いた換算率で成長に反映します（概算。統計やショップ残高には計上されません）", "Desactivado por defecto. Claude Web, Design y Cowork no dejan registro local, así que su cifra de tokens es desconocida — en su lugar, el movimiento del límite de sesión (cinco horas) en intervalos sin actividad local se convierte en crecimiento, con una tasa calibrada según el historial de esta cuenta (aproximado; nunca cuenta para estadísticas ni para el saldo de la tienda)") }
    /// 팝오버 헤더 표시줄. toggle off: 백분율 포인트만(정밀도 주장 없음). toggle on: 자기보정 추정 토큰수(넓은 오차 명시).
    func externalUsagePointsRow(_ points: String) -> String { t("Claude Code 밖 사용 +\(points)pt (미반영)", "+\(points) pts of non-Claude-Code use, unexplained", "Claude Code 以外の利用 +\(points)pt（未反映）", "+\(points) pts de uso fuera de Claude Code, sin reflejar") }
    func externalUsageEstimateRow(_ tokens: String) -> String { t("Claude Code 밖 사용 +~\(tokens) (추정, 오차 큼)", "+~\(tokens) est. from non-Claude-Code use (wide margin)", "Claude Code 以外の利用 +~\(tokens)（推定・誤差大）", "+~\(tokens) est. de uso fuera de Claude Code (margen amplio)") }

    var calibrationLogging: String { t("보정 로그 기록", "Record calibration log", "キャリブレーションログを記録", "Registrar log de calibración") }
    var calibrationLoggingHint: String { t("한도 %와 토큰 수를 같이 남겨, Claude Code 밖(웹·디자인·코워크) 사용량을 토큰으로 환산할 수 있는지 조사합니다. 화면에 이미 있는 값만 로컬 파일에 적고 계정 식별자는 남기지 않습니다", "Records limit % alongside token counts, to study whether non-Claude-Code usage (Web, Design, Cowork) can be converted into a token figure. Writes only values already on screen, to a local file, with no account identifier", "上限 % とトークン数を併せて記録し、Claude Code 以外（Web・Design・Cowork）の使用量をトークンに換算できるか調べます。画面に出ている値だけをローカルファイルに書き、アカウント識別子は残しません", "Registra el % de límite junto a los tokens, para estudiar si el uso fuera de Claude Code (Web, Design, Cowork) puede convertirse en una cifra de tokens. Solo escribe valores ya visibles, en un archivo local y sin identificador de cuenta") }

    // MARK: 대표 포켓몬 (메뉴바 고정)
    var representativeTitle: String { t("대표 포켓몬", "Representative Pokémon", "代表ポケモン", "Pokémon representativo", "Pokémon représentatif", "Pokémon representante") }
    var representativePin: String { t("메뉴바에 고정", "Pin to menu bar", "メニューバーに固定", "Fijar en la barra de menús", "Épingler à la barre de menus", "Fixar na barra de menus") }
    var representativeUnpin: String { t("고정 해제", "Unpin", "固定を解除", "Dejar de fijar", "Détacher", "Desafixar") }
    var representativeNone: String { t("고정 안 함 — 훈련 중인 포켓몬을 따라감", "Not pinned — follows the Pokémon you're training", "固定なし — 育成中のポケモンに追従", "Sin fijar — sigue al Pokémon que estás entrenando", "Non épinglé — suit le Pokémon que vous entraînez", "Sem fixar — segue o Pokémon que você está treinando") }
    func representativePinned(_ name: String) -> String {
        t("\(name) 고정 중", "\(name) pinned", "\(name) を固定中", "\(name) fijado", "\(name) épinglé", "\(name) fixado")
    }

    var shellResolution: String { t("셸로 도구 경로 찾기", "Find tool paths via your shell", "シェルでツールのパスを探す", "Buscar rutas de herramientas con tu shell") }
    var shellResolutionHint: String { t("끔이 기본. 켜면 `$SHELL -ilc` 로 로그인 셸을 띄워 PATH 를 읽습니다 — .zshrc 전체가 앱 안에서 실행돼요. Homebrew·mise·asdf·Volta·Bun·npm·~/.local/bin 은 켜지 않아도 찾습니다", "Off by default. When on, spawns `$SHELL -ilc` to read your PATH — your whole .zshrc runs inside the app. Homebrew, mise, asdf, Volta, Bun, npm and ~/.local/bin are found without it", "既定でオフ。オンにすると `$SHELL -ilc` でログインシェルを起動して PATH を読みます — .zshrc 全体がアプリ内で実行されます。Homebrew・mise・asdf・Volta・Bun・npm・~/.local/bin はオフでも見つかります", "Desactivado por defecto. Si se activa, lanza `$SHELL -ilc` para leer tu PATH — todo tu .zshrc se ejecuta dentro de la app. Homebrew, mise, asdf, Volta, Bun, npm y ~/.local/bin se encuentran sin esto") }
    var refreshLimitToken: String { t("한도 토큰 캐시 갱신", "Refresh limit token cache", "上限トークンキャッシュを更新", "Actualizar caché del token de límite", "Actualiser le cache du token de limite", "Atualizar cache do token de limite") }
    var onlyOnPress: String { t("누를 때만 Keychain 을 읽어요 — 자동 폴링은 안 읽어 팝업이 안 떠요. 토큰 만료 후 이 버튼으로 한도 갱신", "Reads Keychain only when pressed — auto-polling never does, so no pop-ups. Refresh limits here after the token expires", "押した時のみKeychainを読みます — 自動更新では読まずポップアップも出ません。トークン期限切れ後はこのボタンで上限を更新", "Solo lee Keychain al pulsar — el sondeo automático nunca lo hace, así que no aparecen avisos. Usa este botón para actualizar los límites tras la expiración del token", "Lit le Keychain uniquement sur appui — le polling automatique ne le fait jamais, donc pas de pop-up. Actualise les limites ici après l'expiration du token", "Só lê o Keychain quando você clica no botão — a atualização automática nunca lê, então não aparecem avisos. Use este botão para atualizar os limites depois que o token expirar") }
    var launchAtLogin: String { t("로그인 시 자동 시작", "Launch at login", "ログイン時に自動起動", "Iniciar al arrancar sesión", "Lancer à l'ouverture de session", "Abrir ao iniciar sessão") }
    var launchAtLoginApprovalHint: String {
        t("자동 시작을 켜려면 시스템 설정에서 PokeTokenBar를 허용하세요.",
          "Allow PokeTokenBar in System Settings to launch at login.",
          "ログイン時に起動するには、システム設定で PokeTokenBar を許可してください。",
          "Permite PokeTokenBar en Ajustes del Sistema para abrirlo al iniciar sesión.",
          "Autorisez PokeTokenBar dans Réglages Système pour l’ouvrir à la connexion.",
          "Permita o PokeTokenBar nos Ajustes do Sistema para abri-lo ao iniciar sessão.")
    }
    var bundledOnly: String { t(".app 번들로 설치된 경우에만 사용 가능 (scripts/build-app.sh)", "Available only when installed as an .app bundle (scripts/build-app.sh)", ".appバンドルでインストールした場合のみ利用可能 (scripts/build-app.sh)", "Disponible solo si se instaló como paquete .app (scripts/build-app.sh)", "Disponible uniquement si installé comme paquet .app (scripts/build-app.sh)", "Disponível apenas quando instalado como pacote .app (scripts/build-app.sh)") }
    var notificationsSection: String { t("알림", "Notifications", "通知", "Notificaciones", "Notifications", "Notificações") }
    var limitNotificationsLabel: String { t("한도 알림", "Limit alerts", "上限通知", "Alertas de límite", "Alertes de limite", "Alertas de limite") }
    var companionNotificationsLabel: String { t("Companion 이벤트 (부화·진화·졸업)", "Companion events (hatch / evolve / graduate)", "コンパニオンイベント（孵化・進化・卒業）", "Eventos del compañero (eclosión / evolución / graduación)", "Événements du compagnon (éclosion / évolution / diplôme)", "Eventos do companheiro (nascimento / evolução / formatura)") }
    var statusChecksLabel: String { t("프로바이더 상태 확인", "Provider status checks", "プロバイダー状態チェック", "Comprobación de estado de proveedores", "Vérification de l'état des fournisseurs", "Verificação de status dos provedores") }
    var statusChecksHint: String { t("Claude·OpenAI 장애를 팝오버에 표시 (알림 아님)", "Show Claude / OpenAI incidents in the popover (not a notification)", "Claude・OpenAIの障害をポップオーバーに表示（通知ではない）", "Muestra incidentes de Claude/OpenAI en el popover (no es una notificación)", "Affiche les incidents Claude / OpenAI dans le popover (pas une notification)", "Mostra incidentes do Claude/OpenAI no painel (não é uma notificação)") }
    var warning: String { t("경고", "Warning", "警告", "Aviso", "Avertissement", "Aviso") }
    var critical: String { t("임박", "Critical", "切迫", "Crítico", "Critique", "Crítico") }
    var aggregationNote: String { t("토큰 집계 기준: totalTokens (input + output + cache, 로컬 날짜)", "Token basis: totalTokens (input + output + cache, local date)", "集計基準: totalTokens (input + output + cache, ローカル日付)", "Base de cálculo: totalTokens (input + output + cache, fecha local)", "Base de calcul : totalTokens (input + output + cache, date locale)", "Base de cálculo: totalTokens (input + output + cache, data local)") }
    var trackedProvidersSectionTitle: String { t("추적할 프로바이더", "Tracked providers", "集計するプロバイダー", "Proveedores rastreados", "Fournisseurs suivis", "Provedores monitorados") }
    var trackedProvidersHint: String {
        t("끈 프로바이더는 로그를 읽지 않아요. 탭·합계·포켓몬 성장·한도에서 빠져요.",
          "Turned-off providers are not read. They are excluded from tabs, totals, Pokémon growth, and limits.",
          "オフにしたプロバイダーのログは読みません。タブ・合計・ポケモンの成長・上限から外れます。",
          "Los proveedores desactivados no se leen. Dejan de aparecer en pestañas, totales, crecimiento del Pokémon y límites.",
          "Les fournisseurs désactivés ne sont pas lus. Ils disparaissent des onglets, des totaux, de la croissance du Pokémon et des limites.",
          "Provedores desativados não são lidos. Eles saem das abas, dos totais, do crescimento do Pokémon e dos limites.")
    }
    var customScanProviderLabel: String { t("프로바이더", "Provider", "プロバイダー", "Proveedor", "Fournisseur", "Provedor") }
    var customScanRootsLabel: String { t("추가 스캔 폴더", "Additional scan folders", "追加スキャンフォルダ", "Carpetas de escaneo adicionales", "Dossiers d'analyse supplémentaires", "Pastas extras para escanear") }
    var customScanRootsHint: String {
        t("선택한 프로바이더의 로그가 기본 위치 밖에 있을 때만. 콤마·줄바꿈 구분, * 와일드카드. 다른 프로바이더 폴더를 넣지 마세요.",
          "Only for this provider's logs outside the built-in locations. Comma/newline separated, * wildcards. Do not point at another provider's folder.",
          "選択したプロバイダーのログが既定の場所にないときだけ。カンマ・改行区切り、*ワイルドカード。別プロバイダーのフォルダは指定しないでください。",
          "Solo para los registros de este proveedor fuera de las ubicaciones integradas. Separados por coma o salto de línea; comodines *. No indiques la carpeta de otro proveedor.",
          "Uniquement pour les journaux de ce fournisseur en dehors des emplacements intégrés. Séparés par des virgules ou des retours à la ligne ; caractères génériques *. N'indique pas le dossier d'un autre fournisseur.",
          "Só para os logs deste provedor fora dos locais padrão. Separados por vírgula ou quebra de linha; curingas *. Não aponte para a pasta de outro provedor.")
    }
    var customScanRootsPlaceholder: String { t("~/path/to/sessions", "~/path/to/sessions", "~/path/to/sessions", "~/path/to/sessions", "~/path/to/sessions", "~/path/to/sessions") }
    func customScanRootsMatches(_ n: Int) -> String {
        t("지금 \(n)개 추가 폴더를 스캔함", "Scans \(n) extra folder(s) now", "現在\(n)個の追加フォルダをスキャン", "Escanea \(n) carpeta(s) extra ahora", "Analyse \(n) dossier(s) supplémentaire(s) maintenant", "Escaneando \(n) pasta(s) extra agora")
    }
    var close: String { t("닫기", "Close", "閉じる", "Cerrar", "Fermer", "Fechar") }

    // MARK: 세이브 이전 (설정 → 백업 & 이전)
    var transferSectionTitle: String { t("백업 & 이전", "Backup & Transfer", "バックアップと移行", "Copia de seguridad y transferencia", "Sauvegarde et transfert", "Backup e transferência") }
    var exportSaveLabel: String { t("세이브 내보내기", "Export save", "セーブを書き出す", "Exportar partida", "Exporter la sauvegarde", "Exportar save") }
    var exportSaveHint: String {
        t("도감·누적 토큰·가방·현재 포켓몬을 파일 하나로 저장해요",
          "Saves your Pokédex, lifetime tokens, Bag, and current Pokémon as one file",
          "図鑑・累計トークン・バッグ・現在のポケモンを1つのファイルに保存します",
          "Guarda tu Pokédex, tokens acumulados, Bolsa y Pokémon actual en un solo archivo",
          "Enregistre ton Pokédex, tes tokens cumulés, ton Sac et ton Pokémon actuel dans un seul fichier",
          "Salva sua Pokédex, tokens acumulados, Bolsa e Pokémon atual em um único arquivo")
    }
    var exportSaveButton: String { t("내보내기…", "Export…", "書き出す…", "Exportar…", "Exporter…", "Exportar…") }
    var importSaveLabel: String { t("세이브 불러오기", "Import save", "セーブを読み込む", "Importar partida", "Importer une sauvegarde", "Importar save") }
    var importSaveHint: String {
        t("다른 Mac에서 내보낸 파일을 골라 이 Mac으로 이어서 키워요",
          "Pick a file exported from another Mac and continue here",
          "他のMacから書き出したファイルを選んでこのMacで続けます",
          "Elige un archivo exportado desde otro Mac y continúa aquí",
          "Choisis un fichier exporté depuis un autre Mac et continue ici",
          "Escolha um arquivo exportado de outro Mac e continue por aqui")
    }
    var importSaveButton: String { t("불러오기…", "Import…", "読み込む…", "Importar…", "Importer…", "Importar…") }
    var importConfirmTitle: String {
        t("이 Mac의 진행을 대체할까요?", "Replace this Mac's progress?", "このMacの進行を置き換えますか？", "¿Reemplazar el progreso de este Mac?", "Remplacer la progression de ce Mac ?", "Substituir o progresso deste Mac?")
    }
    /// 무엇이 사라지는지 수치로 적는다 — 일반적인 "정말 진행할까요?" 보다 판단에 실제로 쓸모 있다.
    /// 내보낸 시각·출처 기기를 함께 보여주는 이유: 도감 수가 같으면 3주 전 세이브도 문구가 똑같아,
    /// 오래된 파일을 되돌리는 상황을 사용자가 알아챌 단서가 없다.
    func importConfirmBody(incomingDex: Int, incomingTokens: String,
                           exportedAt: String, sourceDevice: String,
                           currentDex: Int, currentTokens: String) -> String {
        t("""
          불러올 세이브: 도감 \(incomingDex)마리 · 누적 \(incomingTokens)
          내보낸 시각: \(exportedAt) · \(sourceDevice)
          현재 이 Mac: 도감 \(currentDex)마리 · 누적 \(currentTokens)

          이 Mac의 현재 진행은 대체됩니다. 직전 상태는 상태 폴더에 백업으로 남습니다(최근 5개).
          """,
          """
          Incoming save: \(incomingDex) in Pokédex · \(incomingTokens) lifetime
          Exported: \(exportedAt) · \(sourceDevice)
          This Mac now: \(currentDex) in Pokédex · \(currentTokens) lifetime

          This Mac's current progress is replaced. The previous state is kept as a backup in the state folder (last 5).
          """,
          """
          読み込むセーブ: 図鑑 \(incomingDex)匹 · 累計 \(incomingTokens)
          書き出し日時: \(exportedAt) · \(sourceDevice)
          現在のこのMac: 図鑑 \(currentDex)匹 · 累計 \(currentTokens)

          このMacの現在の進行は置き換えられます。直前の状態は状態フォルダにバックアップとして残ります（最新5件）。
          """,
          """
          Partida a importar: Pokédex \(incomingDex) · \(incomingTokens) acumulados
          Exportada: \(exportedAt) · \(sourceDevice)
          Este Mac ahora: Pokédex \(currentDex) · \(currentTokens) acumulados

          El progreso actual de este Mac será reemplazado. El estado anterior se guarda como copia de seguridad en la carpeta de estado (últimas 5).
          """,
          """
          Sauvegarde à importer : Pokédex \(incomingDex) · \(incomingTokens) cumulés
          Exportée : \(exportedAt) · \(sourceDevice)
          Ce Mac actuellement : Pokédex \(currentDex) · \(currentTokens) cumulés

          La progression actuelle de ce Mac sera remplacée. L'état précédent est conservé en sauvegarde dans le dossier d'état (5 derniers).
          """,
          """
          Save a ser importado: Pokédex \(incomingDex) · \(incomingTokens) acumulados
          Exportado: \(exportedAt) · \(sourceDevice)
          Este Mac agora: Pokédex \(currentDex) · \(currentTokens) acumulados

          O progresso atual deste Mac será substituído. O estado anterior fica guardado como backup na pasta de estado (últimos 5).
          """)
    }
    var importConfirmReplace: String { t("대체", "Replace", "置き換える", "Reemplazar", "Remplacer", "Substituir") }
    func importSaveDone(dex: Int, tokens: String) -> String {
        t("불러왔어요 — 도감 \(dex)마리 · 누적 \(tokens)",
          "Imported — \(dex) in Pokédex · \(tokens) lifetime",
          "読み込みました — 図鑑 \(dex)匹 · 累計 \(tokens)",
          "Importado — Pokédex \(dex) · \(tokens) acumulados",
          "Importé — Pokédex \(dex) · \(tokens) cumulés",
          "Importado — Pokédex \(dex) · \(tokens) acumulados")
    }

    // MARK: 스냅샷 백업 (설정 → 자동 백업)
    var snapshotsSectionTitle: String {
        t("자동 백업 (스냅샷)",
          "Automatic Backups (Snapshots)",
          "自動バックアップ（スナップショット）",
          "Copias automáticas (Instantáneas)",
          "Sauvegardes automatiques (Instantanés)",
          "Backups automáticos (Instantâneos)")
    }
    var createSnapshotButton: String {
        t("스냅샷 만들기",
          "Create snapshot",
          "スナップショットを作成",
          "Crear instantánea",
          "Créer un instantané",
          "Criar instantâneo")
    }
    func snapshotHistoryState(expanded: Bool) -> String {
        expanded
            ? t("펼쳐짐", "Expanded", "展開", "Expandido", "Développé", "Expandido")
            : t("접힘", "Collapsed", "折りたたみ", "Contraído", "Réduit", "Recolhido")
    }
    var createSnapshotHint: String {
        t("진행 상태의 로컬 복원 지점을 즉시 저장해요 (최근 10개 보존)",
          "Saves an instant local restore point of your progress (keeps up to 10)",
          "現在の進行状況の復元ポイントを即座に保存します（最新10件を保持）",
          "Guarda un punto de restauración local de tu progreso (mantiene hasta 10)",
          "Enregistre un point de restauration local de ta progression (jusqu'à 10 conservés)",
          "Salva um ponto de restauração local do seu progresso (mantém até 10)")
    }
    var snapshotCreatedToast: String {
        t("스냅샷이 생성되었습니다",
          "Snapshot created",
          "スナップショットを作成しました",
          "Instantánea creada",
          "Instantané créé",
          "Instantâneo criado")
    }
    var restoreSnapshotButton: String {
        t("복원",
          "Restore",
          "復元",
          "Restaurar",
          "Restaurer",
          "Restaurar")
    }
    var restoreConfirmTitle: String {
        t("이 스냅샷으로 복원할까요?",
          "Restore this snapshot?",
          "このスナップショットに復元しますか？",
          "¿Restaurar esta instantánea?",
          "Restaurer cet instantané ?",
          "Restaurar este instantâneo?")
    }
    func restoreConfirmBody(snapshotDate: String, snapshotDex: Int, snapshotTokens: String,
                            currentDex: Int, currentTokens: String) -> String {
        t("""
          복원할 스냅샷: 도감 \(snapshotDex)마리 · 누적 \(snapshotTokens)
          저장 시각: \(snapshotDate)
          현재 상태: 도감 \(currentDex)마리 · 누적 \(currentTokens)

          현재 상태는 새 스냅샷으로 자동 백업된 뒤 복원됩니다.
          """,
          """
          Target snapshot: \(snapshotDex) in Pokédex · \(snapshotTokens) lifetime
          Created: \(snapshotDate)
          Current state: \(currentDex) in Pokédex · \(currentTokens) lifetime

          Your current state will be backed up as a new snapshot before restoring.
          """,
          """
          復元するスナップショット: 図鑑 \(snapshotDex)匹 · 累計 \(snapshotTokens)
          作成日時: \(snapshotDate)
          現在の状態: 図鑑 \(currentDex)匹 · 累計 \(currentTokens)

          現在の状態は復元前に新しいスナップショットとしてバックアップされます。
          """,
          """
          Instantánea a restaurar: Pokédex \(snapshotDex) · \(snapshotTokens) acumulados
          Creada: \(snapshotDate)
          Estado actual: Pokédex \(currentDex) · \(currentTokens) acumulados

          Tu estado actual se guardará como una nueva instantánea antes de restaurar.
          """,
          """
          Instantané à restaurer : Pokédex \(snapshotDex) · \(snapshotTokens) cumulés
          Créé le : \(snapshotDate)
          État actuel : Pokédex \(currentDex) · \(currentTokens) cumulés

          Ton état actuel sera sauvegardé dans un nouvel instantané avant la restauration.
          """,
          """
          Instantâneo a restaurar: Pokédex \(snapshotDex) · \(snapshotTokens) acumulados
          Criado: \(snapshotDate)
          Estado atual: Pokédex \(currentDex) · \(currentTokens) acumulados

          Seu estado atual será salvo como um novo instantâneo antes de restaurar.
          """)
    }
    func restoreDoneMessage(dex: Int, tokens: String) -> String {
        t("복원되었습니다 — 도감 \(dex)마리 · 누적 \(tokens)",
          "Restored — \(dex) in Pokédex · \(tokens) lifetime",
          "復元しました — 図鑑 \(dex)匹 · 累計 \(tokens)",
          "Restaurado — Pokédex \(dex) · \(tokens) acumulados",
          "Restauré — Pokédex \(dex) · \(tokens) cumulés",
          "Restaurado — Pokédex \(dex) · \(tokens) acumulados")
    }
    var noSnapshotsYet: String {
        t("아직 저장된 스냅샷이 없습니다",
          "No snapshots saved yet",
          "保存されたスナップショットはまだありません",
          "Aún no hay instantáneas guardadas",
          "Aucun instantané enregistré pour l'instant",
          "Nenhum instantâneo salvo ainda")
    }
    func snapshotDexAndTokens(dex: Int, tokens: String) -> String {
        t("도감 \(dex)마리 · 누적 \(tokens)",
          "Pokédex \(dex) · \(tokens) lifetime",
          "図鑑 \(dex)匹 · 累計 \(tokens)",
          "Pokédex \(dex) · \(tokens) acumulados",
          "Pokédex \(dex) · \(tokens) cumulés",
          "Pokédex \(dex) · \(tokens) acumulados")
    }
    var importErrorNotSaveFile: String {
        t("PokeTokenBar 세이브 파일이 아니에요.",
          "That isn't a PokeTokenBar save file.",
          "PokeTokenBar のセーブファイルではありません。",
          "Ese no es un archivo de partida de PokeTokenBar.",
          "Ce n'est pas un fichier de sauvegarde PokeTokenBar.",
          "Esse não é um arquivo de save do PokeTokenBar.")
    }
    var importErrorNewerSchema: String {
        t("더 새로운 버전에서 만든 세이브예요 — 앱을 업데이트한 뒤 다시 시도해 주세요.",
          "This save was made by a newer version — update the app and try again.",
          "より新しいバージョンで作成されたセーブです — アプリを更新してから再試行してください。",
          "Esta partida se creó con una versión más reciente — actualiza la app e inténtalo de nuevo.",
          "Cette sauvegarde a été créée par une version plus récente — mets l'app à jour et réessaie.",
          "Esse save foi criado por uma versão mais recente — atualize o app e tente de novo.")
    }
    /// 불러오기 실패 사유 → 사용자 문구. 뷰가 아니라 여기 두는 이유는 이 매핑이 테스트 가능해야 하기
    /// 때문이다 — 매핑이 어긋나면 `SaveTransferError` 는 LocalizedError 가 아니라서 "The operation
    /// couldn't be completed…" 같은 원문이 그대로 노출된다(조용한 품질 저하).
    func importErrorMessage(_ error: Error) -> String {
        switch error {
        case SaveTransferError.notASaveFile:  return importErrorNotSaveFile
        case SaveTransferError.newerSchema:   return importErrorNewerSchema
        case SaveTransferError.fileTooLarge:  return importErrorTooLarge
        case SaveTransferError.backupFailed:  return importErrorBackupFailed
        default: return error.localizedDescription
        }
    }
    var importErrorTooLarge: String {
        t("세이브 파일이라기엔 너무 커요 — 다른 파일을 고른 것 같아요.",
          "That file is too large to be a save — it looks like the wrong file.",
          "セーブファイルにしては大きすぎます — 別のファイルを選んだようです。",
          "Ese archivo es demasiado grande para ser una partida — parece que elegiste el archivo equivocado.",
          "Ce fichier est trop volumineux pour être une sauvegarde — ce n'est sans doute pas le bon fichier.",
          "Esse arquivo é grande demais para ser um save — parece que você escolheu o arquivo errado.")
    }
    /// 백업을 못 남기면 불러오기를 중단한다 — 되돌릴 수단 없이 진행을 대체하지 않기 위해서다.
    var importErrorBackupFailed: String {
        t("현재 상태를 백업하지 못해 불러오기를 중단했어요 — 진행은 그대로예요. 디스크 여유 공간을 확인해 주세요.",
          "Import stopped because the current state couldn't be backed up — your progress is untouched. Check free disk space.",
          "現在の状態をバックアップできなかったため読み込みを中止しました — 進行はそのままです。ディスクの空き容量を確認してください。",
          "Se detuvo la importación porque no se pudo hacer una copia de seguridad del estado actual — tu progreso no se ha tocado. Comprueba el espacio libre en disco.")
    }

    // MARK: 온라인 (설정 → Online) — 트레이딩/배틀용 자체 호스팅 서버 연결(옵트인)
    var onlineSectionTitle: String { t("온라인", "Online", "オンライン", "En línea") }
    var onlineServerURLLabel: String { t("서버 URL", "Server URL", "サーバーURL", "URL del servidor") }
    var onlineServerURLPlaceholder: String { t("example.com", "example.com", "example.com", "example.com") }
    var onlineDisplayNameLabel: String { t("표시 이름", "Display name", "表示名", "Nombre visible") }
    var onlineTestConnectionButton: String { t("연결 테스트", "Test Connection", "接続テスト", "Probar conexión") }
    var onlineConnectionSuccess: String { t("연결됨", "Connected", "接続済み", "Conectado") }
    func onlineConnectionFailure(_ message: String) -> String {
        t("연결 실패: \(message)", "Couldn't connect: \(message)", "接続に失敗しました: \(message)", "No se pudo conectar: \(message)")
    }

    // MARK: 문제점 알리기 (설정 → 메일 리포트)
    var reportProblem: String { t("문제점 알리기", "Report a problem", "問題を報告", "Reportar un problema", "Signaler un problème", "Relatar um problema") }
    var showLogFile: String { t("로그 파일 보기", "Show log file", "ログファイルを表示", "Mostrar archivo de registro", "Afficher le fichier journal", "Mostrar arquivo de log") }
    var reportAttachHint: String {
        t("메일에 로그 파일을 첨부해 주시면 원인 파악에 큰 도움이 돼요.",
          "Attaching the log file to the email helps a lot with diagnosis.",
          "メールにログファイルを添付していただくと原因の特定に役立ちます。",
          "Adjuntar el archivo de registro al correo ayuda mucho a diagnosticar el problema.",
          "Joindre le fichier journal au mail aide beaucoup au diagnostic.",
          "Anexar o arquivo de log ao e-mail ajuda muito no diagnóstico.")
    }
    func reportMailFallback(_ address: String) -> String {
        t("메일 앱을 열 수 없어요. \(address) 로 직접 보내주세요.",
          "Couldn't open a mail app. Please email \(address) directly.",
          "メールアプリを開けません。\(address) 宛に直接お送りください。",
          "No se pudo abrir una app de correo. Escribe directamente a \(address).",
          "Impossible d'ouvrir une app de messagerie. Écris directement à \(address).",
          "Não foi possível abrir um app de e-mail. Escreva diretamente para \(address).")
    }
    func reportMailSubject(_ version: String) -> String {
        t("[PokeTokenBar] 문제 리포트 (v\(version))",
          "[PokeTokenBar] Problem report (v\(version))",
          "[PokeTokenBar] 問題レポート (v\(version))",
          "[PokeTokenBar] Reporte de problema (v\(version))",
          "[PokeTokenBar] Rapport de problème (v\(version))",
          "[PokeTokenBar] Relato de problema (v\(version))")
    }
    func reportMailBody(version: String, os: String) -> String {
        t("""
        문제 내용:
        (겪으신 문제를 적어주세요 — 언제, 어떤 화면에서, 어떻게 되었는지)


        ---
        앱 버전: v\(version)
        macOS: \(os)
        로그 파일(첨부 권장): ~/Library/Logs/PokeTokenBar.log
        """,
        """
        What happened:
        (Describe the problem — when, on which screen, and what you saw)


        ---
        App version: v\(version)
        macOS: \(os)
        Log file (please attach): ~/Library/Logs/PokeTokenBar.log
        """,
        """
        問題の内容:
        （いつ・どの画面で・どうなったかをご記入ください）


        ---
        アプリのバージョン: v\(version)
        macOS: \(os)
        ログファイル（添付推奨）: ~/Library/Logs/PokeTokenBar.log
        """,
        """
        Descripción del problema:
        (Describe lo que ocurrió — cuándo, en qué pantalla y qué viste)


        ---
        Versión de la app: v\(version)
        macOS: \(os)
        Archivo de registro (se recomienda adjuntar): ~/Library/Logs/PokeTokenBar.log
        """,
        """
        Ce qui s'est passé :
        (Décris le problème — quand, sur quel écran, et ce que tu as vu)


        ---
        Version de l'app : v\(version)
        macOS: \(os)
        Fichier journal (à joindre de préférence) : ~/Library/Logs/PokeTokenBar.log
        """,
        """
        Descrição do problema:
        (Descreva o que aconteceu — quando, em qual tela e o que você viu)


        ---
        Versão do app: v\(version)
        macOS: \(os)
        Arquivo de log (anexe, por favor): ~/Library/Logs/PokeTokenBar.log
        """)
    }

    /// 새로고침 간격 라벨 (초 단위 값 → 표시). 0 = 수동.
    func intervalLabel(_ seconds: TimeInterval) -> String {
        if seconds == 0 { return t("수동", "Manual", "手動", "Manual", "Manuel", "Manual") }
        let m = Int(seconds / 60)
        return t("\(m)분", "\(m) min", "\(m)分", "\(m) min", "\(m) min", "\(m) min")
    }

    // MARK: 컴패니언
    var finalForm: String { t("최종 진화체", "Final form", "最終進化", "Forma final", "Forme finale", "Forma final") }
    func stage(_ i: Int, _ k: Int) -> String { t("진화 단계 \(i) / \(k)", "Stage \(i) / \(k)", "進化段階 \(i) / \(k)", "Etapa \(i) / \(k)", "Stade \(i) / \(k)", "Estágio \(i) / \(k)") }
    var unknownNextEvolution: String { t("알 수 없는 다음 진화", "Unknown next evolution", "次の進化先は不明", "Próxima evolución desconocida", "Prochaine évolution inconnue", "Próxima evolução desconhecida") }
    var eggIncubating: String { t("🥚 부화 준비 중", "🥚 Incubating", "🥚 孵化の準備中", "🥚 Incubando", "🥚 En incubation", "🥚 Incubando") }
    func eggToHatch(_ amount: String) -> String { t("부화까지 \(amount)", "\(amount) to hatch", "孵化まで \(amount)", "\(amount) para eclosionar", "\(amount) avant l'éclosion", "\(amount) para chocar") }
    func toNextEvolution(_ amount: String) -> String { t("다음 진화까지 \(amount)", "\(amount) to next evolution", "次の進化まで \(amount)", "\(amount) para la siguiente evolución", "\(amount) avant la prochaine évolution", "\(amount) para a próxima evolução") }
    func toGraduation(_ amount: String) -> String { t("졸업까지 \(amount)", "\(amount) to graduation", "卒業まで \(amount)", "\(amount) para graduarse", "\(amount) avant le diplôme", "\(amount) para se formar") }
    func graduated(_ name: String) -> String {
        t("\(name) 졸업 → 도감에 보존. 새 Token Egg가 도착했어요!",
          "\(name) graduated → saved to the dex. A new Token Egg has arrived!",
          "\(name) 卒業 → 図鑑に保存。新しいToken Eggが届きました！",
          "\(name) se graduó → guardado en la Pokédex. ¡Ha llegado un nuevo Token Egg!",
          "\(name) a été diplômé → conservé dans le Pokédex. Un nouveau Token Egg est arrivé !",
          "\(name) se formou → guardado na Pokédex. Chegou um novo Token Egg!")
    }
    var dexEmptyTitle: String { t("아직 잡은 포켓몬이 없어요!", "No Pokémon caught yet!", "まだ捕まえたポケモンがいません！", "¡Todavía no has capturado ningún Pokémon!", "Aucun Pokémon capturé pour l'instant !", "Você ainda não capturou nenhum Pokémon!") }
    var dexEmptyHint: String { t("토큰을 써서 첫 포켓몬을 부화시켜 보세요.", "Spend tokens to hatch your first Pokémon.", "トークンを使って最初のポケモンを孵化させましょう。", "Usa tokens para eclosionar tu primer Pokémon.", "Dépense des tokens pour faire éclore ton premier Pokémon.", "Use tokens para chocar seu primeiro Pokémon.") }

    // MARK: 도감 요약 헤더
    var openInPokedex: String { t("도감에서 보기", "Open in Pokédex", "図鑑で見る", "Ver en la Pokédex", "Voir dans le Pokédex", "Ver na Pokédex") }
    /// The usual look of Castform, Rotom, Kyurem and Genesect, which have no official form name.
    var normalForm: String { t("일반 폼", "Normal Form", "ノーマルフォルム", "Forma normal", "Forme normale", "Forma normal") }
    func formsCollected(_ count: Int, of total: Int) -> String {
        t("폼 \(count)/\(total)", "Forms \(count)/\(total)", "フォルム \(count)/\(total)",
          "Formas \(count)/\(total)", "Formes \(count)/\(total)", "Formas \(count)/\(total)")
    }
    /// Stats, types and moves come from the species' default form; only the look changes.
    var defaultFormDataNote: String {
        t("정보는 기본 폼 기준", "Data uses the default form", "データは基本フォルムに基づきます",
          "Datos de la forma predeterminada", "Données de la forme par défaut", "Dados da forma padrão")
    }
    var chooseForm: String { t("폼 선택", "Choose form", "フォルムを選択", "Elegir forma", "Choisir une forme", "Escolher forma") }
    var dexTitle: String { t("도감", "Pokédex", "図鑑", "Pokédex", "Pokédex", "Pokédex") }
    func dexTotal(_ n: Int) -> String { t("총 \(n)마리", "\(n) total", "全\(n)匹", "\(n) en total", "\(n) au total", "\(n) no total") }
    /// 포획 로그 = 개체 단위 기록(같은 라인 중복이 정상). 도감 = 종 단위 집계.
    var catchLogTitle: String { t("포획 로그", "Catch log", "捕獲ログ", "Registro de capturas", "Journal de captures", "Registro de capturas") }
    /// 도감 총계는 개체가 아니라 종 수 — 로그의 dexTotal("총 N마리")과 단위가 다르다.
    var pcTitle: String { t("PC", "PC", "PC", "PC") }
    func pcLevel(_ n: Int) -> String { t("Lv.\(n)", "Lv.\(n)", "Lv.\(n)", "Nv.\(n)") }
    var pcSetTraining: String { t("훈련 대상으로 설정", "Set as training", "育成対象に設定", "Poner en entrenamiento") }

    // MARK: 체육관 배지 (GymBadge) — 트레이너·지역 이름은 원작 고유명사라 번역하지 않는다(L 을
    // 거치지 않고 GymBadge.info 의 영어 문자열을 그대로 쓴다) — fr/pt 처럼, 검증 안 된 번역을
    // 검증된 번역과 똑같은 얼굴로 내놓지 않기 위해서다.
    var gymBadgesTitle: String { t("배지", "Badges", "バッジ", "Medallas", "Badges", "Insígnias") }
    func gymBadgesTotal(_ earned: Int, _ total: Int) -> String {
        t("\(earned)/\(total)개 획득", "\(earned)/\(total) earned", "\(earned)/\(total)個獲得",
          "\(earned)/\(total) obtenidas", "\(earned)/\(total) obtenus", "\(earned)/\(total) obtidas")
    }
    var gymBadgeLocked: String { t("미획득", "locked", "未獲得", "bloqueada", "verrouillé", "bloqueada") }
    var gymBadgeEarnedStatus: String { t("획득함", "Earned", "獲得済み", "Obtenida", "Obtenu", "Obtida") }
    var gymBadgeEarnedBannerTitle: String { t("배지 획득!", "Badge earned!", "バッジ獲得！", "¡Medalla obtenida!", "Badge obtenu !", "Insígnia obtida!") }
    var gymBadgeHowToUnlock: String { t("획득 방법", "How to unlock", "獲得方法", "Cómo desbloquear", "Comment débloquer", "Como desbloquear") }
    var gymBadgeGroupGyms: String { t("체육관 배지", "Gym Badges", "ジムバッジ", "Medallas de gimnasio", "Badges d'arène", "Insígnias de ginásio") }
    var gymBadgeGroupEliteFour: String { t("사천왕", "Elite Four", "四天王", "Alto Mando", "Conseil 4", "Elite Four") }
    var battlePlayAsLeader: String { t("체육관 관장으로 플레이", "Play as a gym leader", "ジムリーダーとして戦う", "Jugar como líder de gimnasio") }
    var battlePlayAsHint: String { t("배지를 탭하면 그 관장의 팀으로 채워져요", "Tap a badge to fill your team as that trainer", "バッジをタップするとそのトレーナーのチームになります", "Toca una medalla para formar el equipo de ese entrenador") }
    var battlePlayAsNone: String { t("아직 관장 팀을 꾸릴 수 없어요", "No gym leader teams in your party yet", "まだジムリーダーのチームを組めません", "Aún no puedes formar un equipo de líder") }
    var battleSearchPlaceholder: String { t("이름 또는 타입으로 검색", "Search by name or type", "名前またはタイプで検索", "Buscar por nombre o tipo") }
    var battleStakesTitle: String { t("걸린 배지", "Badges at stake", "懸かっているバッジ", "Medallas en juego") }
    var battleStakesHint: String { t("이 팀을 이긴 상대가 얻는 배지예요", "An opponent who beats this team earns these", "このチームに勝った相手が獲得します", "Quien venza a este equipo las gana") }
    var battleStakesNone: String { t("이 팀은 배지를 내주지 않아요", "This team gives away no badges", "このチームはバッジを渡しません", "Este equipo no entrega medallas") }
    func battleStakeType(_ type: String, _ minRosterSize: Int) -> String {
        t("전원 \(type) · \(minRosterSize)마리 이상", "All \(type) · \(minRosterSize)+", "全員\(type)・\(minRosterSize)匹以上", "Todo \(type) · \(minRosterSize)+")
    }
    func battleStakeSignature(_ names: String) -> String { t("\(names) 포함", "Has \(names)", "\(names)を含む", "Incluye \(names)") }
    func battleNearMiss(_ missing: Int, _ type: String, _ trainer: String) -> String {
        t("\(type) \(missing)마리를 더 넣으면 \(trainer)의 배지도 걸려요",
          "\(missing) more \(type) to also give away \(trainer)'s badge",
          "\(type)をあと\(missing)匹入れると\(trainer)のバッジも懸かります",
          "\(missing) más de tipo \(type) y también entregas la medalla de \(trainer)")
    }
    var gymBadgeGroupChampion: String { t("챔피언", "Champion", "チャンピオン", "Campeón", "Champion", "Campeão") }
    /// type 은 이미 번역된 typeName(_:) 결과를 그대로 받는다 — 트레이너/지역 고유명사와 달리
    /// "타입" 자체는 원작 고유명사가 아니라 일반 UI 어휘라 번역한다.
    func gymBadgeUnlockHintType(_ type: String, _ minRosterSize: Int) -> String {
        t("상대가 공개한 로스터 전원(\(minRosterSize)마리 이상)이 \(type) 타입이면, 그 배틀에서 승리할 때 획득합니다.",
          "Win a battle where every mon in your opponent's revealed roster (\(minRosterSize)+ mons) is \(type)-type.",
          "相手が公開したロスター全員（\(minRosterSize)匹以上）が\(type)タイプなら、そのバトルに勝利した時に獲得します。",
          "Gana una batalla en la que todo el equipo revelado de tu rival (\(minRosterSize)+ Pokémon) sea de tipo \(type).")
    }
    /// names 는 트레이너 고유명사(포켓몬 종명)라 번역하지 않고 그대로 끼워 넣는다 — gymBadgesTitle
    /// 주석과 같은 이유.
    func gymBadgeUnlockHintSignature(_ names: String) -> String {
        t("상대 로스터에 \(names) 중 하나라도 있으면, 그 배틀에서 승리할 때 획득합니다.",
          "Win a battle where your opponent's roster includes one of: \(names).",
          "相手のロスターに\(names)のいずれかが含まれていれば、そのバトルに勝利した時に獲得します。",
          "Gana una batalla en la que el equipo de tu rival incluya uno de estos: \(names).")
    }

    // MARK: 스탯
    var pcStatsTitle: String { t("능력치", "Stats", "ステータス", "Estadísticas") }
    var statHP: String { t("HP", "HP", "HP", "PS") }
    var statAttack: String { t("공격", "Atk", "こうげき", "Ataq") }
    var statDefense: String { t("방어", "Def", "ぼうぎょ", "Def") }
    var statSpecialAttack: String { t("특공", "SpA", "とくこう", "AtEsp") }
    var statSpecialDefense: String { t("특방", "SpD", "とくぼう", "DefEsp") }
    var statSpeed: String { t("스피드", "Spe", "すばやさ", "Vel") }
    /// Battle-only stat-stage moves (Sand Attack, Double Team…) can target these two — not part of
    /// the base six shown on the stats screen, so they weren't needed until the battle boost/unboost
    /// effect chips did.
    var statAccuracy: String { t("명중률", "Acc", "命中率", "Prec") }
    var statEvasion: String { t("회피율", "Eva", "回避率", "Eva") }
    /// 타입 표시명 — 본가 공식 번역(PokéAPI /type/{name} names 기준).
    func typeName(_ type: PokemonType) -> String {
        switch type {
        case .normal:   return t("노말", "Normal", "ノーマル", "Normal")
        case .fire:     return t("불꽃", "Fire", "ほのお", "Fuego")
        case .water:    return t("물", "Water", "みず", "Agua")
        case .electric: return t("전기", "Electric", "でんき", "Eléctrico")
        case .grass:    return t("풀", "Grass", "くさ", "Planta")
        case .ice:      return t("얼음", "Ice", "こおり", "Hielo")
        case .fighting: return t("격투", "Fighting", "かくとう", "Lucha")
        case .poison:   return t("독", "Poison", "どく", "Veneno")
        case .ground:   return t("땅", "Ground", "じめん", "Tierra")
        case .flying:   return t("비행", "Flying", "ひこう", "Volador")
        case .psychic:  return t("에스퍼", "Psychic", "エスパー", "Psíquico")
        case .bug:      return t("벌레", "Bug", "むし", "Bicho")
        case .rock:     return t("바위", "Rock", "いわ", "Roca")
        case .ghost:    return t("고스트", "Ghost", "ゴースト", "Fantasma")
        case .dragon:   return t("드래곤", "Dragon", "ドラゴン", "Dragón")
        case .dark:     return t("악", "Dark", "あく", "Siniestro")
        case .steel:    return t("강철", "Steel", "はがね", "Acero")
        case .fairy:    return t("페어리", "Fairy", "フェアリー", "Hada")
        }
    }
    var pcVitaminsTitle: String { t("비타민 먹이기", "Feed a vitamin", "栄養ドリンクを与える", "Dar una vitamina") }
    var pcIvEvTitle: String { t("개체값 · 노력치", "IVs & EVs", "個体値・努力値", "IVs y EVs") }
    var ivLabel: String { t("개체값", "IV", "個体値", "IV") }
    var evLabel: String { t("노력치", "EV", "努力値", "EV") }
    var pcHyperTrainTitle: String { t("하이퍼트레이닝", "Hyper Training", "ハイパートレーニング", "Hiperentrenamiento") }
    var hyperTrainPickStat: String { t("올릴 스탯을 골라주세요", "Pick a stat to train", "きたえるステータスを選んでください", "Elige una estadística para entrenar") }
    /// `progress`/`total` are already-formatted token counts (TokenFormatter.compact) — e.g. "12.5M / 50M".
    func hyperTrainProgressLabel(_ progress: String, _ total: String) -> String {
        t("\(progress) / \(total) 토큰", "\(progress) / \(total) tokens", "\(progress) / \(total) トークン", "\(progress) / \(total) tokens")
    }
    /// Shown on the bottlecap button/picker before starting, so the cost is known up front, not only
    /// discovered mid-grind.
    func hyperTrainCostLabel(_ total: String) -> String {
        t("\(total) 토큰 필요", "Costs \(total) tokens", "\(total) トークン必要", "Cuesta \(total) tokens")
    }
    var hyperTrainAllDone: String { t("모든 스탯이 이미 최댓값이에요", "Every stat is already maxed", "すべてのステータスがすでに最大です", "Todas las estadísticas ya están al máximo") }

    // MARK: Moves (PC detail screen — known moves + level-up/TM learning)
    var pcMovesTitle: String { t("기술", "Moves", "わざ", "Movimientos") }
    var moveEmptySlot: String { t("— (미습득)", "— (none)", "— (未習得)", "— (ninguno)") }
    var moveLearnableTitle: String { t("배울 수 있는 기술 (레벨업)", "Moves you can learn (level-up)", "覚えられるわざ（レベルアップ）", "Movimientos que puedes aprender (nivel)") }
    func moveLearnAtLevel(_ level: Int) -> String {
        t("Lv.\(level)에 배움", "Learned at Lv.\(level)", "Lv.\(level)で覚える", "Se aprende en Nv.\(level)")
    }
    var moveLearnButton: String { t("배우기", "Learn", "覚える", "Aprender") }
    var moveTeachTMTitle: String { t("TM 가르치기", "Teach a TM", "わざマシンを教える", "Enseñar una MT") }
    var moveTeachButton: String { t("가르치기", "Teach", "教える", "Enseñar") }
    var moveNoTMsOwned: String { t("가르칠 수 있는 TM이 없어요", "No teachable TMs owned", "教えられるわざマシンがありません", "No tienes ninguna MT que pueda enseñar") }
    var moveNoneLearnableNow: String { t("지금 배울 수 있는 기술이 없어요", "No moves to learn right now", "今覚えられるわざがありません", "No hay movimientos que aprender ahora") }
    var moveFullPickSlot: String { t("이미 4개를 알아요 — 바꿀 기술을 골라주세요", "Already knows 4 — pick a move to replace", "すでに4つ覚えています。入れ替えるわざを選んでください", "Ya conoce 4 — elige cuál reemplazar") }
    /// Labels the incoming move at the top of the slot picker — without this, once the picker
    /// replaces the learn/teach row, nothing on screen still names which move was chosen.
    var moveLearningLabel: String { t("배우는 중", "Learning", "覚えるわざ", "Aprendiendo") }
    var movePowerLabel: String { t("위력", "Power", "威力", "Potencia") }
    var moveAccuracyLabel: String { t("명중률", "Accuracy", "命中率", "Precisión") }
    var movePPLabel: String { t("PP", "PP", "PP", "PP") }
    func moveDamageClassName(_ c: MoveDamageClass) -> String {
        switch c {
        case .physical: return t("물리", "Physical", "物理", "Físico")
        case .special:  return t("특수", "Special", "特殊", "Especial")
        case .status:   return t("변화", "Status", "変化", "Estado")
        }
    }
    var moveNoPower: String { t("—", "—", "—", "—") }

    // MARK: TM shop
    var shopGroupTMs: String { t("TM", "TMs", "わざマシン", "MTs") }
    var shopGroupTMsHint: String { t("기술머신으로 새 기술을 가르쳐요", "Teach new moves with TMs", "わざマシンで新しいわざを教えます", "Enseña movimientos nuevos con MTs") }
    var tmCatalogTitle: String { t("TM 목록", "TM Catalog", "わざマシン一覧", "Catálogo de MTs") }
    func tmOwnedCount(_ n: Int) -> String { t("보유 ×\(n)", "Owned ×\(n)", "所持 ×\(n)", "×\(n) en posesión") }
    var tmCompatibleTitle: String { t("배울 수 있는 내 포켓몬", "Your Pokémon that can learn this", "覚えられる手持ちのポケモン", "Tus Pokémon que pueden aprenderlo") }
    var tmNoCompatiblePC: String { t("PC에 배울 수 있는 포켓몬이 없어요", "None of your Pokémon can learn this", "PCに覚えられるポケモンがいません", "Ninguno de tus Pokémon puede aprenderlo") }

    // MARK: 거래
    var tradeTitle: String { t("거래", "Trade", "交換", "Intercambio") }
    var tradePickOffer: String { t("제안할 포켓몬과 토큰을 골라주세요", "Pick what to offer — Pokémon and/or tokens", "提案するポケモンとトークンを選んでください", "Elige qué ofrecer: Pokémon y/o tokens") }
    var tradeNoBenchedMons: String { t("PC에 훈련 중이 아닌 포켓몬이 없어요.\n먼저 훈련 대상을 바꾸거나 새 알을 부화시켜 보세요.", "You don't have any benched Pokémon to offer.\nSwitch your training focus or hatch a new egg first.", "PCに育成中でないポケモンがいません。\nまず育成対象を切り替えるか、新しい卵を孵化させてください。", "No tienes ningún Pokémon en el banco para ofrecer.\nCambia tu Pokémon en entrenamiento o eclosiona un huevo primero.") }
    var tradeCreateButton: String { t("거래 시작", "Start trade", "交換を開始", "Iniciar intercambio") }
    var tradeWaitingForJoin: String { t("친구가 링크를 열기를 기다리는 중…", "Waiting for a friend to open the link…", "友達がリンクを開くのを待っています…", "Esperando a que un amigo abra el enlace…") }
    /// Browse leads on the chooser screen now (see tradeBrowseSubtitle) — this session already shows
    /// up there (`GET /trades/open`) the instant it's created, same "link is the backup path" note
    /// battleWaitingHelpText carries for battles.
    var tradeWaitingHelpText: String {
        t("참가하고 싶은 사람은 열린 거래 찾아보기에서도 이 거래를 바로 볼 수 있어요.",
          "Anyone looking to join can also find this trade by browsing open trades.",
          "参加したい人は、開いている交換一覧からもこの取引をすぐに見つけられます。",
          "Cualquiera que quiera unirse también puede encontrar este intercambio buscando intercambios abiertos.")
    }
    var tradeShareLink: String { t("링크 공유", "Share link", "リンクを共有", "Compartir enlace") }
    var tradeCopyLink: String { t("링크 복사", "Copy link", "リンクをコピー", "Copiar enlace") }
    var tradeCopied: String { t("복사됨", "Copied", "コピーしました", "Copiado") }
    var tradeWaitingForCounterpart: String { t("상대가 포켓몬을 고르는 중…", "Waiting for the other trainer to pick…", "相手がポケモンを選んでいます…", "Esperando a que el otro entrenador elija…") }
    /// Screen prompt above the side-by-side "your offer" / "their offer" comparison — no longer
    /// mon-specific wording ("...is offering this Pokémon") since an offer can be 0-6 mons and/or
    /// tokens now (trading-overhaul.md).
    func tradeReviewOffer(_ name: String) -> String {
        t("\(name)님과의 거래를 검토하세요", "Review the trade with \(name)", "\(name) さんとの交換内容を確認してください", "Revisa el intercambio con \(name)")
    }
    /// Right-hand column header on the review screen, paired with `tradeYourOffer` for the left.
    var tradeTheirOffer: String { t("상대의 제안", "Their offer", "相手の提案", "Su oferta") }
    /// Shown on `TradeStore.Phase.confirmed` — I've confirmed, the counterpart hasn't yet. Distinct
    /// from `tradeWaitingForCounterpart` (which covers the earlier "they haven't offered anything
    /// at all yet" wait) so the copy actually reflects that *I* already acted.
    var tradeYouConfirmedWaiting: String {
        t("확정했어요 — 상대의 확정을 기다리는 중…", "You confirmed — waiting for the other trainer…",
          "確定しました — 相手の確定を待っています…", "Confirmaste — esperando al otro entrenador…")
    }
    var tradeConfirmButton: String { t("거래 확정", "Confirm trade", "交換を確定", "Confirmar intercambio") }
    var tradeCancelButton: String { t("취소", "Cancel", "キャンセル", "Cancelar") }
    /// Result-card title (BattleView.resultView's own "big bold headline" shape) — the completion
    /// screen's facelift, sitting above `tradeCompletedSummary`'s subtitle line.
    var tradeCompletedTitle: String { t("거래 완료!", "Trade complete!", "交換完了！", "¡Intercambio completo!") }
    /// Multi-mon/token trade completion — replaced the old single-mon "you received X" wording
    /// (trading-overhaul.md), since the receive list itself now renders above this line.
    func tradeCompletedSummary(_ from: String) -> String {
        t("\(from)님과의 거래가 완료됐어요!", "Your trade with \(from) is complete!", "\(from) さんとの交換が完了しました！", "¡Tu intercambio con \(from) se completó!")
    }
    var tradeDoneButton: String { t("완료", "Done", "完了", "Listo") }
    /// Label over the offer picker's numeric token stake field.
    var tradeTokenStakeLabel: String { t("토큰 제안", "Token stake", "トークンの提案", "Oferta de tokens") }
    func tradeTokenStakeAvailable(_ amount: String) -> String {
        t("보유: \(amount)", "Balance: \(amount)", "所持: \(amount)", "Saldo: \(amount)")
    }
    var tradeTokenStakeMaxButton: String { t("최대", "Max", "最大", "Máx") }
    /// The token half of an offer/received preview — "+250M tokens".
    func tradeTokenDelta(_ amount: String) -> String {
        t("+\(amount) 토큰", "+\(amount) tokens", "+\(amount) トークン", "+\(amount) tokens")
    }
    var tradeFailedTitle: String { t("거래에 실패했어요", "Trade failed", "交換に失敗しました", "El intercambio falló") }
    var tradeAuthErrorMessage: String {
        t("서버에 연결할 수 없어요. 설정에서 서버 주소가 정확한지, 테스트가 성공했는지 확인해 주세요.",
          "Couldn't reach the server. Make sure the server URL is correct and tested in Settings.",
          "サーバーに接続できませんでした。設定でサーバーURLが正しいか、テストが成功しているか確認してください。",
          "No se pudo conectar con el servidor. Comprueba que la URL del servidor sea correcta y esté probada en Ajustes.") }
    var tradeExpiredTitle: String { t("이 거래 링크는 만료됐어요", "This trade link has expired", "この交換リンクは期限切れです", "Este enlace de intercambio ha caducado") }
    var tradeTryAgainButton: String { t("다시 시도", "Try again", "もう一度試す", "Intentar de nuevo") }
    func tradeJoinPrompt(_ server: String) -> String {
        t("\(server)에서 온 거래 초대예요. 참가할까요?", "You've been invited to a trade on \(server). Join?", "\(server) からの交換の招待です。参加しますか？", "Te han invitado a un intercambio en \(server). ¿Quieres unirte?")
    }
    var tradeJoinButton: String { t("참가", "Join", "参加", "Unirse") }
    func tradeDifferentServerConfirm(_ server: String) -> String {
        t("지금은 다른 서버에 연결돼 있어요. \(server)(으)로 바꾸고 거래에 참가할까요?",
          "You're currently connected to a different server. Switch to \(server) and join this trade?",
          "現在別のサーバーに接続されています。\(server) に切り替えて交換に参加しますか？",
          "Actualmente estás conectado a otro servidor. ¿Cambiar a \(server) y unirte a este intercambio?")
    }
    /// Shown when an invite link names a server and none is configured yet. The link can come from
    /// anywhere — a web page can open `poketokenbar://` — so the host is always named and always
    /// confirmed before the app talks to it or offers anything to it.
    func tradeConnectServerConfirm(_ server: String) -> String {
        t("이 초대 링크는 \(server) 서버를 사용합니다. 연결하고 거래에 참가할까요?",
          "This invite link uses the server \(server). Connect to it and join this trade?",
          "この招待リンクはサーバー \(server) を使用します。接続して交換に参加しますか？",
          "Este enlace de invitación usa el servidor \(server). ¿Conectar y unirte a este intercambio?")
    }
    var tradeEntryPointHelp: String { t("포켓몬 거래", "Trade a Pokémon", "ポケモン交換", "Intercambiar un Pokémon") }
    /// 링크를 탭해서 못 여는 경우(다른 기기에서 텍스트로 받음, 링크 핸들러 미등록 등)의 대안 입력.
    var tradePasteInviteLinkPlaceholder: String {
        t("초대 링크 붙여넣기", "Paste invite link", "招待リンクを貼り付け", "Pegar enlace de invitación")
    }
    var tradeInvalidInviteLink: String {
        t("유효한 거래 링크가 아니에요", "That's not a valid trade link", "有効な交換リンクではありません", "Ese no es un enlace de intercambio válido")
    }
    var tradeDisplayNameRequired: String {
        t("설정에서 표시 이름(1~60자)을 먼저 설정해주세요", "Set a display name (1–60 characters) in Settings first",
          "先に設定で表示名（1〜60文字）を設定してください", "Primero configura un nombre para mostrar (1–60 caracteres) en Ajustes")
    }
    var tradeInvalidOfferMessage: String {
        t("제안이 유효하지 않아요 — 설정에서 표시 이름(1~60자)을 확인해주세요.",
          "That offer wasn't valid — check your display name in Settings (1–60 characters).",
          "オファーが無効です — 設定で表示名（1〜60文字）を確認してください。",
          "Esa oferta no era válida: comprueba tu nombre para mostrar en Ajustes (1–60 caracteres).")
    }
    var tradeNotParticipantMessage: String {
        t("더 이상 이 거래에 참여하고 있지 않아요.", "You're not part of this trade anymore.",
          "このトレードにはもう参加していません。", "Ya no formas parte de este intercambio.")
    }
    var tradeConflictMessage: String {
        t("이 거래는 이미 진행됐어요 — 새로 시작해주세요.", "This trade already moved on — try starting a new one.",
          "この交換はすでに進行しています — 新しく始めてください。", "Este intercambio ya avanzó — intenta empezar uno nuevo.")
    }
    /// "How do you want to start?" screen — mirrors battleStartPrompt, same three-way chooser shape
    /// (browse leads, create, join via link) trading-overhaul.md asks trading to adopt too.
    var tradeStartPrompt: String { t("어떻게 시작할까요?", "How do you want to start?", "どうやって始めますか？", "¿Cómo quieres empezar?") }
    var tradeBrowseOpen: String { t("열린 거래 찾아보기", "Browse open trades", "募集中の交換を見る", "Buscar intercambios abiertos") }
    var tradeBrowseSubtitle: String { t("참가할 거래 찾기", "Find a trade to join", "参加できる交換を探す", "Busca un intercambio para unirte") }
    var tradeCreateSubtitle: String { t("포켓몬·토큰을 고르고 초대 링크를 공유하세요", "Pick Pokémon and/or tokens, then share an invite link", "ポケモン・トークンを選んで招待リンクを共有", "Elige Pokémon y/o tokens, y comparte un enlace") }
    var tradeJoinViaLinkButton: String { t("링크로 참가", "Join via link", "リンクで参加", "Unirse con un enlace") }
    var tradeJoinViaLinkSubtitle: String { t("친구가 보낸 초대 링크를 붙여넣으세요", "Paste a link a friend sent you", "友達から届いたリンクを貼り付け", "Pega un enlace que te haya enviado un amigo") }
    var tradePasteLinkPrompt: String { t("거래 링크를 붙여넣으세요", "Paste the trade link below", "下に交換リンクを貼り付けてください", "Pega el enlace del intercambio abajo") }
    var tradeBrowsePrompt: String { t("참가할 거래를 골라주세요", "Pick a trade to join", "参加する交換を選んでください", "Elige un intercambio para unirte") }
    var tradeNoOpenTrades: String { t("지금 열려 있는 거래가 없어요", "No open trades right now", "現在募集中の交換はありません", "No hay intercambios abiertos ahora mismo") }
    /// Label over the offer picker's picked-mons grid — deliberately not `battleYourTeam`
    /// ("Your team" reads as a battle roster, not an outgoing trade offer).
    var tradeYourOffer: String { t("보내는 포켓몬", "Your offer", "送るポケモン", "Tu oferta") }

    // MARK: 배틀
    var battleTitle: String { t("배틀", "Battle", "バトル", "Batalla") }
    var battleEntryPointHelp: String { t("포켓몬 배틀", "Battle a friend", "ポケモンバトル", "Batallar con un amigo") }
    var battlePickRoster: String { t("배틀에 데려갈 포켓몬을 최대 6마리 골라주세요", "Pick up to 6 Pokémon for your team", "バトルに連れて行くポケモンを最大6匹選んでください", "Elige hasta 6 Pokémon para tu equipo") }
    var battleNoBenchedMons: String { t("PC에 포켓몬이 없어요.\n먼저 알을 부화시켜 보세요.", "You don't have any Pokémon in your PC yet.\nHatch an egg first.", "PCにポケモンがいません。\nまず卵を孵化させてください。", "Aún no tienes ningún Pokémon en tu PC.\nEclosiona un huevo primero.") }
    var battleCreateButton: String { t("배틀 만들기", "Create battle", "バトルを作成", "Crear batalla") }
    var battleJoinButton: String { t("참가", "Join", "参加", "Unirse") }
    /// Tab label — a lobby list is the alternative to sharing a link, not a replacement for it; both
    /// are always available side by side (see the server's own `/docs` page for the same framing).
    var battleBrowseOpen: String { t("열린 배틀 찾아보기", "Browse open battles", "参加募集中のバトルを見る", "Buscar batallas abiertas") }
    var battleNoOpenBattles: String { t("지금 열려 있는 배틀이 없어요", "No open battles right now", "現在参加募集中のバトルはありません", "No hay batallas abiertas ahora mismo") }
    /// Roster size in the open-lobby list — helps tell apart two lobbies with the same display name
    /// (e.g. two local test instances both named "Test P2").
    func battleOpenRosterSize(_ n: Int) -> String { t("포켓몬 ×\(n)", "×\(n) Pokémon", "ポケモン ×\(n)", "×\(n) Pokémon") }
    var battleWaitingForOpponent: String { t("상대를 기다리는 중…", "Waiting for an opponent…", "対戦相手を待っています…", "Esperando a un oponente…") }
    /// Header over the short (last-4) session code shown on the waiting screen — the same tiebreaker
    /// value `battleOpenRosterSize`'s row already shows in the browse list, just surfaced here too so
    /// two people can confirm they're looking at the same session over voice/text without the link.
    var battleSessionCodeLabel: String { t("세션 코드", "Session code", "セッションコード", "Código de sesión") }
    /// Shown on the waiting-for-opponent screen, under the share link — names *both* ways in now
    /// that Browse leads (see `battleBrowseSubtitle`), so the link doesn't read as the only option
    /// once it's been visually demoted to a small button on the chooser screen.
    var battleWaitingHelpText: String {
        t("친구에게 배틀 목록에서 참가하라고 알려주거나, 이 링크를 보내세요",
          "Let them know to join from the battle list — or just send this link",
          "友達にバトル一覧から参加するよう伝えるか、このリンクを送ってください",
          "Diles que se unan desde la lista de batallas, o simplemente envía este enlace")
    }
    /// The instant gap between tapping Create/Join and there being anything real to show yet — see
    /// `BattleStore.Phase.starting`'s doc comment.
    var battleStartingTitle: String { t("배틀 시작 중…", "Starting battle…", "バトルを開始しています…", "Iniciando batalla…") }
    /// Explicit about *who* the battle screen is waiting on, each turn — not a generic spinner.
    /// Shown even when it's your own turn (above the move grid), not just while waiting on them.
    var battleWaitingOnYouToChooseMove: String { t("당신이 기술을 고를 차례예요", "Waiting on you to choose a move", "あなたが技を選ぶ番です", "Esperando a que elijas un movimiento") }
    func battleWaitingOnOpponentToChooseMove(_ name: String) -> String {
        t("\(name)의 선택을 기다리는 중…", "Waiting on \(name) to choose a move",
          "\(name) の選択を待っています…", "Esperando a que \(name) elija un movimiento")
    }
    var battlePasteInviteLinkPlaceholder: String {
        t("배틀 링크 붙여넣기", "Paste battle link", "バトルリンクを貼り付け", "Pegar enlace de batalla")
    }
    var battleInvalidInviteLink: String {
        t("유효한 배틀 링크가 아니에요", "That's not a valid battle link", "有効なバトルリンクではありません", "Ese no es un enlace de batalla válido")
    }
    var battlePasteFromClipboardHelp: String { t("클립보드에서 붙여넣기", "Paste from clipboard", "クリップボードから貼り付け", "Pegar desde el portapapeles") }
    func battleJoinPrompt(_ server: String) -> String {
        t("\(server)에서 온 배틀 초대예요. 참가할까요?", "You've been invited to a battle on \(server). Join?", "\(server) からのバトルの招待です。参加しますか？", "Te han invitado a una batalla en \(server). ¿Quieres unirte?")
    }
    func battleDifferentServerConfirm(_ server: String) -> String {
        t("지금은 다른 서버에 연결돼 있어요. \(server)(으)로 바꾸고 배틀에 참가할까요?",
          "You're currently connected to a different server. Switch to \(server) and join this battle?",
          "現在別のサーバーに接続されています。\(server) に切り替えてバトルに参加しますか？",
          "Actualmente estás conectado a otro servidor. ¿Cambiar a \(server) y unirte a esta batalla?")
    }
    func battleConnectServerConfirm(_ server: String) -> String {
        t("이 초대 링크는 \(server) 서버를 사용합니다. 연결하고 배틀에 참가할까요?",
          "This invite link uses the server \(server). Connect to it and join this battle?",
          "この招待リンクはサーバー \(server) を使用します。接続してバトルに参加しますか？",
          "Este enlace de invitación usa el servidor \(server). ¿Conectar y unirte a esta batalla?")
    }
    var battleExpiredTitle: String { t("이 배틀 링크는 만료됐어요", "This battle link has expired", "このバトルリンクは期限切れです", "Este enlace de batalla ha caducado") }
    var battleFailedTitle: String { t("배틀에 실패했어요", "Battle failed", "バトルに失敗しました", "La batalla falló") }
    var battleNoKnownMovesMessage: String {
        t("아직 기술을 배우지 않은 포켓몬이 있어요 — 레벨을 올리거나 TM을 가르쳐주세요.",
          "One of your Pokémon hasn't learned any moves yet — level it up or teach it a TM.",
          "まだ技を覚えていないポケモンがいます — レベルを上げるかTMを教えてください。",
          "Uno de tus Pokémon aún no ha aprendido ningún movimiento — súbele de nivel o enséñale una MT.")
    }
    var battleMissingDataMessage: String {
        t("포켓몬 데이터를 불러올 수 없어요 — 인터넷 연결을 확인해주세요.",
          "Couldn't load Pokémon data — check your internet connection.",
          "ポケモンデータを読み込めませんでした — インターネット接続を確認してください。",
          "No se pudieron cargar los datos del Pokémon — comprueba tu conexión a internet.")
    }
    var battleForcedSwitchPrompt: String { t("포켓몬이 쓰러졌어요 — 교체할 포켓몬을 골라주세요", "Your Pokémon fainted — choose a replacement", "ポケモンがひんしになりました — 交代するポケモンを選んでください", "Tu Pokémon se debilitó — elige un reemplazo") }
    /// Same forced-switch grid as `battleForcedSwitchPrompt`, but for a self-switch move (U-turn,
    /// Volt Switch, Baton Pass, Parting Shot, Flip Turn, Teleport…) — the active mon didn't faint,
    /// so saying "fainted" would be wrong. Both cases arrive as the identical server request
    /// (`pendingChoice == "switch"`); only the active mon's `fainted` flag tells them apart.
    var battleSelfSwitchPrompt: String { t("포켓몬을 교체해요 — 다음 포켓몬을 골라주세요", "Your Pokémon is switching out — choose the next one", "ポケモンが交代します — 次のポケモンを選んでください", "Tu Pokémon está cambiando — elige el siguiente") }
    var battleSwitchButton: String { t("교체", "Switch", "交代", "Cambiar") }
    /// Gen 5 move audit, "partial trap" category — shown next to the disabled Switch button while
    /// Wrap/Bind/Fire Spin/etc. is holding this mon in.
    var battleTrappedHint: String { t("도망칠 수 없다!", "Can't escape!", "にげられない！", "¡No puede escapar!") }
    /// `name` is the raw move name straight off the battle log (@pkmn/sim's own English display
    /// name, e.g. "Tail Whip") — not run through this app's own localization, since the server
    /// never sends a move id back, only the name it already resolved. Only the surrounding template
    /// is localized; a status move whose name reads in English is still a real improvement over the
    /// no-feedback-at-all gap this fixes (a stat-lowering move never moves HP, so without this
    /// there's nothing on screen telling you it did anything).
    func battleUsedMove(_ name: String) -> String {
        t("\(name) 사용!", "Used \(name)!", "\(name) を使った！", "¡Usó \(name)!")
    }
    /// Same move-name caveat as `battleUsedMove` — `pokemon` is a real species name (`PublicMon.name`,
    /// server-resolved), `move` is still raw/unlocalized English. Korean/Japanese use an invariant
    /// possessive particle (의/の) rather than 이/가 or は, which would need to agree with whichever
    /// syllable the (often-English) name happens to end in.
    func battleUsedMoveByPokemon(_ pokemon: String, _ move: String) -> String {
        t("\(pokemon)의 \(move) 사용!", "\(pokemon) used \(move)!", "\(pokemon)の\(move)！", "¡\(pokemon) usó \(move)!")
    }
    var battlePP: String { t("PP", "PP", "PP", "PP") }

    // MARK: 관전 (Spectator) — see spectator.md
    var battleSpectateButton: String { t("관전", "Spectate", "観戦", "Ver") }
    var spectatorTitle: String { t("관전 중", "Watching", "観戦中", "Viendo") }
    var spectatorConnecting: String { t("배틀에 연결하는 중…", "Connecting to the battle…", "バトルに接続しています…", "Conectando a la batalla…") }
    /// The pre-join 409 — someone shared a spectate link before their opponent ever joined.
    var spectatorNotStarted: String { t("아직 상대가 참가하지 않았어요", "Nobody's joined this battle yet", "まだ相手が参加していません", "Nadie se ha unido a esta batalla todavía") }
    func spectatorTurn(_ n: Int) -> String { t("\(n)턴", "Turn \(n)", "\(n)ターン目", "Turno \(n)") }
    var spectatorDraw: String { t("무승부", "Draw", "引き分け", "Empate") }
    func spectatorWinner(_ name: String) -> String { t("\(name) 승리!", "\(name) wins!", "\(name) の勝利！", "¡\(name) gana!") }
    // MARK: Battle effect chips — short floating labels next to a sprite (parseEffectChips), shown
    // alongside the hit-flash for whatever a move (or an end-of-turn tick like Leech Seed's drain)
    // actually did: a stat stage, a status, a cure, an HP swing, a faint.
    var battleStatusBurned: String { t("화상!", "Burned!", "やけど！", "¡Quemado!") }
    var battleStatusParalyzed: String { t("마비!", "Paralyzed!", "まひ！", "¡Paralizado!") }
    var battleStatusPoisoned: String { t("독!", "Poisoned!", "どく！", "¡Envenenado!") }
    var battleStatusAsleep: String { t("잠듦!", "Asleep!", "ねむり！", "¡Dormido!") }
    var battleStatusFrozen: String { t("얼음!", "Frozen!", "こおり！", "¡Congelado!") }
    var battleStatusCured: String { t("회복!", "Cured!", "回復！", "¡Curado!") }
    var battleFainted: String { t("쓰러졌다!", "Fainted!", "ひんし！", "¡Debilitado!") }
    // [Movedex audit, §3] Protect/Endure/Substitute blocked-or-absorbed-a-hit feedback — previously
    // these produced no chip at all, reading as "that move did nothing" even though the server
    // correctly blocked/absorbed it.
    var battleProtected: String { t("막아냈다!", "Protected!", "まもった！", "¡Protegido!") }
    var battleEndured: String { t("버텨냈다!", "Endured!", "こらえた！", "¡Resistió!") }
    var battleSubstituteAbsorbed: String { t("분신이 대신 맞았다!", "The substitute took the hit!", "みがわりが かわりに うけた！", "¡El sustituto recibió el golpe!") }
    /// Multi-hit closing tally (Bullet Seed, Fury Attack…) — each hit already shows its own damage
    /// chip; this is just the "hit N times!" summary line that was missing.
    func battleHitCount(_ n: Int) -> String {
        t("\(n)번 맞았다!", "Hit \(n) time\(n == 1 ? "" : "s")!", "\(n)回あたった！", "¡Golpeó \(n) \(n == 1 ? "vez" : "veces")!")
    }
    /// Two-turn charge move's charging turn (Solar Beam, Fly…) — shown as a chip alongside the
    /// existing "used Solar Beam!" banner, so the turn nothing else happens doesn't read as the app
    /// having hung.
    var battleCharging: String { t("힘을 모으고 있다!", "Charging!", "ちからを ためている！", "¡Cargando!") }
    // Volatile-status onset flavor (Leech Seed, confusion, Ingrain, Aqua Ring, Perish Song) — the
    // ongoing mechanical effect (drain ticks, a disabled slot) already showed without these; only
    // the one-time onset announcement was missing.
    var battleSeeded: String { t("씨앗이 심어졌다!", "Seeded!", "たねを うえつけられた！", "¡Sembrado!") }
    var battleConfusedStart: String { t("혼란에 빠졌다!", "Confused!", "こんらんした！", "¡Confundido!") }
    var battleIngrainStart: String { t("뿌리를 내렸다!", "Rooted!", "ねを はった！", "¡Enraizado!") }
    var battleAquaRingStart: String { t("아쿠아링을 둘렀다!", "Aqua Ring!", "アクアリングを まとった！", "¡Anillo Ácueo!") }
    var battlePerishSongStart: String { t("파멸의 노래!", "Perish Song!", "ほろびの うた！", "¡Canto Mortal!") }
    var battleSubstituteCreated: String { t("분신을 만들었다!", "Made a substitute!", "みがわりを つくった！", "¡Creó un sustituto!") }
    var battleYourTeam: String { t("내 팀", "Your team", "自分のチーム", "Tu equipo") }
    var battleOpponentTeam: String { t("상대 팀", "Opponent's team", "相手のチーム", "Equipo del oponente") }
    /// Header over the roster picker's full-party grid — distinguishes it from `battleYourTeam`
    /// (the up-to-6 picked slots above it, a different section of that same screen).
    var battleYourParty: String { t("내 파티", "Your party", "自分のパーティ", "Tu equipo completo") }
    var battleLogTitle: String { t("배틀 기록", "Battle log", "バトルログ", "Registro de batalla") }
    var battleResultWin: String { t("승리!", "You won!", "勝利！", "¡Ganaste!") }
    var battleResultLoss: String { t("패배", "You lost", "敗北", "Perdiste") }
    var battleResultDraw: String { t("무승부", "It's a draw", "引き分け", "Empate") }
    var battleDoneButton: String { t("완료", "Done", "完了", "Listo") }
    /// Shown in the action-box slot for the brief hold between the finishing blow landing (still on
    /// the battle scene, so its HP-drop/faint animation gets to play) and the result screen — see
    /// BattleView.battlingContent's revealResult delay.
    var battleOver: String { t("배틀 종료!", "Battle over!", "バトル終了！", "¡Batalla terminada!") }
    /// Mode-chooser step (rosterPicker's first screen) — "how do you want to start", before any
    /// roster/link/browse detail is shown. Kept separate from `battlePickRoster` (that step's own
    /// caption comes later, once a mode is picked) so only one prompt is ever on screen at once.
    var battleStartPrompt: String { t("어떻게 시작할까요?", "How do you want to start?", "どうやって始めますか？", "¿Cómo quieres empezar?") }
    var battleJoinViaLinkButton: String { t("링크로 참가", "Join via link", "リンクで参加", "Unirse con un enlace") }
    // MARK: Mode-chooser subtitles — one line of context under each big start-flow button.
    var battleCreateSubtitle: String { t("팀을 고르고 초대 링크를 공유하세요", "Pick a team and share an invite link", "チームを選んで招待リンクを共有", "Elige un equipo y comparte un enlace") }
    var battleJoinViaLinkSubtitle: String { t("친구가 보낸 초대 링크를 붙여넣으세요", "Paste a link a friend sent you", "友達から届いたリンクを貼り付け", "Pega un enlace que te haya enviado un amigo") }
    /// Browse is now the primary way in — this card covers both joining an open lobby and watching
    /// a live one (two tabs on the same screen, see `browseListStep`), so the subtitle names both
    /// rather than just joining.
    var battleBrowseSubtitle: String { t("참가하거나 관전할 배틀 찾기", "Find a battle to join or watch", "参加・観戦できるバトルを探す", "Busca una batalla para unirte o ver") }
    var battlePasteLinkPrompt: String { t("배틀 링크를 붙여넣으세요", "Paste the battle link below", "下にバトルリンクを貼り付けてください", "Pega el enlace de la batalla abajo") }
    var battleBrowsePrompt: String { t("참가할 배틀을 골라주세요", "Pick a battle to join", "参加するバトルを選んでください", "Elige una batalla para unirte") }
    /// The two tabs on the browse screen — see above.
    var battleBrowseJoinTab: String { t("참가", "Join", "参加", "Unirse") }
    var battleBrowseWatchTab: String { t("관전", "Watch", "観戦", "Ver") }
    var battleNoLiveBattles: String { t("지금 진행 중인 배틀이 없어요", "No battles in progress right now", "現在進行中のバトルはありません", "No hay batallas en curso ahora mismo") }
    var battleForfeitButton: String { t("기권", "Forfeit", "降参", "Rendirse") }
    var battleForfeitConfirmTitle: String { t("이 배틀을 기권할까요?", "Forfeit this battle?", "このバトルを降参しますか？", "¿Rendirte en esta batalla?") }

    // MARK: Evolution lock
    var evolutionLockedHelp: String { t("진화 잠김 — 탭하면 해제(경험치는 계속 쌓여요)", "Evolution locked — tap to unlock (still earns XP)", "進化ロック中 — タップで解除（経験値は引き続き貯まります）", "Evolución bloqueada — toca para desbloquear (sigue ganando XP)") }
    var evolutionUnlockedHelp: String { t("탭하면 이 포켓몬의 진화를 막아요", "Tap to lock this Pokémon's evolution", "タップでこのポケモンの進化をロックします", "Toca para bloquear la evolución de este Pokémon") }
    var evolutionLockedBadge: String { t("잠김", "Locked", "ロック中", "Bloqueado") }
    var pcLockEvolution: String { t("진화 잠그기", "Lock evolution", "進化をロック", "Bloquear evolución") }
    var pcUnlockEvolution: String { t("진화 잠금 해제", "Unlock evolution", "進化ロックを解除", "Desbloquear evolución") }
    var pcSetFloating: String { t("플로팅 펫으로 추가", "Add as floating pet", "フローティングペットに追加", "Añadir como mascota flotante") }
    var pcUnsetFloating: String { t("플로팅 펫에서 제거", "Remove floating pet", "フローティングペットから削除", "Quitar mascota flotante") }
    /// 도감 총계는 개체가 아니라 종 수 — 로그의 dexTotal("총 N마리")과 단위가 다르다.
    /// n = 언락한 종 수, total = 이 앱이 지원하는 전체 종 수(PokemonAssets.animatedSpeciesIDs, 649 — 애니메이션
    /// 스프라이트 상한). 진짜 도감처럼 "잡은/전체" 진행도를 보여준다.
    func dexSpeciesTotal(_ n: Int, _ total: Int) -> String {
        t("\(n)/\(total)종", "\(n)/\(total) species", "\(n)/\(total)種", "\(n)/\(total) especies")
    }
    func dexPageLabel(_ page: Int, _ total: Int) -> String {
        t("\(total)페이지 중 \(page)페이지", "Page \(page) of \(total)", "\(total)ページ中 \(page)ページ", "Página \(page) de \(total)", "Page \(page) sur \(total)", "Página \(page) de \(total)")
    }
    var dexPagePrev: String { t("이전 페이지", "Previous page", "前のページ", "Página anterior", "Page précédente", "Página anterior") }
    var dexPageNext: String { t("다음 페이지", "Next page", "次のページ", "Página siguiente", "Page suivante", "Próxima página") }
    var dexRaising: String { t("키우는 중", "Raising", "育成中", "Criando", "En élevage", "Treinando") }
    var rarityCommon: String { t("일반", "Common", "ノーマル", "Común", "Commun", "Comum") }
    var rarityUncommon: String { t("고급", "Uncommon", "アンコモン", "Poco común", "Peu commun", "Incomum") }
    var rarityRare: String { t("희귀", "Rare", "レア", "Raro", "Rare", "Raro") }
    var rarityLegendary: String { t("전설", "Legendary", "伝説", "Legendario", "Légendaire", "Lendário") }
    var dexFilterHint: String { t("탭하면 이 희귀도만 보기 · 다시 탭하면 전체", "Tap to show only this rarity · tap again to clear", "タップでこの希少度のみ表示・再タップで全体", "Toca para ver solo esta rareza · toca de nuevo para ver todo", "Touche pour n'afficher que cette rareté · touche à nouveau pour tout afficher", "Toque para ver só esta raridade · toque de novo para ver tudo") }
    /// 도감 칸의 ✨ 를 읽어주는 명사 — 이모지는 스크린리더가 일관되게 읽지 못한다.
    var dexShinyLabel: String { t("이로치", "Shiny", "色違い", "Variocolor", "Chromatique", "Shiny") }
    func acquisitionLabel(_ source: AcquisitionSource) -> String {
        switch source {
        case .egg: return t("부화", "Hatched", "孵化", "Eclosión")
        case .trade(let from):
            guard let from, !from.isEmpty else { return t("거래", "Traded", "交換", "Intercambio") }
            return t("\(from)에게서 거래", "Traded from \(from)", "\(from)から交換", "Intercambiado de \(from)")
        }
    }
    var dexSearchPlaceholder: String { t("이름 또는 #번호 검색…", "Search name or #…", "名前または#番号で検索…", "Buscar por nombre o #…", "Rechercher par nom ou #…", "Buscar por nome ou #…") }
    var sortTitle: String { t("정렬", "Sort", "並び替え", "Ordenar", "Trier", "Ordenar") }
    var sortDexNumberAsc: String { t("도감 번호 (낮은 순)", "Number (Low to High)", "図鑑番号（昇順）", "Nº de Pokédex (asc.)", "N° de Pokédex (croissant)", "Nº da Pokédex (crescente)") }
    var sortDexNumberDesc: String { t("도감 번호 (높은 순)", "Number (High to Low)", "図鑑番号（降順）", "Nº de Pokédex (desc.)", "N° de Pokédex (décroissant)", "Nº da Pokédex (decrescente)") }
    var sortNameAsc: String { t("이름 (가나다·A-Z)", "Name (A–Z)", "名前（五十音・A-Z）", "Nombre (A–Z)", "Nom (A–Z)", "Nome (A–Z)") }
    var sortNameDesc: String { t("이름 (역순)", "Name (Z–A)", "名前（逆順）", "Nombre (Z–A)", "Nom (Z–A)", "Nome (Z–A)") }
    var sortRarity: String { t("희귀도 순", "Rarity (High to Low)", "希少度順", "Rareza (mayor a menor)", "Rareté (décroissante)", "Raridade (maior a menor)") }
    var sortDateDesc: String { t("최근 잡은 순", "Most Recent", "最近捕獲", "Más recientes", "Plus récents", "Mais recentes") }
    var sortDateAsc: String { t("오래된 순", "Oldest First", "古い順", "Más antiguos", "Plus anciens", "Mais antigos") }
    var filterShinyOnly: String { t("이로치만", "Shiny only", "色違いのみ", "Solo variocolor", "Chromatique uniquement", "Apenas Shiny") }
    var noSearchResults: String { t("검색 결과가 없어요", "No Pokémon found", "見つかりませんでした", "No se encontraron Pokémon", "Aucun Pokémon trouvé", "Nenhum Pokémon encontrado") }
    var clearFilters: String { t("필터 초기화", "Reset filters", "フィルターを解除", "Restablecer filtros", "Réinitialiser les filtres", "Redefinir filtros") }
    func label(for option: CompanionStore.DexSortOption) -> String {
        switch option {
        case .numberAsc: return sortDexNumberAsc
        case .numberDesc: return sortDexNumberDesc
        case .nameAsc: return sortNameAsc
        case .nameDesc: return sortNameDesc
        case .rarityDesc: return sortRarity
        }
    }
    var sortJoinedAsc: String { t("들어온 순", "Oldest First", "加わった順", "Más antiguos") }
    var sortJoinedDesc: String { t("최근에 들어온 순", "Most Recent", "最近加わった順", "Más recientes") }
    var sortLevelDesc: String { t("레벨 (높은 순)", "Level (High to Low)", "レベル（高い順）", "Nivel (mayor a menor)") }
    var sortTokensToMaxDesc: String { t("만렙까지 남은 토큰 (많은 순)", "Most Tokens to Max Level", "最大レベルまでのトークン（多い順）", "Más tokens hasta el nivel máx.", "Le plus de jetons avant le niveau max", "Mais tokens até o nível máx.") }
    var sortTokensToMaxAsc: String { t("만렙까지 남은 토큰 (적은 순)", "Fewest Tokens to Max Level", "最大レベルまでのトークン（少ない順）", "Menos tokens hasta el nivel máx.", "Le moins de jetons avant le niveau max", "Menos tokens até o nível máx.") }
    func label(for option: CompanionStore.PCSortOption) -> String {
        switch option {
        case .oldestFirst: return sortJoinedAsc
        case .recentFirst: return sortJoinedDesc
        case .levelDesc: return sortLevelDesc
        case .tokensToMaxDesc: return sortTokensToMaxDesc
        case .tokensToMaxAsc: return sortTokensToMaxAsc
        case .numberAsc: return sortDexNumberAsc
        case .numberDesc: return sortDexNumberDesc
        case .nameAsc: return sortNameAsc
        case .nameDesc: return sortNameDesc
        case .rarityDesc: return sortRarity
        }
    }
    func label(for option: CompanionStore.CatchLogSortOption) -> String {
        switch option {
        case .recentFirst: return sortDateDesc
        case .oldestFirst: return sortDateAsc
        case .numberAsc: return sortDexNumberAsc
        case .numberDesc: return sortDexNumberDesc
        case .nameAsc: return sortNameAsc
        case .nameDesc: return sortNameDesc
        case .rarityDesc: return sortRarity
        }
    }
    var dexNormalLabel: String { t("일반", "Normal", "通常色", "Normal") }
    var dexShinyLocked: String { t("이 종의 이로치를 아직 못 잡았어요", "Haven't caught this species' shiny yet", "この種の色違いはまだ捕まえていません", "Aún no has capturado la variante variocolor de esta especie") }
    var dexStatRangeTitle: String { t("능력치 범위 (Lv.100 기준)", "Stat range (at Lv.100)", "ステータス範囲（Lv.100基準）", "Rango de estadísticas (a Nv.100)") }

    // MARK: Dex — show all + battle info
    var dexShowAll: String { t("전체 보기", "Show all", "すべて表示", "Ver todos") }
    var dexShowAllHint: String { t("아직 못 만난 포켓몬도 흐리게 보여줘요", "Also show Pokémon you haven't met yet, greyed out", "まだ出会っていないポケモンも薄く表示します", "Muestra también los Pokémon que aún no has visto, en gris") }
    var pcOpenDexEntry: String { t("도감", "Pokédex", "図鑑", "Pokédex") }
    var pcOpenDexEntryHint: String { t("이 포켓몬의 도감 페이지 — 배틀 정보와 추천 육성", "This Pokémon's Pokédex page — battle info and suggested build", "このポケモンの図鑑ページ — バトル情報とおすすめ育成", "Página de la Pokédex de este Pokémon: info de combate y build recomendado") }
    var dexNotSeen: String { t("아직 못 만남", "Not seen yet", "まだ見ていない", "Aún no visto") }
    var battleInfoTitle: String { t("배틀 정보", "Battle info", "バトル情報", "Info de combate") }
    // PC grade badge + filter — the same S–F rating as Battle info, on each owned mon.
    var pcGradeFilterTitle: String { t("등급", "Grade", "ランク", "Rango") }
    var pcGradeFilterAll: String { t("모든 등급", "All grades", "すべてのランク", "Todos los rangos") }
    var pcGradeFilterHint: String { t("등급으로 필터 — 도감 배틀 정보의 S~F 등급", "Filter by grade — the S–F rating from the Pokédex's Battle info", "ランクで絞り込み — 図鑑のバトル情報のS〜Fランク", "Filtrar por rango: la valoración S–F de la info de combate de la Pokédex") }
    func pcGradeLabel(_ tier: CompetitiveTier) -> String {
        t("등급 \(tier.rawValue)", "Grade \(tier.rawValue)", "ランク \(tier.rawValue)", "Rango \(tier.rawValue)")
    }
    func battleTierHelp(_ smogonTier: String) -> String {
        t("Smogon 5세대 싱글 티어: \(smogonTier)", "Smogon Gen 5 singles tier: \(smogonTier)", "Smogon第5世代シングルのティア：\(smogonTier)", "Tier de individuales de Smogon Gen 5: \(smogonTier)")
    }
    func battleTierBlurb(_ tier: CompetitiveTier) -> String {
        switch tier {
        case .s: return t("규격 외 — 거의 모든 배틀을 지배해요.", "Uber-level: dominates almost any fight.", "規格外 — ほぼどのバトルも支配します。", "Nivel Uber: domina casi cualquier combate.")
        case .a: return t("최상위 — 키워서 팀의 중심으로 쓸 만해요.", "Top pick: worth raising and building a team around.", "最上位 — 育ててチームの軸にする価値があります。", "Elección top: vale la pena criarlo y armar un equipo a su alrededor.")
        case .b: return t("강하고 믿음직해요. 최상위보다 한 단계 아래.", "Strong and reliable, a step below the very best.", "強くて頼れる。最上位の一歩手前です。", "Fuerte y fiable, un paso por debajo de los mejores.")
        case .c: return t("팀 구성이나 상성이 맞으면 좋아요.", "Good with the right team or matchup.", "チーム構成や相性が合えば活躍します。", "Bueno con el equipo o el emparejamiento adecuado.")
        case .d: return t("쓸 수는 있지만 대부분의 팀엔 더 나은 선택지가 있어요.", "Usable, but most teams have better options.", "使えますが、多くのチームにはより良い選択肢があります。", "Usable, pero la mayoría de equipos tienen mejores opciones.")
        case .e: return t("최종 진화지만 배틀에선 약해요.", "Fully evolved but weak in battle.", "最終進化ですがバトルでは弱めです。", "Evolución final, pero débil en combate.")
        case .f: return t("아직 진화 전 — 가치는 진화 후 모습에 달려 있어요.", "Not fully evolved: its value is what it becomes.", "進化前 — 価値は進化後の姿で決まります。", "Sin evolucionar del todo: su valor está en lo que llegará a ser.")
        }
    }
    func battleLinePeak(_ tier: String, _ name: String) -> String {
        t("이 진화 라인의 최고 등급은 \(name)의 \(tier)예요.", "Its line peaks at \(tier) with \(name).", "この進化ラインの最高ランクは\(name)の\(tier)です。", "Su línea alcanza \(tier) con \(name).")
    }
    func battleAdjustedMoves(_ from: String, _ moves: String) -> String {
        t("\(from)에서 하향: 표준 세트에 이 앱에서 배울 수 없는 기술이 필요해요(\(moves)).", "Lowered from \(from): its standard set needs moves this app can't teach (\(moves)).", "\(from)から下方修正：標準セットにこのアプリでは覚えられない技が必要です（\(moves)）。", "Bajado desde \(from): su set estándar necesita movimientos que esta app no enseña (\(moves)).")
    }
    func battleAdjustedItem(_ from: String) -> String {
        t("\(from)에서 하향: 표준 세트가 지닌 도구에 의존하는데, 이 앱엔 도구가 없어요.", "Lowered from \(from): its standard set relies on a held item, and this app has none.", "\(from)から下方修正：標準セットは持ち物頼みですが、このアプリには持ち物がありません。", "Bajado desde \(from): su set estándar depende de un objeto equipado, y esta app no tiene.")
    }
    func battleRoleName(_ role: BattleRole) -> String {
        switch role {
        case .attacker: return t("공격형", "Attacker", "アタッカー", "Atacante")
        case .setup: return t("랭크업 스위퍼", "Setup sweeper", "積みアタッカー", "Barredor con mejoras")
        case .support: return t("서포트 / 방어", "Support / wall", "サポート / 受け", "Apoyo / muro")
        }
    }
    func battleCategoryName(_ category: BattleCategory) -> String {
        switch category {
        case .physical: return moveDamageClassName(.physical)
        case .special: return moveDamageClassName(.special)
        case .status: return moveDamageClassName(.status)
        case .mixed: return t("혼합", "Mixed", "両刀", "Mixto")
        }
    }
    var battleBuildTitle: String { t("추천 육성", "Suggested build", "おすすめ育成", "Build recomendado") }
    var battleAbility: String { t("특성", "Ability", "とくせい", "Habilidad") }
    var battleNature: String { t("성격", "Nature", "せいかく", "Naturaleza") }
    var battleEVs: String { t("노력치 (영양제)", "EVs (vitamins)", "努力値（ドーピング）", "EVs (vitaminas)") }
    var battleMovesNote: String { t("모든 기술은 이 앱에서 배울 수 있어요(레벨업·TM·알 기술·기술 가르침·이전 세대 기술). 탭하면 설명을 볼 수 있어요.", "Every move can be learned in this app (level-up, TM, egg, tutor or older-game move). Tap one to see what it does.", "どの技もこのアプリで覚えられます（レベルアップ・わざマシン・タマゴわざ・教え技・過去作のわざ）。タップで説明を表示。", "Todos los movimientos se aprenden en esta app (por nivel, MT, huevo, tutor o de juegos anteriores). Toca uno para ver qué hace.") }
    func battleSourceSmogon(_ format: String, _ set: String) -> String {
        t("Smogon 블랙/화이트 \(format) 분석: \(set)", "From Smogon's Black/White \(format) analysis: \(set)", "Smogonのブラック・ホワイト\(format)解析より：\(set)", "Del análisis de Smogon de Negro/Blanco \(format): \(set)")
    }
    var battleSourceAuto: String { t("Smogon 분석이 없어서 자속·견제 기술을 자동으로 골랐어요.", "No Smogon analysis, so same-type and coverage moves were picked automatically.", "Smogonの解析がないため、タイプ一致と補完技を自動で選びました。", "Sin análisis de Smogon: se eligieron automáticamente movimientos del mismo tipo y de cobertura.") }
    var battleBetterTitle: String { t("더 나은 선택지", "Better options", "より良い選択肢", "Mejores opciones") }
    var battleBetterHint: String { t("타입이 겹치고 더 높은 등급인 포켓몬 — 비슷한 역할부터", "Higher-rated Pokémon that share a type, closest match first", "タイプが共通で評価が上のポケモン — 役割が近い順", "Pokémon mejor valorados que comparten tipo, el más parecido primero") }

    // MARK: Move detail
    var movePriorityLabel: String { t("우선도", "Priority", "優先度", "Prioridad") }
    var moveNoDescription: String { t("설명이 없어요.", "No description available.", "説明はありません。", "No hay descripción.") }
    var moveDetailHint: String { t("탭하면 기술 설명을 볼 수 있어요", "Tap to see what this move does", "タップで技の説明を表示", "Toca para ver qué hace este movimiento") }
    var dexAbilitiesTitle: String { t("가능한 특성", "Possible abilities", "とくせいの可能性", "Habilidades posibles") }
    var dexMovesLevelUpTitle: String { t("레벨업 기술", "Level-up moves", "レベルアップわざ", "Movimientos por nivel") }
    var dexMovesTMTitle: String { t("TM 기술", "TM moves", "わざマシンのわざ", "Movimientos por MT") }
    var dexMovesEggTitle: String { t("알 기술 (언제든 무료로 배울 수 있어요)", "Egg moves (free to learn any time)", "タマゴわざ（いつでも無料で覚えられます）", "Movimientos huevo (gratis, en cualquier momento)") }
    var moveEggSubtitle: String { t("알 기술", "Egg move", "タマゴわざ", "Mov. huevo") }
    var dexMovesTutorTitle: String { t("기술 가르침 (언제든 무료로 배울 수 있어요)", "Tutor moves (free to learn any time)", "教え技（いつでも無料で覚えられます）", "Movimientos de tutor (gratis, en cualquier momento)") }
    var moveTutorSubtitle: String { t("기술 가르침", "Tutor move", "教え技", "Mov. tutor") }
    var dexMovesLegacyTitle: String { t("이전 세대 기술 (언제든 무료로 배울 수 있어요)", "Older-game moves (free to learn any time)", "過去作のわざ（いつでも無料で覚えられます）", "Movimientos de juegos anteriores (gratis, en cualquier momento)") }
    var moveLegacySubtitle: String { t("이전 세대 기술", "Older-game move", "過去作のわざ", "Mov. de juegos anteriores") }
    func rarityLabel(_ r: Rarity) -> String {
        switch r {
        case .common:    return rarityCommon
        case .uncommon:  return rarityUncommon
        case .rare:      return rarityRare
        case .legendary: return rarityLegendary
        }
    }

    // 상태 한 줄
    var statusEgg: String { t("곧 깨어나요.", "Hatching soon.", "もうすぐ孵化します。", "Está a punto de eclosionar.", "Bientôt l'éclosion.", "Vai chocar logo.") }
    var statusIdle: String { t("오늘은 조용히 자리를 지켜요.", "Keeping quiet today.", "今日は静かにしています。", "Hoy se mantiene tranquilo.", "Tranquille aujourd'hui.", "Hoje está quietinho.") }
    var statusWorking: String { t("오늘의 작업 흔적이 쌓이고 있어요.", "Today's work is piling up.", "本日の作業が積み重なっています。", "El trabajo de hoy se va acumulando.", "Le travail du jour s'accumule.", "O trabalho de hoje está se acumulando.") }
    var statusFocus: String { t("지금은 집중 모드예요.", "In focus mode now.", "今は集中モードです。", "Ahora está en modo concentración.", "En mode concentration.", "Agora está em modo foco.") }
    var statusTired: String { t("한도에 가까워요. 잠깐 쉬어도 괜찮아요.", "Close to the limit. A short break is fine.", "上限が近いです。少し休んでも大丈夫。", "Está cerca del límite. Un pequeño descanso no vendría mal.", "Proche de la limite. Une petite pause ne fait pas de mal.", "Está perto do limite. Uma pausa cai bem.") }
    var statusSleep: String { t("지금은 자고 있어요.", "Sleeping now.", "今は眠っています。", "Ahora está durmiendo.", "En train de dormir.", "Agora está dormindo.") }
    func statusEvolved(_ name: String) -> String { t("\(name)(으)로 진화했어요!", "Evolved into \(name)!", "\(name) に進化しました！", "¡Evolucionó a \(name)!", "A évolué en \(name) !", "Evoluiu para \(name)!") }
    var statusGrew: String { t("성장했어요!", "It grew!", "成長しました！", "¡Ha crecido!", "Il a grandi !", "Cresceu!") }

    // MARK: companion 이벤트 시스템 알림
    var notifHatchTitle: String { t("🥚 부화!", "🥚 Hatched!", "🥚 孵化！", "🥚 ¡Eclosionó!", "🥚 Éclosion !", "🥚 Chocou!") }
    func notifHatchBody(_ name: String) -> String { t("알에서 \(name)이(가) 나왔어요!", "\(name) hatched from the egg!", "タマゴから \(name) が生まれました！", "¡\(name) salió del huevo!", "\(name) est sorti de l'œuf !", "\(name) saiu do ovo!") }
    var notifShinyHatchTitle: String { t("✨ 이로치 포켓몬!", "✨ Shiny Pokémon!", "✨ 色違いポケモン！", "✨ ¡Pokémon variocolor!", "✨ Pokémon chromatique !", "✨ Pokémon shiny!") }
    func notifShinyHatchBody(_ name: String) -> String { t("이로치 \(name)이(가) 태어났어요! (1/64)", "A shiny \(name) hatched! (1 in 64)", "色違いの \(name) が生まれました！(1/64)", "¡Nació un \(name) variocolor! (1 entre 64)", "Un \(name) chromatique est né ! (1 sur 64)", "Nasceu um \(name) shiny! (1 em 64)") }
    var eggImminent: String { t("곧 부화해요!", "About to hatch!", "もうすぐ孵化！", "¡Está a punto de eclosionar!", "Sur le point d'éclore !", "Está quase chocando!") }
    /// 첫 실행(아직 토큰 적립 0) 안내 — "왜 아무 일도 안 일어나지"를 방지.
    var eggFirstRunHint: String {
        t("로컬 AI 코딩 도구의 사용량으로 자라요. 약 5M 토큰을 쓰면 알이 부화해요.",
          "Grows from your local AI coding usage. Your egg hatches after ~5M tokens.",
          "ローカルの AI コーディング使用量で育ちます。約5Mトークンでタマゴが孵化します。",
          "Crece con el uso de tus herramientas locales de programación con IA. Tu huevo eclosiona tras unos 5M de tokens.",
          "Il grandit avec l'usage de tes outils de code IA locaux. Ton œuf éclôt après environ 5M de tokens.",
          "Cresce com o uso das suas ferramentas locais de programação com IA. O ovo choca depois de uns 5M de tokens.") }
    var notifEvolveTitle: String { t("✨ 진화!", "✨ Evolved!", "✨ 進化！", "✨ ¡Evolucionó!", "✨ Évolution !", "✨ Evoluiu!") }
    func notifEvolveBody(_ name: String) -> String { t("\(name)(으)로 진화했어요!", "Evolved into \(name)!", "\(name) に進化しました！", "¡Evolucionó a \(name)!", "A évolué en \(name) !", "Evoluiu para \(name)!") }
    // 메타몽 위장 리빌 — 진화 못 하는 메타몽이 첫 진화 순간 정체를 드러낸다.
    var notifDittoRevealTitle: String { t("🎭 어라? 메타몽!", "🎭 Huh? It's Ditto!", "🎭 あれ？メタモン！", "🎭 ¿Eh? ¡Es Ditto!", "🎭 Hein ? C'est Métamorph !", "🎭 Ué? É um Ditto!") }
    func notifDittoRevealBody(_ disguise: String) -> String { t("\(disguise)인 줄 알았는데 — 사실은 메타몽이었어요!", "You thought it was \(disguise) — it was Ditto all along!", "\(disguise) だと思ってた… 実はメタモンでした！", "Pensabas que era \(disguise) — ¡en realidad era Ditto!", "Tu croyais que c'était \(disguise) — c'était Métamorph depuis le début !", "Você achava que era \(disguise) — era um Ditto o tempo todo!") }
    var notifShinyDittoRevealTitle: String { t("🎭✨ 어라? 이로치 메타몽!", "🎭✨ Huh? A shiny Ditto!", "🎭✨ あれ？色違いメタモン！", "🎭✨ ¿Eh? ¡Un Ditto variocolor!", "🎭✨ Hein ? Un Métamorph chromatique !", "🎭✨ Ué? Um Ditto shiny!") }
    func notifShinyDittoRevealBody(_ disguise: String) -> String { t("\(disguise)인 줄 알았는데 — 이로치 메타몽이었어요! (1/64)", "You thought it was \(disguise) — it was a shiny Ditto! (1 in 64)", "\(disguise) だと思ってた… 色違いのメタモンでした！(1/64)", "Pensabas que era \(disguise) — ¡era un Ditto variocolor! (1 entre 64)", "Tu croyais que c'était \(disguise) — c'était un Métamorph chromatique ! (1 sur 64)", "Você achava que era \(disguise) — era um Ditto shiny! (1 em 64)") }
    var notifGraduateTitle: String { t("🎓 졸업!", "🎓 Graduated!", "🎓 卒業！", "🎓 ¡Graduado!", "🎓 Diplômé !", "🎓 Formatura!") }
    func notifGraduateBody(_ name: String) -> String { t("\(name) — 도감에 보존! 새 알이 도착했어요.", "\(name) — saved to your Pokédex! A new egg has arrived.", "\(name) — 図鑑に保存！新しいタマゴが届きました。", "\(name) — ¡guardado en tu Pokédex! Ha llegado un nuevo huevo.", "\(name) — conservé dans ton Pokédex ! Un nouvel œuf est arrivé.", "\(name) — guardado na sua Pokédex! Chegou um novo ovo.") }
    var notifHyperTrainDoneTitle: String { t("🧢 하이퍼트레이닝 완료!", "🧢 Hyper Training complete!", "🧢 ハイパートレーニング完了！", "🧢 ¡Hiperentrenamiento completo!") }
    func notifHyperTrainDoneBody(_ name: String) -> String { t("\(name)의 스탯이 최댓값으로 보정됐어요.", "\(name)'s stat is now shown at its maximum.", "\(name)のステータスが最大値で表示されるようになりました。", "La estadística de \(name) ahora se muestra al máximo.") }

    // MARK: Claude 한도 토큰 갱신 오류 (친절 안내)
    func limitRefreshHTTPError(_ status: Int) -> String {
        if status == 401 || status == 403 {
            return t(
                "Claude 자격증명이 만료됐거나 권한이 없어요 (\(status)). Claude Code 로그인을 확인하세요. Codex만 쓴다면 무시해도 됩니다 — Codex 한도는 따로 표시돼요.",
                "Claude credential is expired or unauthorized (\(status)). Check that you're signed in to Claude Code. If you only use Codex you can ignore this — Codex limits show separately.",
                "Claude の認証情報が期限切れか権限がありません (\(status))。Claude Code にサインインしているか確認してください。Codex のみ使用する場合は無視できます — Codex の上限は別に表示されます。",
                "La credencial de Claude expiró o no tiene permisos (\(status)). Comprueba que has iniciado sesión en Claude Code. Si solo usas Codex, puedes ignorar esto — los límites de Codex se muestran aparte.",
                "L'identifiant Claude a expiré ou n'est pas autorisé (\(status)). Vérifie que tu es connecté à Claude Code. Si tu n'utilises que Codex, ignore ceci — les limites Codex s'affichent séparément.",
                "A credencial do Claude expirou ou não tem permissão (\(status)). Verifique se você fez login no Claude Code. Se você só usa o Codex, pode ignorar — os limites do Codex aparecem à parte.")
        }
        return t("Claude 한도 조회 실패 (\(status)).", "Failed to fetch Claude limits (\(status)).", "Claude の上限取得に失敗しました (\(status))。", "No se pudieron obtener los límites de Claude (\(status)).", "Échec de récupération des limites Claude (\(status)).", "Não foi possível obter os limites do Claude (\(status)).")
    }
    /// 로그아웃 상태 — 재시도로는 안 풀린다는 걸 분명히 한다. 명령은 리포트에서 **실제로 풀린** 쪽을 쓴다:
    /// `claude login` 은 이 상태에서 "OAuth session expired and could not be refreshed" 로 바로 실패했고,
    /// 전체 OAuth 흐름인 `claude auth login` 이 고쳤다.
    var limitRefreshSignedOut: String {
        t("Claude Code 가 로그아웃돼 있어요. 터미널에서 `claude auth login` 을 실행한 뒤 새로고침하세요. 재시도만으로는 해결되지 않아요.",
          "Claude Code isn't signed in. Run `claude auth login` in a terminal, then refresh. Retrying on its own won't fix this.",
          "Claude Code がサインアウトしています。ターミナルで `claude auth login` を実行してから更新してください。再試行だけでは直りません。",
          "Claude Code no tiene la sesión iniciada. Ejecuta `claude auth login` en una terminal y luego actualiza. Reintentar por sí solo no lo soluciona.",
          "Claude Code n'est pas connecté. Lancez `claude auth login` dans un terminal, puis actualisez. Réessayer seul ne suffira pas.",
          "O Claude Code não está com sessão iniciada. Execute `claude auth login` num terminal e depois atualize. Tentar de novo sozinho não resolve.")
    }
    var limitsSignedOutTitle: String {
        t("Claude Code 가 로그아웃됐어요", "Claude Code is signed out", "Claude Code がサインアウトしました",
          "Claude Code cerró la sesión", "Claude Code est déconnecté", "O Claude Code terminou a sessão")
    }

    var limitRefreshNoCredential: String {
        t("Claude 자격증명을 찾지 못했어요. Claude Code 에 로그인하면 한도가 표시됩니다. Codex만 쓴다면 무시해도 돼요.",
          "No Claude credential found. Sign in to Claude Code to see limits. If you only use Codex you can ignore this.",
          "Claude の認証情報が見つかりません。Claude Code にサインインすると上限が表示されます。Codex のみなら無視して構いません。",
          "No se encontró ninguna credencial de Claude. Inicia sesión en Claude Code para ver los límites. Si solo usas Codex, puedes ignorar esto.",
          "Aucun identifiant Claude trouvé. Connecte-toi à Claude Code pour voir les limites. Si tu n'utilises que Codex, ignore ceci.",
          "Nenhuma credencial do Claude encontrada. Faça login no Claude Code para ver os limites. Se você só usa o Codex, pode ignorar.")
    }
    var limitRefreshReauthNeeded: String {
        t("Claude 자격증명에 계정 로그인 정보가 없어요. Claude Code 에서 `/login` 으로 다시 로그인하면 한도가 표시됩니다.",
          "Your Claude credential has no account sign-in. Run `/login` in Claude Code to sign in again and limits will appear.",
          "Claude の認証情報にアカウントのサインインが含まれていません。Claude Code で `/login` を実行して再度サインインすると上限が表示されます。",
          "Tu credencial de Claude no tiene una sesión de cuenta asociada. Ejecuta `/login` en Claude Code para volver a iniciar sesión y ver los límites.",
          "Ton identifiant Claude n'a pas de connexion de compte. Lance `/login` dans Claude Code pour te reconnecter et les limites apparaîtront.",
          "A credencial do Claude não está associada a nenhuma conta. Rode `/login` no Claude Code para fazer login de novo — aí os limites aparecem.")
    }
    var limitRefreshGeneric: String {
        t("Claude 한도 조회에 실패했어요. 잠시 후 다시 시도하세요.",
          "Couldn't fetch Claude limits. Please try again shortly.",
          "Claude の上限取得に失敗しました。しばらくして再試行してください。",
          "No se pudieron obtener los límites de Claude. Inténtalo de nuevo en unos momentos.",
          "Impossible de récupérer les limites Claude. Réessaie dans un instant.",
          "Não foi possível obter os limites do Claude. Tente de novo daqui a pouco.")
    }
    /// Manual Retry refused because the **server** is rate-limiting us, not the Keychain.
    func limitRefreshBackoffRemaining(_ minutes: Int) -> String {
        t("서버가 조회를 제한 중이라 약 \(minutes)분 뒤에 다시 시도할 수 있어요. 지금 누르면 제한만 길어집니다.",
          "The server is rate-limiting these checks. Try again in about \(minutes) min; retrying now only extends the limit.",
          "サーバー側で取得が制限されています。約\(minutes)分後に再試行できます。今押しても制限が延びるだけです。",
          "El servidor está limitando estas consultas. Vuelve a intentarlo en unos \(minutes) min; reintentar ahora solo alarga el límite.",
          "Le serveur limite ces vérifications. Réessayez dans environ \(minutes) min ; réessayer maintenant ne fait que prolonger la limite.",
          "O servidor está limitando estas consultas. Tente de novo em cerca de \(minutes) min; tentar agora só prolonga o limite.")
    }
    var limitsGrantRevokedTitle: String {
        t("Claude Code 가 자격증명을 갱신했어요",
          "Claude Code renewed its credentials",
          "Claude Code が資格情報を更新しました",
          "Claude Code renovó sus credenciales",
          "Claude Code a renouvelé ses identifiants",
          "O Claude Code renovou as credenciais")
    }
    var limitsGrantRevokedHint: String {
        t("그때 키체인 항목이 다시 쓰이면서 이 앱에 준 '항상 허용'이 함께 사라집니다. 갱신을 누르고 다시 허용하면 복구돼요. Claude Code 를 자주 쓰면 반복될 수 있습니다.",
          "That rewrites the Keychain item, which clears the \"Always Allow\" you gave this app. Press refresh and allow it again to restore limits. Expect this to recur if you use Claude Code often.",
          "その際にキーチェーン項目が書き換えられ、このアプリに与えた「常に許可」も消えます。更新を押して再度許可すると復旧します。Claude Code をよく使う場合は再発します。",
          "Eso reescribe el elemento del llavero y borra el \"Permitir siempre\" que diste a esta app. Pulsa actualizar y vuelve a permitirlo. Se repetirá si usas Claude Code a menudo.",
          "Cela réécrit l'élément du trousseau et efface le « Toujours autoriser » accordé à cette app. Appuyez sur actualiser et autorisez à nouveau. Cela se reproduira si vous utilisez souvent Claude Code.",
          "Isso reescreve o item das chaves e apaga o \"Permitir sempre\" dado a este app. Toque em atualizar e permita novamente. Vai repetir se usar o Claude Code com frequência.")
    }
    var limitRefreshRateLimited: String {
        t("Claude 한도 조회가 일시 제한됐어요 (429). 잠시 쉬었다가 자동으로 재시도합니다.",
          "Claude limit checks are temporarily rate-limited (429). Backing off and retrying automatically.",
          "Claude の上限取得が一時的に制限されています (429)。少し待って自動的に再試行します。",
          "Las comprobaciones de límites de Claude están temporalmente limitadas (429). Se reintentará automáticamente en breve.",
          "Les vérifications de limites Claude sont temporairement restreintes (429). Pause puis nouvelle tentative automatique.",
          "As consultas de limite do Claude estão com as requisições restringidas (429). Vamos aguardar e tentar de novo automaticamente.")
    }

    // MARK: Claude 세션 만료(401) 안내
    var claudeAuthExpiredTitle: String {
        t("Claude 세션 만료 — 한도가 갱신 안 돼요",
          "Claude session expired — limits can't refresh",
          "Claude セッション期限切れ — 上限を更新できません",
          "Sesión de Claude expirada — los límites no se pueden actualizar",
          "Session Claude expirée — les limites ne s'actualisent pas",
          "Sessão do Claude expirada — não dá para atualizar os limites")
    }
    var claudeAuthExpiredHint: String {
        t("표시된 값은 만료 전 기준이에요. 다시 시도하거나, Claude Code 를 한 번 실행하면 자동 갱신됩니다.",
          "Values shown are from before expiry. Retry, or run Claude Code once to refresh automatically.",
          "表示値は期限切れ前のものです。再試行するか、Claude Code を一度実行すると自動更新されます。",
          "Los valores mostrados son de antes de la expiración. Reinténtalo, o ejecuta Claude Code una vez para actualizarlos automáticamente.",
          "Les valeurs affichées datent d'avant l'expiration. Réessaie, ou lance Claude Code une fois pour actualiser automatiquement.",
          "Os valores exibidos são de antes da expiração. Tente de novo ou rode o Claude Code uma vez para atualizá-los automaticamente.")
    }
    var retry: String { t("다시 시도", "Retry", "再試行", "Reintentar", "Réessayer", "Tentar de novo") }

    // MARK: Antigravity 세션 만료(401) 안내 — Claude 쪽과 동일 문안 구조로 통일
    var antigravityAuthExpiredTitle: String {
        t("Antigravity 세션 만료 — 한도가 갱신 안 돼요",
          "Antigravity session expired — limits can't refresh",
          "Antigravity セッション期限切れ — 上限を更新できません",
          "Sesión de Antigravity expirada — los límites no se pueden actualizar",
          "Session Antigravity expirée — les limites ne s'actualisent pas",
          "Sessão do Antigravity expirada — não dá para atualizar os limites")
    }
    var antigravityAuthExpiredHint: String {
        t("인증 토큰이 만료됐어요. 다시 시도하거나, Antigravity IDE 를 한 번 실행하면 자동 갱신됩니다.",
          "The auth token expired. Retry, or run Antigravity IDE once to refresh automatically.",
          "認証トークンの期限が切れました。再試行するか、Antigravity IDE を一度実行すると自動更新されます。",
          "El token de autenticación expiró. Reinténtalo, o ejecuta Antigravity IDE una vez para actualizarlo automáticamente.",
          "Le jeton d'authentification a expiré. Réessaie, ou lance Antigravity IDE une fois pour actualiser automatiquement.",
          "O token de autenticação expirou. Tente de novo, ou abra o Antigravity IDE uma vez para atualizar automaticamente.")
    }

    // MARK: 업데이트 알림
    func updateAvailable(_ version: String, current: String) -> String {
        t("🆕 v\(version) 사용 가능 (현재 \(current))",
          "🆕 v\(version) available (you have \(current))",
          "🆕 v\(version) が利用可能（現在 \(current)）",
          "🆕 v\(version) disponible (tienes \(current))",
          "🆕 v\(version) disponible (tu as \(current))",
          "🆕 v\(version) disponível (você tem \(current))")
    }
    var updateButton: String { t("업데이트 방법", "How to update", "更新方法", "Cómo actualizar") }
    var updateHowToTitle: String { t("소스에서 다시 빌드", "Rebuild from source", "ソースから再ビルド", "Reconstruir desde el código") }
    var updateHowToBody: String { t("이 포크는 바이너리를 배포하지 않습니다(Apple 공증 없이 내려받은 앱은 Gatekeeper 가 막습니다). 아래를 실행해 업데이트하세요.", "This fork ships no binaries — without Apple notarisation a downloaded build is blocked by Gatekeeper. Run these to update.", "このフォークはバイナリを配布しません（Apple の公証がないダウンロード版は Gatekeeper に阻まれます）。以下を実行して更新してください。", "Este fork no distribuye binarios — sin la certificación de Apple, una descarga queda bloqueada por Gatekeeper. Ejecuta esto para actualizar.") }
    var updateCopyCommands: String { t("명령 복사", "Copy commands", "コマンドをコピー", "Copiar comandos") }
    var updateReleaseNotes: String { t("릴리스 노트", "Release notes", "リリースノート", "Notas de la versión") }
    var updateLater: String { t("나중에", "Later", "後で", "Más tarde", "Plus tard", "Depois") }
    var updating: String { t("업데이트 중…", "Updating…", "更新中…", "Actualizando…", "Mise à jour…", "Atualizando…") }
    var updateSectionTitle: String { t("업데이트", "Updates", "アップデート", "Actualizaciones", "Mises à jour", "Atualizações") }
    var updateNotificationsLabel: String { t("업데이트 알림", "Update notifications", "アップデート通知", "Notificaciones de actualización", "Notifications de mise à jour", "Notificações de atualização") }
    var checkForUpdatesLabel: String { t("업데이트 확인", "Check for updates", "アップデートを確認", "Buscar actualizaciones", "Rechercher des mises à jour", "Buscar atualizações") }
    var checkNowButton: String { t("지금 확인", "Check now", "今すぐ確認", "Comprobar ahora", "Vérifier maintenant", "Buscar agora") }
    func updateFound(_ version: String) -> String { t("새 버전 v\(version) 있어요", "Version \(version) is available", "バージョン \(version) が利用可能です", "La versión \(version) está disponible", "La version \(version) est disponible", "A versão \(version) está disponível") }
    func upToDate(_ version: String) -> String { t("최신 버전이에요 (v\(version))", "You're on the latest (v\(version))", "最新です (v\(version))", "Tienes la última versión (v\(version))", "Tu as la dernière version (v\(version))", "Você está na última versão (v\(version))") }

    // MARK: 알림
    var notifCritical: String { t("한도 임박", "Limit imminent", "上限切迫", "Límite inminente", "Limite imminente", "Limite iminente") }
    var notifWarning: String { t("한도 경고", "Limit warning", "上限警告", "Aviso de límite", "Alerte de limite", "Aviso de limite") }
    func notifBody(_ name: String, _ percent: String) -> String {
        t("\(name) 한도 \(percent) 사용", "\(name) at \(percent)", "\(name) 上限 \(percent) 使用", "\(name) al \(percent)", "\(name) à \(percent)", "\(name) em \(percent)")
    }
    var claudeFiveHour: String { t("Claude 5시간 세션", "Claude 5-hour session", "Claude 5時間セッション", "Sesión de 5 horas de Claude", "Session de 5 h de Claude", "Sessão de 5 horas do Claude") }
    var claudeWeekly: String { t("Claude 주간", "Claude weekly", "Claude 週間", "Semanal de Claude", "Claude hebdo", "Semanal do Claude") }
    var codexPersonalLimit: String { t("Codex 개인 한도", "Codex personal limit", "Codex 個人上限", "Límite personal de Codex", "Limite personnelle Codex", "Limite pessoal do Codex") }

    // MARK: 가방 / 아이템
    var bag: String { t("가방", "Bag", "バッグ", "Bolsa", "Sac", "Bolsa") }
    var bagEmptyTitle: String { t("아직 가방이 비어있어요!", "Your bag is empty!", "バッグはまだ空っぽです！", "¡Tu bolsa todavía está vacía!", "Ton sac est encore vide !", "Sua bolsa ainda está vazia!") }
    var useItem: String { t("사용하기", "Use", "つかう", "Usar", "Utiliser", "Usar") }
    var use: String { t("사용", "Use", "つかう", "Usar", "Utiliser", "Usar") }
    var cancel: String { t("취소", "Cancel", "キャンセル", "Cancelar", "Annuler", "Cancelar") }
    func useOnCurrent(_ name: String) -> String {
        t("\(name)에게 사용할까요?", "Use on \(name)?", "\(name) に使いますか？", "¿Usar en \(name)?", "Utiliser sur \(name) ?", "Usar em \(name)?")
    }
    var useAfterHatch: String { t("부화 후 사용할 수 있어요", "Usable after hatching", "孵化後に使えます", "Se puede usar después de eclosionar", "Utilisable après l'éclosion", "Dá para usar depois que chocar") }
    var useNeedsPokemon: String { t("사용할 포켓몬이 없어요", "No Pokémon to use it on", "使えるポケモンがいません", "No hay ningún Pokémon en quien usarlo") }
    /// 비타민은 대상(먹일 포켓몬)을 골라야 해서 가방이 아니라 PC 상세 화면에서 쓴다 — 가방 카드엔 이 안내만.
    var useFromPcDetail: String { t("PC에서 포켓몬을 골라 먹여요", "Feed it from a Pokémon's PC detail screen", "PCでポケモンを選んで与えます", "Dáselo desde la pantalla de detalle de un Pokémon en el PC") }

    /// 아이템 표시명 — species 처럼 공식 현지명.
    func itemName(_ kind: ItemKind) -> String {
        switch kind {
        case .rareCandy: return t("이상한 사탕", "Rare Candy", "ふしぎなアメ", "Caramelo Raro")
        case .mint:      return t("민트", "Mint", "ミント", "Menta")
        case .shinyCharm: return t("이로치 부적", "Shiny Charm", "ひかるおまもり", "Amuleto Iris")
        case .moveReroll: return t("기술 리롤러", "Move Reroller", "わざリローラー", "Recambiador de Movimientos")
        // 본가 공식 번역 명칭(PokéAPI /item/{name} names 기준) — species/move 처럼 하드코딩 없이 런타임
        // 조회하고 싶지만, 상점/가방 텍스트는 이 앱에서 상수 6종뿐이라 다른 아이템과 같은 방식을 따른다.
        case .hpUp:    return t("맥스업", "HP Up", "マックスアップ", "Más PS")
        case .protein: return t("타우린", "Protein", "タウリン", "Proteína")
        case .iron:    return t("사포닌", "Iron", "ブロムヘキシン", "Hierro")
        case .calcium: return t("리보플라빈", "Calcium", "リゾチウム", "Calcio")
        case .zinc:    return t("키토산", "Zinc", "キトサン", "Zinc")
        case .carbos:  return t("알칼로이드", "Carbos", "インドメタシン", "Carburante")
        case .bottlecapSilver: return t("은 병뚜껑", "Silver Bottle Cap", "ぎんのおうかん", "Tapón Plateado")
        case .bottlecapGold:   return t("금 병뚜껑", "Gold Bottle Cap", "きんのおうかん", "Tapón Dorado")
        case .destinyKnot: return t("빨간실", "Destiny Knot", "あかいいと", "Lazo Destino")
        case .everstone:   return t("변함없는돌", "Everstone", "かわらずのいし", "Piedra Eterna")
        case .dayCareSlot: return t("키우미집 두 번째 자리", "Second Day Care Slot", "育て屋の2つめの枠", "Segunda plaza de la Guardería")
        }
    }
    func itemDescription(_ kind: ItemKind) -> String {
        switch kind {
        case .rareCandy:
            let xp = TokenFormatter.compact(RareCandy.xp)   // 상수에서 파생(하드코딩 드리프트 방지)
            return t("현재 포켓몬의 경험치를 \(xp) 올려줘요.",
                     "Raises your Pokémon's EXP by \(xp).",
                     "ポケモンの経験値を\(xp)上げます。",
                     "Aumenta la experiencia de tu Pokémon en \(xp).")
        case .mint:
            return t("현재 포켓몬의 성격을 랜덤으로 바꿔줘요.",
                     "Randomly changes your Pokémon's nature.",
                     "ポケモンのせいかくをランダムに変えます。",
                     "Cambia aleatoriamente la naturaleza de tu Pokémon.")
        case .shinyCharm:
            return t("보유하면 이로치 포켓몬이 태어날 확률이 올라가요.",
                     "While owned, raises the chance of hatching a shiny.",
                     "持っていると色違いが生まれる確率が上がります。",
                     "Mientras lo tengas, aumenta la probabilidad de que nazca un Pokémon variocolor.")
        case .moveReroll:
            return t("현재 포켓몬의 4기술을 지금 배울 수 있는 기술 중에서 랜덤으로 다시 뽑아요.",
                     "Rerolls your Pokémon's 4 moves from the moves it can currently learn.",
                     "ポケモンの4つのわざを、今覚えられるわざの中からランダムに選び直します。",
                     "Vuelve a sortear los 4 movimientos de tu Pokémon entre los que puede aprender ahora.")
        case .hpUp, .protein, .iron, .calcium, .zinc, .carbos:
            let ev = Vitamin.evGain
            let stat = vitaminStatName(kind)
            return t("PC 상세 화면에서 원하는 포켓몬에게 먹여 \(stat) 노력치(EV)를 \(ev) 올려요.",
                     "Feed it to any Pokémon from its PC detail screen to raise its \(stat) EVs by \(ev).",
                     "PC詳細画面で好きなポケモンに与えて\(stat)の努力値(EV)を\(ev)上げます。",
                     "Dáselo a un Pokémon desde su pantalla de detalle en el PC para subir sus EVs de \(stat) en \(ev).")
        case .bottlecapSilver:
            return t("PC 상세 화면에서 포켓몬 1마리와 스탯 1개를 골라 하이퍼트레이닝을 시작해요. 진짜 개체값은 그대로 두고, 완료되면 그 스탯만 최댓값으로 보정돼요.",
                     "Start Hyper Training from a Pokémon's PC detail screen — pick this Pokémon and one stat. The real IV never changes; once it finishes, that stat is shown at its maximum instead.",
                     "PC詳細画面でポケモン1匹とステータス1つを選んでハイパートレーニングを開始します。本当の個体値は変わらず、完了するとそのステータスだけ最大値で表示されます。",
                     "Inicia el Hiperentrenamiento desde la pantalla de detalle del Pokémon — elige este Pokémon y una estadística. El IV real nunca cambia; al terminar, esa estadística se muestra al máximo.")
        case .bottlecapGold:
            return t("은 병뚜껑과 같지만 6개 스탯 전부를 한 번에 하이퍼트레이닝해요.",
                     "Same as the Silver Bottle Cap, but Hyper Trains all six stats at once.",
                     "ぎんのおうかんと同じですが、6つのステータス全てを一度にハイパートレーニングします。",
                     "Igual que el Tapón Plateado, pero Hiperentrena las seis estadísticas a la vez.")
        case .destinyKnot:
            let knot = DayCare.destinyKnotInheritedIVCount, normal = DayCare.inheritedIVCount
            return t("키우미집에 맡길 때 함께 쓰면 아기가 부모의 개체값을 \(normal)개 대신 \(knot)개 물려받아요.",
                     "Attach it when dropping off at the Day Care: the baby copies \(knot) of its parents' IVs instead of \(normal).",
                     "育て屋に預けるときに使うと、子どもが親の個体値を\(normal)つではなく\(knot)つ受け継ぎます。",
                     "Úsalo al dejar una pareja en la Guardería: la cría copia \(knot) IVs de sus padres en vez de \(normal).")
        case .everstone:
            return t("키우미집에 맡길 때 부모 한 마리에게 쓰면 아기가 그 부모의 성격을 물려받아요.",
                     "Give it to one parent when dropping off at the Day Care: the baby gets that parent's nature.",
                     "育て屋に預けるときに親の1匹に使うと、子どもがその親のせいかくを受け継ぎます。",
                     "Dáselo a uno de los padres al dejarlos en la Guardería: la cría hereda su naturaleza.")
        case .dayCareSlot:
            return t("키우미집 자리를 하나 더 열어 알 두 개를 동시에 키울 수 있어요.",
                     "Opens a second Day Care slot, so two eggs can incubate at once.",
                     "育て屋の枠をもう1つ開けて、タマゴを2つ同時に育てられます。",
                     "Abre una segunda plaza en la Guardería para incubar dos huevos a la vez.")
        }
    }
    /// itemDescription 에서 쓰는 스탯 이름 — pcStats* 라벨(HP/공격/…)을 그대로 재사용.
    private func vitaminStatName(_ kind: ItemKind) -> String {
        switch kind {
        case .hpUp: return statHP
        case .protein: return statAttack
        case .iron: return statDefense
        case .calcium: return statSpecialAttack
        case .zinc: return statSpecialDefense
        case .carbos: return statSpeed
        default: return ""
        }
    }
    /// 가방 사용 컨트롤의 효과 힌트 — 민트("성격 랜덤 변경", 사탕의 "+XP" 자리).
    var mintEffectHint: String { t("성격 랜덤 변경", "Random nature", "せいかくランダム変更", "Naturaleza aleatoria", "Nature aléatoire", "Natureza aleatória") }
    var moveRerollEffectHint: String { t("기술 랜덤 재추첨", "Random moveset reroll", "わざをランダムに再抽選", "Sorteo aleatorio de movimientos") }

    // MARK: 상점 (재화 = 사용한 토큰)
    var shop: String { t("상점", "Shop", "ショップ", "Tienda", "Boutique", "Loja") }
    var spendableTokens: String { t("쓸 수 있는 토큰", "Spendable tokens", "使えるトークン", "Tokens disponibles", "Tokens disponibles", "Tokens disponíveis") }
    var shopHint: String { t("사용한 토큰으로 아이템을 살 수 있어요.", "Spend the tokens you've used on items.", "使ったトークンでアイテムを購入できます。", "Usa los tokens que has consumido para comprar objetos.") }
    // 상점 카테고리 — 탭하면 그 그룹으로 들어간다.
    var shopGroupItems: String { t("아이템", "Items", "アイテム", "Objetos") }
    var shopGroupItemsHint: String { t("이상한 사탕 · 민트 · 이로치 부적", "Rare Candy · Mint · Shiny Charm", "ふしぎなアメ・ミント・ひかるおまもり", "Caramelo Raro · Menta · Amuleto Iris") }
    var shopGroupVitamins: String { t("비타민", "Vitamins", "栄養ドリンク", "Vitaminas") }
    var shopGroupVitaminsHint: String { t("노력치(EV)를 올리는 아이템 6종", "6 items that raise EVs", "努力値(EV)を上げるアイテム6種", "6 objetos que suben los EVs") }
    var shopGroupEggs: String { t("알", "Eggs", "タマゴ", "Huevos") }
    var shopGroupEggsHint: String { t("새 알로 부화를 다시 시작해요", "Start hatching a new egg", "新しいタマゴで孵化をやり直します", "Empieza a eclosionar un huevo nuevo") }
    var buy: String { t("구매", "Buy", "購入", "Comprar", "Acheter", "Comprar") }
    func buyConfirm(_ name: String) -> String { t("\(name) 구매할까요?", "Buy \(name)?", "\(name) を購入しますか？", "¿Comprar \(name)?", "Acheter \(name) ?", "Comprar \(name)?") }
    var notEnoughTokens: String { t("토큰이 부족해요", "Not enough tokens", "トークンが足りません", "No tienes suficientes tokens", "Pas assez de tokens", "Tokens insuficientes") }
    func ownedCount(_ n: Int) -> String { t("보유 ×\(n)", "Owned ×\(n)", "所持 ×\(n)", "En posesión ×\(n)", "Possédés ×\(n)", "Você tem ×\(n)") }
    var shopPriceLabel: String { t("가격", "Price", "価格", "Precio", "Prix", "Preço") }
    var ownedAlready: String { t("보유 중", "Owned", "所持済み", "En posesión", "Possédé", "Já tem") }
    var shinyCharmEffectHint: String { t("이로치 확률 ↑ · 적용 중", "Shiny rate ↑ · active", "色違い率↑ · 適用中", "Prob. variocolor ↑ · activo") }
    // 지역 필터 — 알 후보 풀을 한 세대로 제한(즉시 적용되는 상시 선호도, eggTier 처럼 구매 소비 아님).
    var eggRegionLabel: String { t("지역", "Region", "地方", "Región") }
    var eggRegionAll: String { t("전체", "All", "すべて", "Todas") }
    /// 상한(하나/5세대)이 스프라이트 지원 범위 때문이라는 걸 고르는 순간 알려준다 — 빠진 선택지로
    /// 나중에 발견하게 두지 않는다.
    var eggRegionHint: String {
        t("알 후보를 한 지역으로 좁혀요. 하나(5세대)까지만 지원돼요 — 애니메이션 스프라이트가 거기까지만 있어요.",
          "Narrows which Pokémon can hatch to one region. Supports up to Unova (Gen 5) — that's as far as the animated sprites go.",
          "孵化候補を1つの地方に絞ります。イッシュ(第5世代)まで対応 — アニメーションスプライトの範囲までです。",
          "Limita qué Pokémon pueden nacer a una sola región. Compatible hasta Teselia (Gen 5) — hasta donde llegan los sprites animados.")
    }
    func regionLabel(_ r: Region) -> String {
        switch r {
        case .kanto:  return t("관동", "Kanto", "カントー", "Kanto")
        case .johto:  return t("성도", "Johto", "ジョウト", "Johto")
        case .hoenn:  return t("호연", "Hoenn", "ホウエン", "Hoenn")
        case .sinnoh: return t("신오", "Sinnoh", "シンオウ", "Sinnoh")
        case .unova:  return t("하나", "Unova", "イッシュ", "Teselia")
        }
    }
    // 알 (리롤) — tier = 보증 등급 하한(nil = 보증 없는 기본 알).
    // 이름은 `rarityLabel(r) + " 알"` 식 조합으로 만들지 않는다: 한국어·영어는 맞아떨어져도 일본어에서
    // 조사가 어긋난다(レアのタマゴ vs 자연스러운 レアなタマゴ). 세 언어를 명시 트리플로 적는다.
    func eggName(_ tier: Rarity?) -> String {
        switch tier {
        case nil, .common?: return t("포켓몬 알", "Pokémon Egg", "ポケモンのタマゴ", "Huevo Pokémon", "Œuf Pokémon", "Ovo Pokémon")
        case .uncommon?:  return t("고급 알", "Uncommon Egg", "アンコモンのタマゴ", "Huevo poco común", "Œuf peu commun", "Ovo incomum")
        case .rare?:      return t("희귀 알", "Rare Egg", "レアのタマゴ", "Huevo raro", "Œuf rare", "Ovo raro")
        case .legendary?: return t("전설 알", "Legendary Egg", "でんせつのタマゴ", "Huevo legendario", "Œuf légendaire", "Ovo lendário")   // 미판매(FreshEgg.shopTiers)
        }
    }
    func eggDescription(_ tier: Rarity?) -> String {
        guard let tier, tier != .common else {
            return t("지금 포켓몬은 PC로 보내고 새 알의 부화를 시작해요.",
                     "Move your current Pokémon to your PC and start trying to hatch a new one.",
                     "いまのポケモンをPCに送って、新しいタマゴの孵化を始めます。",
                     "Mueve tu Pokémon actual al PC y empieza a intentar eclosionar uno nuevo.")
        }
        let r = rarityLabel(tier)
        return t("지금 포켓몬은 PC로 보내고 \(r) 이상이 확정인 알의 부화를 시작해요.",
                 "Move your current Pokémon to your PC and start trying to hatch one guaranteed \(r) or better.",
                 "いまのポケモンをPCに送って、\(r) 以上が確定のタマゴの孵化を始めます。",
                 "Mueve tu Pokémon actual al PC y empieza a intentar eclosionar uno garantizado de \(r) o superior.")
    }
    /// 인큐베이션 중 표시하는 보증 배지 — 어떤 알을 품고 있는지 한 줄로.
    func eggGuaranteeHint(_ tier: Rarity) -> String {
        let r = rarityLabel(tier)
        return t("\(r) 이상 확정", "\(r) or better", "\(r) 以上確定", "\(r) o superior garantizado", "\(r) ou mieux garanti", "\(r) ou melhor garantido")
    }
    func eggConfirm(_ monName: String, _ eggName: String) -> String {
        t("\(monName)을(를) PC로 보내고 \(eggName)(으)로 바꿀까요? (\(monName)은 잃지 않아요)",
          "Move \(monName) to your PC and start the \(eggName)? (you keep \(monName))",
          "\(monName) をPCに送って \(eggName) にしますか？（\(monName) は失いません）",
          "¿Mover a \(monName) a tu PC y empezar \(eggName)? (conservas a \(monName))")
    }

    // MARK: Day Care (doc: specs/2026-10-21-day-care.md)
    var dayCareTitle: String { t("키우미집", "Day Care", "育て屋", "Guardería") }
    var dayCareHint: String {
        t("궁합이 맞는 포켓몬 두 마리를 맡기면, 토큰을 쓰는 동안 알이 자라요. 훈련 중인 포켓몬의 성장은 그대로예요.",
          "Leave two compatible Pokémon here. Their egg grows as you use tokens, and your training Pokémon keeps all its growth.",
          "相性のいいポケモンを2匹預けると、トークンを使うあいだにタマゴが育ちます。育成中のポケモンの成長はそのままです。",
          "Deja aquí dos Pokémon compatibles. Su huevo crece mientras usas tokens, y tu Pokémon en entrenamiento no pierde crecimiento.")
    }
    func dayCareSlotLabel(_ n: Int) -> String { t("\(n)번 자리", "Slot \(n)", "\(n)つめの枠", "Plaza \(n)") }
    var dayCareEmpty: String { t("비어 있어요", "Empty", "空き", "Vacía") }
    var dayCareDropOffPair: String { t("두 마리 맡기기", "Drop off a pair", "2匹預ける", "Dejar una pareja") }
    func dayCareSecondSlotHint(_ price: String) -> String {
        t("상점에서 두 번째 자리를 살 수 있어요 (\(price))", "Buy a second slot in the shop (\(price))",
          "ショップで2つめの枠を買えます（\(price)）", "Compra una segunda plaza en la tienda (\(price))")
    }
    var dayCareIncubating: String { t("알을 키우는 중", "Incubating", "タマゴを育成中", "Incubando") }
    func dayCareProgressLabel(_ done: String, _ total: String) -> String { "\(done) / \(total)" }
    var dayCareCancelAction: String { t("데려가기", "Take them back", "引き取る", "Recogerlos") }
    func dayCareCancelConfirm(_ fee: String) -> String {
        t("두 마리를 데려갈까요? 진행이 사라지고 맡긴 비용 \(fee)은(는) 돌려받지 못해요.",
          "Take both Pokémon back? Progress is lost and the \(fee) fee isn't refunded.",
          "2匹を引き取りますか？進行は失われ、預け料 \(fee) は戻りません。",
          "¿Recoger a los dos Pokémon? Se pierde el progreso y la tarifa de \(fee) no se devuelve.")
    }
    var dayCareEggReady: String { t("알이 준비됐어요!", "Egg ready!", "タマゴができました！", "¡Huevo listo!") }
    var dayCareHatchAction: String { t("이 알 부화시키기", "Hatch this egg", "このタマゴをかえす", "Eclosionar este huevo") }
    func dayCareHatchConfirm(_ monName: String) -> String {
        t("\(monName)을(를) PC로 보내고 이 알을 부화시킬까요?", "Move \(monName) to your PC and hatch this egg?",
          "\(monName) をPCに送って、このタマゴをかえしますか？", "¿Mover a \(monName) al PC y eclosionar este huevo?")
    }
    var dayCareHatchBlocked: String {
        t("지금 알을 먼저 부화시킨 뒤 다시 시도해 주세요.", "Hatch your current egg first, then try again.",
          "いまのタマゴを先にかえしてから、もう一度試してください。", "Primero eclosiona tu huevo actual y vuelve a intentarlo.")
    }
    var dayCareDiscardAction: String { t("알 버리기", "Discard egg", "タマゴを手放す", "Desechar huevo") }
    var dayCareDiscardConfirm: String { t("이 알은 사라져요. 버릴까요?", "This egg will be lost. Discard it?", "このタマゴは失われます。手放しますか？", "Este huevo se perderá. ¿Desecharlo?") }
    var dayCarePickTitle: String { t("포켓몬 두 마리 고르기", "Pick two Pokémon", "ポケモンを2匹選ぶ", "Elige dos Pokémon") }
    var dayCarePickHint: String {
        t("훈련 중인 포켓몬은 맡길 수 없어요.", "Your training Pokémon can't be left here.",
          "育成中のポケモンは預けられません。", "Tu Pokémon en entrenamiento no se puede dejar aquí.")
    }
    var dayCareChecking: String { t("궁합 확인 중…", "Checking…", "相性を確認中…", "Comprobando…") }
    var dayCareDataUnavailable: String {
        t("종 정보를 불러오지 못했어요. 온라인에서 다시 시도해 주세요.", "Couldn't load species data. Try again when you're online.",
          "種の情報を読み込めませんでした。オンラインで再度お試しください。", "No se pudieron cargar los datos. Inténtalo de nuevo con conexión.")
    }
    func dayCareCompatibility(_ c: DayCare.Compatibility) -> String {
        switch c {
        case .compatible: return t("알을 낳을 수 있어요", "These two can make an egg", "タマゴができます", "Pueden tener un huevo")
        case .sameMon: return t("서로 다른 두 마리를 골라 주세요", "Pick two different Pokémon", "別々の2匹を選んでください", "Elige dos Pokémon distintos")
        case .undiscovered: return t("알을 낳을 수 없는 포켓몬이 있어요", "One of these can't make eggs", "タマゴができないポケモンがいます", "Uno de ellos no puede tener huevos")
        case .bothDitto: return t("메타몽끼리는 알을 낳지 못해요", "Two Ditto can't make an egg", "メタモン同士ではタマゴができません", "Dos Ditto no pueden tener un huevo")
        case .noSharedEggGroup: return t("알 그룹이 겹치지 않아요", "They don't share an egg group", "タマゴグループが合いません", "No comparten grupo huevo")
        case .genderMismatch: return t("수컷과 암컷이어야 해요 (또는 한 마리가 메타몽)", "They need to be a male and a female (or one Ditto)",
                                       "オスとメスが必要です（または片方がメタモン）", "Deben ser macho y hembra (o uno Ditto)")
        }
    }
    /// Short reason for a picker row's trailing edge — the full sentence is in its tooltip.
    func dayCareCompatibilityShort(_ c: DayCare.Compatibility) -> String {
        switch c {
        case .compatible: return t("궁합 좋음", "Compatible", "相性よし", "Compatibles")
        case .sameMon: return ""
        case .undiscovered: return t("알을 못 낳아요", "No eggs", "タマゴ不可", "Sin huevos")
        case .bothDitto: return t("메타몽끼리", "Two Ditto", "メタモン同士", "Dos Ditto")
        case .noSharedEggGroup: return t("그룹이 달라요", "No shared group", "グループ違い", "Otro grupo")
        case .genderMismatch: return t("성별이 안 맞아요", "Same gender", "性別が合わない", "Mismo género")
        }
    }
    var dayCarePickPartner: String { t("짝을 골라 주세요", "Pick a partner", "相手を選んでください", "Elige pareja") }
    var dayCareEggGroupsLabel: String { t("알 그룹", "Egg groups", "タマゴグループ", "Grupos huevo") }
    /// Official egg group names, keyed by PokéAPI slug.
    func eggGroupName(_ slug: String) -> String {
        switch slug {
        case "monster": return t("괴수", "Monster", "かいじゅう", "Monstruo")
        case "water1": return t("수중1", "Water 1", "すいちゅう1", "Agua 1")
        case "water2": return t("수중2", "Water 2", "すいちゅう2", "Agua 2")
        case "water3": return t("수중3", "Water 3", "すいちゅう3", "Agua 3")
        case "bug": return t("벌레", "Bug", "むし", "Bicho")
        case "flying": return t("비행", "Flying", "ひこう", "Volador")
        case "ground": return t("육상", "Field", "りくじょう", "Campo")
        case "fairy": return t("요정", "Fairy", "ようせい", "Hada")
        case "plant": return t("식물", "Grass", "しょくぶつ", "Planta")
        case "humanshape": return t("인간형", "Human-Like", "ひとがた", "Humanoide")
        case "mineral": return t("광물", "Mineral", "こうぶつ", "Mineral")
        case "indeterminate": return t("부정형", "Amorphous", "ふていけい", "Amorfo")
        case "ditto": return t("메타몽", "Ditto", "メタモン", "Ditto")
        case "dragon": return t("드래곤", "Dragon", "ドラゴン", "Dragón")
        case "no-eggs": return t("미발견", "Undiscovered", "タマゴみはっけん", "Desconocido")
        default: return slug
        }
    }
    func dayCareDropOffResult(_ r: DayCareDropOffResult) -> String? {
        switch r {
        case .droppedOff: return nil
        case .slotUnavailable: return t("이 자리는 비어 있지 않아요", "That slot isn't free", "この枠は空いていません", "Esa plaza no está libre")
        case .invalidParent: return t("PC에 있는 서로 다른 두 마리를 골라 주세요", "Pick two different benched Pokémon", "PCにいる別々の2匹を選んでください", "Elige dos Pokémon distintos del PC")
        case .notEnoughTokens: return notEnoughTokens
        case .missingItem: return t("가방에 그 아이템이 없어요", "That item isn't in your bag", "そのアイテムがバッグにありません", "Ese objeto no está en tu mochila")
        case .dataUnavailable: return dayCareDataUnavailable
        case .incompatible(let c): return dayCareCompatibility(c)
        }
    }
    func dayCareFee(_ fee: String) -> String { t("맡기는 비용 \(fee)", "Fee \(fee)", "預け料 \(fee)", "Tarifa \(fee)") }
    var dayCareDropOffAction: String { t("맡기기", "Drop off", "預ける", "Dejar") }
    func dayCareDestinyKnotToggle(_ n: Int) -> String {
        t("빨간실 사용 (개체값 \(n)개)", "Attach Destiny Knot (\(n) IVs)", "あかいいとを使う（個体値\(n)つ）", "Usar Lazo Destino (\(n) IVs)")
    }
    var dayCareEverstoneLabel: String { itemName(.everstone) }
    var dayCareEverstoneNone: String { t("사용 안 함", "None", "使わない", "Ninguno") }
    var dayCareAtDayCare: String { t("키우미집에 맡김", "At the Day Care", "育て屋に預け中", "En la Guardería") }
    var dayCareLockedHint: String {
        t("알이 준비될 때까지 훈련·교환·아이템 사용을 할 수 없어요.", "Can't train, trade or take items until the egg is ready.",
          "タマゴができるまで育成・交換・アイテム使用はできません。", "No puede entrenar, intercambiarse ni usar objetos hasta que el huevo esté listo.")
    }
    var dayCareEggReadyBanner: String { t("키우미집 알이 준비됐어요", "Your Day Care egg is ready", "育て屋のタマゴができました", "Tu huevo de la Guardería está listo") }
    var dayCareEggHint: String { t("키우미집 알", "Day Care egg", "育て屋のタマゴ", "Huevo de la Guardería") }
    var useFromDayCare: String { t("키우미집에서 맡길 때 써요", "Used when dropping off at the Day Care", "育て屋に預けるときに使います", "Se usa al dejar una pareja en la Guardería") }
    func genderLabel(_ g: Gender) -> String {
        switch g {
        case .male: return t("수컷", "Male", "オス", "Macho")
        case .female: return t("암컷", "Female", "メス", "Hembra")
        case .genderless: return t("성별 없음", "Genderless", "性別不明", "Sin género")
        }
    }
    var notifDayCareReadyTitle: String { t("🥚 키우미집 알이 준비됐어요!", "🥚 Your Day Care egg is ready!", "🥚 育て屋のタマゴができました！", "🥚 ¡Tu huevo de la Guardería está listo!") }
    func notifDayCareReadyBody(_ name: String) -> String {
        t("\(name)의 알이 기다리고 있어요. PC의 키우미집에서 부화시켜 주세요.",
          "A \(name) egg is waiting. Hatch it from the Day Care in your PC.",
          "\(name) のタマゴが待っています。PCの育て屋からかえしてあげましょう。",
          "Un huevo de \(name) te espera. Eclosiónalo desde la Guardería en tu PC.")
    }

    // MARK: 사탕 획득 알림 ("왜 받는지" = 토큰 한도를 다 채운 수고에 대한 보상)
    func notifCandyTitle(item: String, count: Int) -> String {
        t("🍬 \(item) \(count)개를 받았어요!",
          "🍬 You got \(count)× \(item)!",
          "🍬 \(item)を\(count)個もらいました！",
          "🍬 ¡Has recibido \(count)× \(item)!",
          "🍬 Tu as reçu \(count)× \(item) !",
          "🍬 Você ganhou \(count)× \(item)!")
    }
    func notifCandyBody(window: String) -> String {
        t("\(window) 토큰 한도를 다 채웠어요. 열심히 쓴 만큼 사탕을 드려요 — 포켓몬에게 써서 진화시켜 보세요!",
          "You maxed out your \(window) token limit. A treat for the effort — use it to evolve your Pokémon!",
          "\(window)のトークン上限を使い切りました。がんばったごほうびです — ポケモンに使って進化させよう！",
          "Has agotado tu límite de tokens \(window). Un premio por el esfuerzo — ¡úsalo para evolucionar a tu Pokémon!",
          "Tu as atteint ta limite de tokens \(window). Une récompense pour l'effort — utilise-la pour faire évoluer ton Pokémon !",
          "Você esgotou seu limite de tokens — \(window). Você merece um agrado: use no seu Pokémon para evoluir!")
    }
}
