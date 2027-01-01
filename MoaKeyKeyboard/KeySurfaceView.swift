import UIKit

enum KeyKind {
    case cons(String)
    case vowelTap(String)
    case vowelDrag
    case punct(String)
    case enPunct
    case space
    case bksp
    case enter
    case layer(KeyboardLayer)
    case shift
    case globe
}

enum KeyboardLayer {
    case ko, sym, en
}

struct KeySpec {
    let id: String
    let label: String
    let sub: String?
    let kind: KeyKind
    let flex: CGFloat
    let isNumRow: Bool

    init(id: String, label: String, sub: String? = nil, kind: KeyKind, flex: CGFloat = 1.0, isNumRow: Bool = false) {
        self.id = id
        self.label = label
        self.sub = sub
        self.kind = kind
        self.flex = flex
        self.isNumRow = isNumRow
    }
}

struct MoaThemePalette {
    let bg: UIColor
    let keyBg: UIColor
    let funcBg: UIColor
    let vowelBg: UIColor
    let pressedBg: UIColor
    let text: UIColor
    let subText: UIColor
    let accent: UIColor
    let panelBg: UIColor
    let isDark: Bool

    static func resolve(_ theme: MoaTheme, systemDark: Bool) -> MoaThemePalette {
        switch theme {
        case .auto:
            if systemDark {
                return MoaThemePalette(
                    bg: UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1),
                    keyBg: UIColor(red: 0.22, green: 0.25, blue: 0.31, alpha: 1),
                    funcBg: UIColor(red: 0.16, green: 0.18, blue: 0.23, alpha: 1),
                    vowelBg: UIColor(red: 0.16, green: 0.21, blue: 0.31, alpha: 1),
                    pressedBg: .systemBlue,
                    text: .white,
                    subText: UIColor(white: 0.85, alpha: 1),
                    accent: .systemBlue,
                    panelBg: UIColor(red: 0.13, green: 0.15, blue: 0.19, alpha: 0.98),
                    isDark: true
                )
            } else {
                return MoaThemePalette(
                    bg: UIColor(red: 0.84, green: 0.86, blue: 0.89, alpha: 1),
                    keyBg: .white,
                    funcBg: UIColor(red: 0.76, green: 0.79, blue: 0.84, alpha: 1),
                    vowelBg: UIColor(red: 0.87, green: 0.92, blue: 1.0, alpha: 1),
                    pressedBg: .systemBlue,
                    text: UIColor(white: 0.08, alpha: 1),
                    subText: UIColor(white: 0.30, alpha: 1),
                    accent: .systemBlue,
                    panelBg: UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 0.98),
                    isDark: false
                )
            }
        case .midnight:
            return MoaThemePalette(
                bg: UIColor(red: 0.07, green: 0.08, blue: 0.12, alpha: 1),
                keyBg: UIColor(red: 0.14, green: 0.16, blue: 0.23, alpha: 1),
                funcBg: UIColor(red: 0.10, green: 0.12, blue: 0.17, alpha: 1),
                vowelBg: UIColor(red: 0.13, green: 0.18, blue: 0.29, alpha: 1),
                pressedBg: UIColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 1),
                text: UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1),
                subText: UIColor(red: 0.68, green: 0.74, blue: 0.86, alpha: 1),
                accent: UIColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 1),
                panelBg: UIColor(red: 0.09, green: 0.11, blue: 0.16, alpha: 0.98),
                isDark: true
            )
        case .amoled:
            return MoaThemePalette(
                bg: .black,
                keyBg: UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1),
                funcBg: UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1),
                vowelBg: UIColor(red: 0.09, green: 0.15, blue: 0.18, alpha: 1),
                pressedBg: UIColor(red: 0.12, green: 0.72, blue: 0.68, alpha: 1),
                text: .white,
                subText: UIColor(white: 0.68, alpha: 1),
                accent: UIColor(red: 0.12, green: 0.72, blue: 0.68, alpha: 1),
                panelBg: UIColor(red: 0.06, green: 0.06, blue: 0.07, alpha: 0.98),
                isDark: true
            )
        case .cream:
            return MoaThemePalette(
                bg: UIColor(red: 0.93, green: 0.90, blue: 0.85, alpha: 1),
                keyBg: UIColor(red: 1.0, green: 0.99, blue: 0.97, alpha: 1),
                funcBg: UIColor(red: 0.86, green: 0.82, blue: 0.75, alpha: 1),
                vowelBg: UIColor(red: 0.96, green: 0.91, blue: 0.84, alpha: 1),
                pressedBg: UIColor(red: 0.78, green: 0.44, blue: 0.30, alpha: 1),
                text: UIColor(red: 0.23, green: 0.19, blue: 0.16, alpha: 1),
                subText: UIColor(red: 0.46, green: 0.40, blue: 0.34, alpha: 1),
                accent: UIColor(red: 0.78, green: 0.44, blue: 0.30, alpha: 1),
                panelBg: UIColor(red: 0.96, green: 0.94, blue: 0.90, alpha: 0.98),
                isDark: false
            )
        case .matcha:
            return MoaThemePalette(
                bg: UIColor(red: 0.85, green: 0.89, blue: 0.85, alpha: 1),
                keyBg: UIColor(red: 0.96, green: 0.98, blue: 0.96, alpha: 1),
                funcBg: UIColor(red: 0.75, green: 0.82, blue: 0.76, alpha: 1),
                vowelBg: UIColor(red: 0.87, green: 0.93, blue: 0.88, alpha: 1),
                pressedBg: UIColor(red: 0.20, green: 0.56, blue: 0.38, alpha: 1),
                text: UIColor(red: 0.12, green: 0.21, blue: 0.14, alpha: 1),
                subText: UIColor(red: 0.32, green: 0.44, blue: 0.35, alpha: 1),
                accent: UIColor(red: 0.20, green: 0.56, blue: 0.38, alpha: 1),
                panelBg: UIColor(red: 0.91, green: 0.94, blue: 0.91, alpha: 0.98),
                isDark: false
            )
        case .navy:
            return MoaThemePalette(
                bg: UIColor(red: 0.05, green: 0.11, blue: 0.17, alpha: 1),
                keyBg: UIColor(red: 0.11, green: 0.19, blue: 0.28, alpha: 1),
                funcBg: UIColor(red: 0.08, green: 0.14, blue: 0.21, alpha: 1),
                vowelBg: UIColor(red: 0.13, green: 0.24, blue: 0.36, alpha: 1),
                pressedBg: UIColor(red: 0.22, green: 0.67, blue: 0.95, alpha: 1),
                text: UIColor(red: 0.94, green: 0.97, blue: 1.0, alpha: 1),
                subText: UIColor(red: 0.65, green: 0.78, blue: 0.89, alpha: 1),
                accent: UIColor(red: 0.22, green: 0.67, blue: 0.95, alpha: 1),
                panelBg: UIColor(red: 0.07, green: 0.14, blue: 0.22, alpha: 0.98),
                isDark: true
            )
        case .rose:
            return MoaThemePalette(
                bg: UIColor(red: 0.94, green: 0.88, blue: 0.90, alpha: 1),
                keyBg: UIColor(red: 1.0, green: 0.97, blue: 0.98, alpha: 1),
                funcBg: UIColor(red: 0.88, green: 0.79, blue: 0.82, alpha: 1),
                vowelBg: UIColor(red: 0.96, green: 0.89, blue: 0.92, alpha: 1),
                pressedBg: UIColor(red: 0.84, green: 0.36, blue: 0.50, alpha: 1),
                text: UIColor(red: 0.25, green: 0.15, blue: 0.18, alpha: 1),
                subText: UIColor(red: 0.48, green: 0.35, blue: 0.39, alpha: 1),
                accent: UIColor(red: 0.84, green: 0.36, blue: 0.50, alpha: 1),
                panelBg: UIColor(red: 0.97, green: 0.92, blue: 0.94, alpha: 0.98),
                isDark: false
            )
        }
    }
}

