import Foundation

public struct DirectionResult {
    public let dir: VowelDir
    public let deg: Double
    public let snapped: Bool
}

public final class MoaGestureEngine {
    public static let gestureTable: [String: String] = [
        "R": "ㅏ", "R-L": "ㅐ", "R-L-R": "ㅑ", "R-L-R-L": "ㅒ",
        "L": "ㅓ", "L-R": "ㅔ", "L-R-L": "ㅕ", "L-R-L-R": "ㅖ",
        "U": "ㅗ", "U-D": "ㅚ", "U-D-U": "ㅛ", "U-R": "ㅘ", "U-R-L": "ㅙ", "U-R-DL": "ㅙ",
        "D": "ㅜ", "D-U": "ㅟ", "D-U-D": "ㅠ", "D-L": "ㅝ", "D-L-R": "ㅞ", "D-L-UR": "ㅞ",
        "DL": "ㅡ", "DR": "ㅡ",
        "DL-UR": "ㅢ", "DL-U": "ㅢ",
        "DR-UL": "ㅢ", "DR-U": "ㅢ",
        "UL": "ㅣ", "UR": "ㅣ"
    ]

    public var settings: MoaSettings

    // Backspace-and-Retype Auto-Tuning state
    private struct SwipeRecord {
        let cons: String
        let dir: VowelDir
        let deg: Double
        let time: TimeInterval
    }

    private struct MistakeRecord {
        let cons: String
        let wrongDir: VowelDir
        let wrongDeg: Double
        let deletedAt: TimeInterval
    }

    private struct PendingCorrection {
        let cons: String
        let wrongDir: VowelDir
        let wrongDeg: Double
        let intendedDir: VowelDir
    }

    private var lastSwipe: SwipeRecord?
    private var pendingMistake: MistakeRecord?
    private var pendingCorrection: PendingCorrection?
    private var confirmWorkItem: DispatchWorkItem?
    public var onAutoTuned: ((String) -> Void)?

    public init(settings: MoaSettings = MoaConfigStore.shared.load()) {
        self.settings = settings
    }

    public func reloadSettings() {
        self.settings = MoaConfigStore.shared.load()
    }

    public static func normalizeAngle(_ deg: Double) -> Double {
        return ((deg + 180).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) - 180
    }

    public static func circularDiff(_ a: Double, _ b: Double) -> Double {
        let d = (a - b + 540).truncatingRemainder(dividingBy: 360)
        return (d < 0 ? d + 360 : d) - 180
    }

    public func classifyDirection(dx: Double, dy: Double, consKey: String, applyDlurGuard: Bool? = nil) -> DirectionResult {
        let deg = atan2(dy, dx) * 180.0 / .pi
        if settings.fourWayOnly {
            if deg >= -45 && deg < 45 { return DirectionResult(dir: .R, deg: deg, snapped: false) }
            if deg >= 45 && deg < 135 { return DirectionResult(dir: .D, deg: deg, snapped: false) }
            if deg >= -135 && deg < -45 { return DirectionResult(dir: .U, deg: deg, snapped: false) }
            return DirectionResult(dir: .L, deg: deg, snapped: false)
        }

        let dlur = applyDlurGuard ?? settings.dlurGuard
        var bestDir: VowelDir = .R
        var bestScore = Double.infinity

        for d in VowelDir.allCases {
            let cone = settings.effectiveCone(consKey: consKey, dir: d)
            if cone.width < 4 { continue }
            let center = Self.normalizeAngle(d.nominalCenter + cone.offset)
            let halfW = cone.width / 2.0
            let effectiveHalf = (dlur && d.isDiagonal) ? (halfW * 0.78) : halfW
            let dist = abs(Self.circularDiff(deg, center))
            let score = dist / max(2.0, effectiveHalf)
            if score < bestScore {
                bestScore = score
                bestDir = d
            }
        }

        var snapped = false
        if dlur && !bestDir.isDiagonal {
            var rawDir = bestDir
            var rawBest = Double.infinity
            for d in VowelDir.allCases {
                let cone = settings.effectiveCone(consKey: consKey, dir: d)
                if cone.width < 4 { continue }
                let center = Self.normalizeAngle(d.nominalCenter + cone.offset)
                let score = abs(Self.circularDiff(deg, center)) / max(2.0, cone.width / 2.0)
                if score < rawBest {
                    rawBest = score
                    rawDir = d
                }
            }
            if rawDir.isDiagonal { snapped = true }
        }

        return DirectionResult(dir: bestDir, deg: deg, snapped: snapped)
    }

    public func resolveVowel(for segments: [VowelDir]) -> String? {
        guard !segments.isEmpty else { return nil }
        let key = segments.map { $0.rawValue }.joined(separator: "-")
        return Self.gestureTable[key]
    }

