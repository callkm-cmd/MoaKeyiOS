import Foundation

public enum VowelDir: String, CaseIterable, Codable, Hashable {
    case R, L, U, D, UL, UR, DL, DR

    public var isDiagonal: Bool {
        switch self {
        case .UL, .UR, .DL, .DR: return true
        default: return false
        }
    }

    public var nominalCenter: Double {
        switch self {
        case .R:  return 0
        case .L:  return 180
        case .U:  return -90
        case .D:  return 90
        case .UL: return -135
        case .UR: return -45
        case .DL: return 135
        case .DR: return 45
        }
    }

    public var vowelLabel: String {
        switch self {
        case .R:  return "ㅏ"
        case .L:  return "ㅓ"
        case .U:  return "ㅗ"
        case .D:  return "ㅜ"
        case .UL: return "ㅣ"
        case .UR: return "ㅣ"
        case .DL: return "ㅡ"
        case .DR: return "ㅡ"
        }
    }

    public var arrow: String {
        switch self {
        case .R:  return "→"
        case .L:  return "←"
        case .U:  return "↑"
        case .D:  return "↓"
        case .UL: return "↖"
        case .UR: return "↗"
        case .DL: return "↙"
        case .DR: return "↘"
        }
    }

    public var unitVector: (Double, Double) {
        switch self {
        case .R:  return (1, 0)
        case .L:  return (-1, 0)
        case .U:  return (0, -1)
        case .D:  return (0, 1)
        case .UR: return (0.7071, -0.7071)
        case .UL: return (-0.7071, -0.7071)
        case .DR: return (0.7071, 0.7071)
        case .DL: return (-0.7071, 0.7071)
        }
    }
}

public struct VowelCone: Codable, Equatable {
    public var offset: Double
    public var width: Double

    public init(offset: Double, width: Double) {
        self.offset = offset
        self.width = width
    }
}

public enum MoaPreset: String, CaseIterable, Codable {
    case samsungDefault = "samsung_default"
    case samsungPair = "samsung_pair"
    case samsungRight = "samsung_right"
    case samsungLeft = "samsung_left"
    case balanced = "balanced"

    public var displayName: String {
        switch self {
        case .samsungDefault: return "삼성 순정 비대칭"
        case .samsungPair:    return "대각선 한 쌍 (↖ㅣ·↘ㅡ)"
        case .samsungRight:   return "오른손 엄지"
        case .samsungLeft:    return "왼손 엄지"
        case .balanced:       return "균등 8방향"
        }
    }

    public var defaultCones: [String: VowelCone] {
        switch self {
        case .samsungDefault:
            return [
                "R": VowelCone(offset: -3, width: 52),
                "L": VowelCone(offset: -2, width: 50),
                "U": VowelCone(offset: 3, width: 52),
                "D": VowelCone(offset: 0, width: 50),
                "UL": VowelCone(offset: 0, width: 36),
                "UR": VowelCone(offset: 0, width: 30),
                "DL": VowelCone(offset: -2, width: 34),
                "DR": VowelCone(offset: 0, width: 36)
            ]
        case .samsungPair:
            return [
                "R": VowelCone(offset: -8, width: 68),
                "L": VowelCone(offset: -8, width: 68),
                "U": VowelCone(offset: 8, width: 62),
                "D": VowelCone(offset: 8, width: 62),
                "UL": VowelCone(offset: 0, width: 44),
                "UR": VowelCone(offset: 0, width: 0),
                "DL": VowelCone(offset: 0, width: 0),
                "DR": VowelCone(offset: 0, width: 44)
            ]
        case .samsungRight:
            return [
                "R": VowelCone(offset: -3, width: 58),
                "L": VowelCone(offset: -2, width: 56),
                "U": VowelCone(offset: 3, width: 56),
                "D": VowelCone(offset: 0, width: 54),
                "UL": VowelCone(offset: 1, width: 34),
                "UR": VowelCone(offset: 0, width: 26),
                "DL": VowelCone(offset: -1, width: 30),
                "DR": VowelCone(offset: -1, width: 34)
            ]
        case .samsungLeft:
            return [
                "R": VowelCone(offset: 2, width: 50),
                "L": VowelCone(offset: 3, width: 50),
                "U": VowelCone(offset: -3, width: 52),
                "D": VowelCone(offset: 0, width: 46),
                "UL": VowelCone(offset: 0, width: 32),
                "UR": VowelCone(offset: 0, width: 42),
                "DL": VowelCone(offset: 0, width: 42),
                "DR": VowelCone(offset: 2, width: 38)
            ]
        case .balanced:
            return [
                "R": VowelCone(offset: 0, width: 45),
                "L": VowelCone(offset: 0, width: 45),
                "U": VowelCone(offset: 0, width: 45),
                "D": VowelCone(offset: 0, width: 45),
                "UL": VowelCone(offset: 0, width: 45),
                "UR": VowelCone(offset: 0, width: 45),
                "DL": VowelCone(offset: 0, width: 45),
                "DR": VowelCone(offset: 0, width: 45)
            ]
        }
    }
}