final class KeyCapView: UIView {
    let spec: KeySpec
    private let mainLabel = UILabel()
    private let subLabel = UILabel()
    private let tuneDot = UIView()
    private var baseColor: UIColor = .secondarySystemFill
    private var baseTextColor: UIColor = .label
    private var pressedColor: UIColor = .systemBlue

    init(spec: KeySpec) {
        self.spec = spec
        super.init(frame: .zero)
        isUserInteractionEnabled = false // Parent KeySurfaceView handles gap-free multi-touch
        layer.cornerRadius = spec.isNumRow ? 6 : 8
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 0.5

        mainLabel.text = spec.label
        mainLabel.textAlignment = .center
        mainLabel.font = Self.font(for: spec)
        mainLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(mainLabel)

        if let sub = spec.sub {
            subLabel.text = sub
            subLabel.textAlignment = .center
            subLabel.font = .systemFont(ofSize: 9, weight: .regular)
            subLabel.alpha = 0.65
            subLabel.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subLabel)

            NSLayoutConstraint.activate([
                mainLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
                mainLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -4),
                subLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
                subLabel.topAnchor.constraint(equalTo: mainLabel.bottomAnchor, constant: 1)
            ])
        } else {
            NSLayoutConstraint.activate([
                mainLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
                mainLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
            ])
        }

        tuneDot.backgroundColor = UIColor.systemGreen
        tuneDot.layer.cornerRadius = 2.5
        tuneDot.isHidden = true
        tuneDot.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tuneDot)
        NSLayoutConstraint.activate([
            tuneDot.widthAnchor.constraint(equalToConstant: 5),
            tuneDot.heightAnchor.constraint(equalToConstant: 5),
            tuneDot.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            tuneDot.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private static func font(for spec: KeySpec) -> UIFont {
        if spec.isNumRow { return .systemFont(ofSize: 13, weight: .medium) }
        switch spec.kind {
        case .cons:
            return .systemFont(ofSize: 20, weight: .semibold)
        case .space, .layer, .vowelDrag:
            return .systemFont(ofSize: 13, weight: .medium)
        case .punct(let v) where v.count > 1:
            return .systemFont(ofSize: 13, weight: .medium)
        default:
            return .systemFont(ofSize: 18, weight: .medium)
        }
    }

    func applyTheme(palette: MoaThemePalette, isTuned: Bool) {
        let isFunc: Bool
        let isVowel: Bool
        switch spec.kind {
        case .bksp, .space, .enter, .layer, .shift, .globe:
            isFunc = true; isVowel = false
        case .punct where spec.id.hasPrefix("l-") || spec.id.hasPrefix("r-") || spec.id == "b-dot":
            isFunc = true; isVowel = false
        case .vowelTap, .vowelDrag:
            isFunc = false; isVowel = true
        default:
            isFunc = false; isVowel = false
        }

        if isVowel {
            baseColor = palette.vowelBg
        } else if isFunc {
            baseColor = palette.funcBg
        } else {
            baseColor = palette.keyBg
        }
        baseTextColor = palette.text
        pressedColor = palette.pressedBg

        mainLabel.textColor = baseTextColor
        subLabel.textColor = palette.subText
        backgroundColor = baseColor
        tuneDot.isHidden = !isTuned
    }

    func setPressed(_ pressed: Bool) {
        if pressed {
            backgroundColor = pressedColor
            mainLabel.textColor = .white
            transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        } else {
            backgroundColor = baseColor
            mainLabel.textColor = baseTextColor
            transform = .identity
        }
    }
}

protocol KeySurfaceDelegate: AnyObject {
    func surfaceDidTouchDown(_ surface: KeySurfaceView, touch: UITouch, keyView: KeyCapView, point: CGPoint)
    func surfaceDidTouchMove(_ surface: KeySurfaceView, touch: UITouch, point: CGPoint)
    func surfaceDidTouchEnd(_ surface: KeySurfaceView, touch: UITouch, cancelled: Bool)
}

final class KeySurfaceView: UIView {
    weak var delegate: KeySurfaceDelegate?
    private(set) var keyViews: [KeyCapView] = []
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        stack.axis = .vertical
        stack.spacing = 6
        stack.distribution = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func render(rows: [[KeySpec]], isDark: Bool, settings: MoaSettings) {
        stack.arrangedSubviews.forEach {
            stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        keyViews.removeAll()

        var regularRowStacks: [UIStackView] = []

        for row in rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.spacing = 5
            rowStack.distribution = .fill
            let isNumRow = row.first?.isNumRow == true

            if isNumRow {
                rowStack.heightAnchor.constraint(equalToConstant: 28).isActive = true
            } else {
                regularRowStacks.append(rowStack)
            }

            var caps: [KeyCapView] = []
            for spec in row {
                let cap = KeyCapView(spec: spec)
                let tuneKey: String?
                switch spec.kind {
                case .cons(let c): tuneKey = c
                case .vowelDrag:   tuneKey = "모음"
                default:           tuneKey = nil
                }
                let tuned = settings.showTuneDot && (tuneKey.map { settings.hasConsOverride($0) } ?? false)
                cap.applyTheme(palette: MoaThemePalette.resolve(settings.theme, systemDark: isDark), isTuned: tuned)
                rowStack.addArrangedSubview(cap)
                caps.append(cap)
                keyViews.append(cap)
            }

            // Proportional flex widths relative to first key in row
            if let first = caps.first {
                for cap in caps.dropFirst() {
                    let ratio = cap.spec.flex / max(0.1, first.spec.flex)
                    cap.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: ratio).isActive = true
                }
            }

            stack.addArrangedSubview(rowStack)
        }

        if let firstRegular = regularRowStacks.first {
            for r in regularRowStacks.dropFirst() {
                r.heightAnchor.constraint(equalTo: firstRegular.heightAnchor).isActive = true
            }
        }
    }

    func findNearestKey(at point: CGPoint) -> KeyCapView? {
        var best: KeyCapView?
        var bestDistSq = CGFloat.greatestFiniteMagnitude
        for cap in keyViews {
            let rect = cap.convert(cap.bounds, to: self)
            if rect.contains(point) { return cap }
            let cx = max(rect.minX, min(point.x, rect.maxX))
            let cy = max(rect.minY, min(point.y, rect.maxY))
            let dx = point.x - cx
            let dy = point.y - cy
            let dSq = dx * dx + dy * dy
            if dSq < bestDistSq {
                bestDistSq = dSq
                best = cap
            }
        }
        return best
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let pt = touch.location(in: self)
            if let hit = findNearestKey(at: pt) {
                delegate?.surfaceDidTouchDown(self, touch: touch, keyView: hit, point: pt)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let pt = touch.location(in: self)
            delegate?.surfaceDidTouchMove(self, touch: touch, point: pt)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            delegate?.surfaceDidTouchEnd(self, touch: touch, cancelled: false)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            delegate?.surfaceDidTouchEnd(self, touch: touch, cancelled: true)
        }
    }
}