    // MARK: - Auto-Tuning (Backspace & Retype)
    public func recordBackspace() {
        guard settings.autoTuneEnabled else { return }
        let now = Date().timeIntervalSince1970

        if pendingCorrection != nil {
            confirmWorkItem?.cancel()
            confirmWorkItem = nil
            pendingCorrection = nil
        }

        if let last = lastSwipe, (now - last.time) < 4.5 {
            pendingMistake = MistakeRecord(cons: last.cons, wrongDir: last.dir, wrongDeg: last.deg, deletedAt: now)
            lastSwipe = nil
        }
    }

    public func recordCommittedSwipe(cons: String, dir: VowelDir, deg: Double) {
        guard settings.autoTuneEnabled else { return }
        let now = Date().timeIntervalSince1970

        if pendingCorrection != nil {
            finalizePendingCorrection()
        }

        if let m = pendingMistake, (now - m.deletedAt) < 5.0 {
            if cons == m.cons && dir != m.wrongDir {
                pendingCorrection = PendingCorrection(cons: m.cons, wrongDir: m.wrongDir, wrongDeg: m.wrongDeg, intendedDir: dir)
                pendingMistake = nil
                confirmWorkItem?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    self?.finalizePendingCorrection()
                }
                confirmWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.3, execute: work)
            } else {
                pendingMistake = nil
            }
        }

        lastSwipe = SwipeRecord(cons: cons, dir: dir, deg: deg, time: now)
    }

    public func recordNonSwipeCommit(isConsTap: Bool) {
        guard settings.autoTuneEnabled else { return }
        if pendingCorrection != nil {
            finalizePendingCorrection()
        }
        if !isConsTap {
            pendingMistake = nil
        }
    }

    private func ensureConsCone(cons: String, dir: VowelDir) -> VowelCone {
        if settings.consCones[cons] == nil { settings.consCones[cons] = [:] }
        if let existing = settings.consCones[cons]?[dir.rawValue] {
            return existing
        }
        let base = settings.globalCones[dir.rawValue] ?? VowelCone(offset: 0, width: 45)
        settings.consCones[cons]?[dir.rawValue] = base
        return base
    }

    private func finalizePendingCorrection() {
        confirmWorkItem?.cancel()
        confirmWorkItem = nil
        guard settings.autoTuneEnabled, !settings.fourWayOnly, let corr = pendingCorrection else { return }
        pendingCorrection = nil

        let useCons = settings.perConsonantAutoTune && corr.cons != "ALL"
        var intendedCone = useCons ? ensureConsCone(cons: corr.cons, dir: corr.intendedDir) : (settings.globalCones[corr.intendedDir.rawValue] ?? VowelCone(offset: 0, width: 45))
        var wrongCone = useCons ? ensureConsCone(cons: corr.cons, dir: corr.wrongDir) : (settings.globalCones[corr.wrongDir.rawValue] ?? VowelCone(offset: 0, width: 45))

        let lr = settings.learningRate
        let intendedCenter = Self.normalizeAngle(corr.intendedDir.nominalCenter + intendedCone.offset)
        let signedDiff = Self.circularDiff(corr.wrongDeg, intendedCenter)
        guard abs(signedDiff) <= 55 else { return }

        let offsetStep = max(-6.0, min(6.0, signedDiff * 0.25 * lr))
        let newOffset = max(-22.0, min(22.0, round(intendedCone.offset + offsetStep)))
        let widthExpand = max(2.0, min(10.0, round(8.0 * lr)))
        let newIntendedW = min(76.0, intendedCone.width + widthExpand)
        let widthShrink = max(2.0, min(8.0, round(6.0 * lr)))
        let newWrongW = wrongCone.width > 0 ? max(12.0, wrongCone.width - widthShrink) : 0

        let dOffset = Int(newOffset - intendedCone.offset)
        let dIntW = Int(newIntendedW - intendedCone.width)
        let dWrW = Int(newWrongW - wrongCone.width)

        intendedCone.offset = newOffset
        intendedCone.width = newIntendedW
        wrongCone.width = newWrongW

        if useCons {
            settings.consCones[corr.cons]?[corr.intendedDir.rawValue] = intendedCone
            settings.consCones[corr.cons]?[corr.wrongDir.rawValue] = wrongCone
        } else {
            settings.globalCones[corr.intendedDir.rawValue] = intendedCone
            settings.globalCones[corr.wrongDir.rawValue] = wrongCone
        }

        settings.autoTuneCount += 1
        let scopeTag = useCons ? corr.cons : "공통"
        let offStr = dOffset != 0 ? " 중심\(dOffset > 0 ? "+" : "")\(dOffset)°" : ""
        let entry = "[\(scopeTag)] \(corr.wrongDir.vowelLabel)(\(corr.wrongDir.arrow))→\(corr.intendedDir.vowelLabel)(\(corr.intendedDir.arrow)) 폭+\(dIntW)°\(offStr), \(corr.wrongDir.vowelLabel) 폭\(dWrW)°"
        settings.autoTuneLogs.insert(entry, at: 0)
        if settings.autoTuneLogs.count > 20 {
            settings.autoTuneLogs.removeLast()
        }

        MoaConfigStore.shared.save(settings)
        onAutoTuned?(entry)
    }
}