public enum MoaTheme: String, CaseIterable, Codable {
    case auto = "auto"
    case midnight = "midnight"
    case amoled = "amoled"
    case cream = "cream"
    case matcha = "matcha"
    case navy = "navy"
    case rose = "rose"

    public var displayName: String {
        switch self {
        case .auto:     return "시스템"
        case .midnight: return "미드나잇"
        case .amoled:   return "올블랙"
        case .cream:    return "크림"
        case .matcha:   return "말차"
        case .navy:     return "네이비"
        case .rose:     return "로즈"
        }
    }
}

public struct MoaSettings: Codable {
    public static let defaultQuickSymbols = ["!", "?", "~", "^", "()", "\"\"", "…", "ㅋ", "ㅎ", "ㅠ", "♡", "★", "·", "—", "→"]
    public static let pairSymbols: Set<String> = ["()", "\"\"", "''", "[]", "{}", "「」", "『』", "<>"]
    public static let consonantKeys = ["ALL", "ㅃ", "ㅉ", "ㄸ", "ㄲ", "ㅆ", "ㅂ", "ㅈ", "ㄷ", "ㄱ", "ㅅ", "ㅁ", "ㄴ", "ㅇ", "ㄹ", "ㅎ", "ㅋ", "ㅌ", "ㅊ", "ㅍ", "모음"]

    public var preset: MoaPreset = .samsungDefault
    public var globalCones: [String: VowelCone] = MoaPreset.samsungDefault.defaultCones
    public var consCones: [String: [String: VowelCone]] = [:]

    public var autoTuneEnabled: Bool = true
    public var perConsonantAutoTune: Bool = true
    public var learningRate: Double = 0.25
    public var autoTuneCount: Int = 0
    public var autoTuneLogs: [String] = []

    public var proMode: Bool = false              // 개고수 모드 (모음 키 숨김)
    public var oneHandMode: Bool = false
    public var showNumberRow: Bool = true
    public var doubleSpacePeriod: Bool = true
    public var dlurGuard: Bool = true
    public var fourWayOnly: Bool = false
    public var multitouchHandoff: Bool = true

    public var deadzone: Double = 20.0
    public var turnback: Double = 26.0
    public var diagWeight: Double = 1.32
    public var keyboardHeight: Double = 264.0
    public var sideSymbolWidth: Double = 0.62     // 양옆 특수기호 열 폭 비율 (0.25 ~ 1.00)
    public var showTuneDot: Bool = true           // 자음별 오토튜닝 완료 녹색 점 표시
    public var hapticLevel: Int = 2               // 0=off, 1=light, 2=medium, 3=heavy
    public var theme: MoaTheme = .auto            // 키보드 & 버튼 색상 테마
    public var soundEnabled: Bool = true          // 시스템 키보드 클릭음 조합

    public var quickSymbols: [String] = MoaSettings.defaultQuickSymbols

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        preset = try c.decodeIfPresent(MoaPreset.self, forKey: .preset) ?? .samsungDefault
        globalCones = try c.decodeIfPresent([String: VowelCone].self, forKey: .globalCones) ?? preset.defaultCones
        consCones = try c.decodeIfPresent([String: [String: VowelCone]].self, forKey: .consCones) ?? [:]
        autoTuneEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoTuneEnabled) ?? true
        perConsonantAutoTune = try c.decodeIfPresent(Bool.self, forKey: .perConsonantAutoTune) ?? true
        learningRate = try c.decodeIfPresent(Double.self, forKey: .learningRate) ?? 0.25
        autoTuneCount = try c.decodeIfPresent(Int.self, forKey: .autoTuneCount) ?? 0
        autoTuneLogs = try c.decodeIfPresent([String].self, forKey: .autoTuneLogs) ?? []
        proMode = try c.decodeIfPresent(Bool.self, forKey: .proMode) ?? false
        oneHandMode = try c.decodeIfPresent(Bool.self, forKey: .oneHandMode) ?? false
        showNumberRow = try c.decodeIfPresent(Bool.self, forKey: .showNumberRow) ?? true
        doubleSpacePeriod = try c.decodeIfPresent(Bool.self, forKey: .doubleSpacePeriod) ?? true
        dlurGuard = try c.decodeIfPresent(Bool.self, forKey: .dlurGuard) ?? true
        fourWayOnly = try c.decodeIfPresent(Bool.self, forKey: .fourWayOnly) ?? false
        multitouchHandoff = try c.decodeIfPresent(Bool.self, forKey: .multitouchHandoff) ?? true
        deadzone = try c.decodeIfPresent(Double.self, forKey: .deadzone) ?? 20.0
        turnback = try c.decodeIfPresent(Double.self, forKey: .turnback) ?? 26.0
        diagWeight = try c.decodeIfPresent(Double.self, forKey: .diagWeight) ?? 1.32
        keyboardHeight = try c.decodeIfPresent(Double.self, forKey: .keyboardHeight) ?? 264.0
        sideSymbolWidth = try c.decodeIfPresent(Double.self, forKey: .sideSymbolWidth) ?? 0.62
        showTuneDot = try c.decodeIfPresent(Bool.self, forKey: .showTuneDot) ?? true
        hapticLevel = try c.decodeIfPresent(Int.self, forKey: .hapticLevel) ?? 2
        theme = try c.decodeIfPresent(MoaTheme.self, forKey: .theme) ?? .auto
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        quickSymbols = try c.decodeIfPresent([String].self, forKey: .quickSymbols) ?? MoaSettings.defaultQuickSymbols
    }

    public func effectiveCone(consKey: String, dir: VowelDir) -> VowelCone {
        if consKey != "ALL", let cMap = consCones[consKey], let ov = cMap[dir.rawValue] {
            return ov
        }
        return globalCones[dir.rawValue] ?? VowelCone(offset: 0, width: 45)
    }

    public func hasConsOverride(_ consKey: String) -> Bool {
        guard consKey != "ALL", let cMap = consCones[consKey] else { return false }
        return !cMap.isEmpty
    }
}

public final class MoaConfigStore {
    public static let shared = MoaConfigStore()
    private let storageKey = "moakey_ios_settings_v3"

    public static var resolvedAppGroupID: String {
        // SideStore / AltStore injects the exact rewritten App Group ID into ALTAppGroups
        if let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String],
           let first = groups.first, !first.isEmpty {
            return first
        }
        // Fallback: check TeamID suffix on Bundle ID (e.g. com.moakey.ios.<TEAMID>[.keyboard])
        if let bid = Bundle.main.bundleIdentifier {
            let parts = bid.split(separator: ".")
            if parts.count >= 4 {
                let candidateTeam = String(parts[3])
                if candidateTeam != "keyboard" && candidateTeam.count >= 6 {
                    return "group.com.moakey.ios.shared.\(candidateTeam)"
                }
            }
        }
        return "group.com.moakey.ios.shared"
    }

    private var defaults: UserDefaults {
        let candidates = [Self.resolvedAppGroupID, "group.com.moakey.ios.shared"]
        for gid in candidates {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gid) != nil,
               let groupDefaults = UserDefaults(suiteName: gid) {
                return groupDefaults
            }
        }
        return UserDefaults.standard
    }

    public func load() -> MoaSettings {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(MoaSettings.self, from: data) else {
            return MoaSettings()
        }
        return decoded
    }

    public func save(_ settings: MoaSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: storageKey)
        }
    }

    public func exportJSON(_ settings: MoaSettings) -> String? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        guard let data = try? enc.encode(settings) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func importJSON(_ json: String) -> MoaSettings? {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(MoaSettings.self, from: data) else {
            return nil
        }
        save(decoded)
        return decoded
    }
}
