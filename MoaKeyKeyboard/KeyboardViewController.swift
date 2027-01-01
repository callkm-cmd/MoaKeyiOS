import UIKit
import CoreHaptics
import AudioToolbox

@objc(KeyboardViewController)
final class KeyboardViewController: UIInputViewController, KeySurfaceDelegate {
    private let automaton = HangulAutomaton()
    private let engine = MoaGestureEngine()

    private var currentLayer: KeyboardLayer = .ko
    private var prevLayerBeforeSym: KeyboardLayer = .ko
    private var enShift: Bool = false
    private var lastSpaceTapTime: TimeInterval = 0

    private let topBar = UIView()
    private let quickScroll = UIScrollView()
    private let quickStack = UIStackView()
    private let utilityStack = UIStackView()
    private let symOverlayPanel = UIView()
    private let symStatusLabel = UILabel()
    private let symPresetStack = UIStackView()
    private let symActiveStack = UIStackView()
    private let themeStack = UIStackView()
    private let sideWidthLabel = UILabel()
    private let heightLabel = UILabel()
    private let proInlineBtn = UIButton(type: .system)
    private let numRowToggleBtn = UIButton(type: .system)
    private let tuneDotToggleBtn = UIButton(type: .system)
    private let hapticModeBtn = UIButton(type: .system)
    private let soundToggleBtn = UIButton(type: .system)
    private var topProBtn: UIButton?
    private let keySurface = KeySurfaceView()
    private let extraSymbolChoices = ["^^", "ㅎㅎ", "ㅋㅋㅋ", "ㅠㅠ", "「」", "『』", "※", "🔥", "👍", "❤️", "✨", "->", "±", "×", "÷", "₩", "@", "#"]
    private var heightConstraint: NSLayoutConstraint?

    private let previewBubble = UIView()
    private let previewGlass = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    private let previewLabel = UILabel()
    private var previewHideWorkItem: DispatchWorkItem?
    private var previewWatchdogItem: DispatchWorkItem?
    private var previewToken: Int = 0
    private weak var lastPreviewKeyView: KeyCapView?
    private var lastPreviewText: String = ""

    private var hapticEngine: CHHapticEngine?
    private var rigidHaptic: UIImpactFeedbackGenerator?
    private var lastHapticTime: TimeInterval = 0

    private class ActiveStroke {
        let keyView: KeyCapView
        let spec: KeySpec
        var anchor: CGPoint
        var extreme: CGPoint
        var startPoint: CGPoint
        var lastTrackX: CGFloat
        var maxDistFromStart: Double = 0
        var segments: [VowelDir] = []
        var firstAngleDeg: Double = 0
        var committed: Bool = false
        var trackpadActive: Bool = false
        var wordDeleted: Bool = false
        var enPunctChar: String = "."

        init(keyView: KeyCapView, point: CGPoint) {
            self.keyView = keyView
            self.spec = keyView.spec
            self.anchor = point
            self.extreme = point
            self.startPoint = point
            self.lastTrackX = point.x
        }
    }

    private var activeStrokes: [ObjectIdentifier: ActiveStroke] = [:]
    private var bkspDelayTimer: Timer?
    private var bkspRepeatTimer: Timer?
    private var bkspRepeatCount: Int = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        engine.reloadSettings()
        setupViews()
        rebuildQuickBar()
        rebuildKeyboard()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        engine.reloadSettings()
        updateHeightConstraint()
        updateOverlayControls()
        rebuildQuickBar()
        rebuildKeyboard()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        forceClearPreviewAndStrokes()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // Reset internal Hangul composition when external app moves cursor
        if activeStrokes.isEmpty {
            automaton.resetComposition()
        }
    }

    private func isDarkMode() -> Bool {
        return traitCollection.userInterfaceStyle == .dark
    }

    private func setupViews() {
        view.backgroundColor = isDarkMode()
            ? UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1)
            : UIColor(red: 0.84, green: 0.86, blue: 0.89, alpha: 1)

        // Top bar removed completely for clean minimal layout (settings moved to bottom ⚙ key)
        topBar.isHidden = true
        topBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topBar)

        quickScroll.showsHorizontalScrollIndicator = false
        quickScroll.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(quickScroll)

        quickStack.axis = .horizontal
        quickStack.spacing = 4
        quickStack.alignment = .center
        quickStack.translatesAutoresizingMaskIntoConstraints = false
        quickScroll.addSubview(quickStack)

        utilityStack.axis = .horizontal
        utilityStack.spacing = 4
        utilityStack.alignment = .center
        utilityStack.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(utilityStack)

        let settingsBtn = makeUtilityButton(title: "⚙", tint: nil, action: #selector(toggleSymEditor))
        let leftBtn = makeUtilityButton(title: "◀", tint: nil, action: #selector(moveCursorLeft))
        let rightBtn = makeUtilityButton(title: "▶", tint: nil, action: #selector(moveCursorRight))
        let langBtn = makeUtilityButton(title: "EN", tint: .systemBlue, action: #selector(toggleLangLayer))
        let globeBtn = makeUtilityButton(title: "🌐", tint: nil, action: #selector(handleNextKeyboard))
        [settingsBtn, leftBtn, rightBtn, langBtn, globeBtn].forEach { utilityStack.addArrangedSubview($0) }

        // Main touch surface
        keySurface.delegate = self
        keySurface.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keySurface)

        // Overlay custom symbol picker/manager panel (added AFTER keySurface so it always renders ON TOP!)
        symOverlayPanel.isHidden = true
        symOverlayPanel.backgroundColor = isDarkMode()
            ? UIColor(red: 0.13, green: 0.15, blue: 0.19, alpha: 0.98)
            : UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 0.98)
        symOverlayPanel.layer.cornerRadius = 12
        symOverlayPanel.layer.borderWidth = 1
        symOverlayPanel.layer.borderColor = (isDarkMode() ? UIColor(white: 1, alpha: 0.14) : UIColor(white: 0, alpha: 0.12)).cgColor
        symOverlayPanel.layer.shadowColor = UIColor.black.cgColor
        symOverlayPanel.layer.shadowOpacity = 0.25
        symOverlayPanel.layer.shadowRadius = 8
        symOverlayPanel.layer.shadowOffset = CGSize(width: 0, height: 3)
        symOverlayPanel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(symOverlayPanel)

        let overlayStack = UIStackView()
        overlayStack.axis = .vertical
        overlayStack.spacing = 6
        overlayStack.translatesAutoresizingMaskIntoConstraints = false
        symOverlayPanel.addSubview(overlayStack)

        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.spacing = 6
        headerRow.alignment = .center

        symStatusLabel.text = "모아키 빠른 설정"
        symStatusLabel.font = .systemFont(ofSize: 12, weight: .bold)
        symStatusLabel.textColor = isDarkMode() ? .white : .label
        symStatusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let resetTuneBtn = makeUtilityButton(title: "튜닝초기화", tint: .systemRed, action: #selector(resetAutoTuneInline))
        let closeSymBtn = makeUtilityButton(title: "닫기", tint: nil, action: #selector(closeSymEditor))
        [symStatusLabel, resetTuneBtn, closeSymBtn].forEach { headerRow.addArrangedSubview($0) }

        let presetTitle = UILabel()
        presetTitle.text = "눌러서 빠른 바에 추가/해제:"
        presetTitle.font = .systemFont(ofSize: 10, weight: .medium)
        presetTitle.textColor = .secondaryLabel

        let presetScroll = UIScrollView()
        presetScroll.showsHorizontalScrollIndicator = false
        presetScroll.heightAnchor.constraint(equalToConstant: 30).isActive = true
        symPresetStack.axis = .horizontal
        symPresetStack.spacing = 5
        symPresetStack.alignment = .center
        symPresetStack.translatesAutoresizingMaskIntoConstraints = false
        presetScroll.addSubview(symPresetStack)
        NSLayoutConstraint.activate([
            symPresetStack.leadingAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.leadingAnchor),
            symPresetStack.trailingAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.trailingAnchor),
            symPresetStack.topAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.topAnchor),
            symPresetStack.bottomAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.bottomAnchor),
            symPresetStack.heightAnchor.constraint(equalTo: presetScroll.frameLayoutGuide.heightAnchor)
        ])

        let activeTitle = UILabel()
        activeTitle.text = "현재 등록된 기호 (누르면 삭제):"
        activeTitle.font = .systemFont(ofSize: 10, weight: .medium)
        activeTitle.textColor = .secondaryLabel

        let activeScroll = UIScrollView()
        activeScroll.showsHorizontalScrollIndicator = false
        activeScroll.heightAnchor.constraint(equalToConstant: 30).isActive = true
        symActiveStack.axis = .horizontal
        symActiveStack.spacing = 5
        symActiveStack.alignment = .center
        symActiveStack.translatesAutoresizingMaskIntoConstraints = false
        activeScroll.addSubview(symActiveStack)
        NSLayoutConstraint.activate([
            symActiveStack.leadingAnchor.constraint(equalTo: activeScroll.contentLayoutGuide.leadingAnchor),
            symActiveStack.trailingAnchor.constraint(equalTo: activeScroll.contentLayoutGuide.trailingAnchor),
            symActiveStack.topAnchor.constraint(equalTo: activeScroll.contentLayoutGuide.topAnchor),
            symActiveStack.bottomAnchor.constraint(equalTo: activeScroll.contentLayoutGuide.bottomAnchor),
            symActiveStack.heightAnchor.constraint(equalTo: activeScroll.frameLayoutGuide.heightAnchor)
        ])

        // Quick toggles row: 개고수 / 숫자행 / 녹색점 / 햅틱모드 (works 100% locally without paid App Groups)
        let toggleRow = UIStackView()
        toggleRow.axis = .horizontal
        toggleRow.spacing = 5
        toggleRow.distribution = .fillEqually

        for (btn, act) in [
            (proInlineBtn, #selector(toggleProModeInline)),
            (numRowToggleBtn, #selector(toggleNumRowInline)),
            (tuneDotToggleBtn, #selector(toggleTuneDotInline)),
            (hapticModeBtn, #selector(cycleHapticModeInline)),
            (soundToggleBtn, #selector(toggleSoundInline))
        ] {
            btn.titleLabel?.font = .systemFont(ofSize: 10.5, weight: .bold)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.72
            btn.layer.cornerRadius = 6
            btn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 3, bottom: 5, right: 3)
            btn.addTarget(self, action: act, for: .touchUpInside)
            toggleRow.addArrangedSubview(btn)
        }

        // Live sizing row: 양옆 기호 폭 & 키보드 높이
        let sizeRow = UIStackView()
        sizeRow.axis = .horizontal
        sizeRow.spacing = 4
        sizeRow.alignment = .center

        sideWidthLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        sideWidthLabel.textColor = isDarkMode() ? .white : .label
        let narrowerBtn = makeUtilityButton(title: "−", tint: nil, action: #selector(decreaseSideWidth))
        let widerBtn = makeUtilityButton(title: "＋", tint: nil, action: #selector(increaseSideWidth))

        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        heightLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        heightLabel.textColor = isDarkMode() ? .white : .label
        let shorterBtn = makeUtilityButton(title: "−", tint: nil, action: #selector(decreaseHeight))
        let tallerBtn = makeUtilityButton(title: "＋", tint: nil, action: #selector(increaseHeight))

        [sideWidthLabel, narrowerBtn, widerBtn, spacer, heightLabel, shorterBtn, tallerBtn].forEach { sizeRow.addArrangedSubview($0) }

        let themeScroll = UIScrollView()
        themeScroll.showsHorizontalScrollIndicator = false
        themeScroll.heightAnchor.constraint(equalToConstant: 30).isActive = true
        themeStack.axis = .horizontal
        themeStack.spacing = 6
        themeStack.alignment = .center
        themeStack.translatesAutoresizingMaskIntoConstraints = false
        themeScroll.addSubview(themeStack)
        NSLayoutConstraint.activate([
            themeStack.leadingAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.leadingAnchor),
            themeStack.trailingAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.trailingAnchor),
            themeStack.topAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.topAnchor),
            themeStack.bottomAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.bottomAnchor),
            themeStack.heightAnchor.constraint(equalTo: themeScroll.frameLayoutGuide.heightAnchor)
        ])

        [headerRow, toggleRow, sizeRow, themeScroll].forEach { overlayStack.addArrangedSubview($0) }
        NSLayoutConstraint.activate([
            overlayStack.topAnchor.constraint(equalTo: symOverlayPanel.topAnchor, constant: 8),
            overlayStack.bottomAnchor.constraint(equalTo: symOverlayPanel.bottomAnchor, constant: -8),
            overlayStack.leadingAnchor.constraint(equalTo: symOverlayPanel.leadingAnchor, constant: 10),
            overlayStack.trailingAnchor.constraint(equalTo: symOverlayPanel.trailingAnchor, constant: -10)
        ])

        // Premium frosted-glass floating preview bubble (Apple native key-pop style)
        previewBubble.isUserInteractionEnabled = false
        previewBubble.layer.cornerRadius = 14
        previewBubble.layer.cornerCurve = .continuous
        previewBubble.layer.shadowColor = UIColor.black.cgColor
        previewBubble.layer.shadowOpacity = 0.22
        previewBubble.layer.shadowRadius = 10
        previewBubble.layer.shadowOffset = CGSize(width: 0, height: 5)
        previewBubble.alpha = 0
        previewBubble.isHidden = true

        previewGlass.layer.cornerRadius = 14
        previewGlass.layer.cornerCurve = .continuous
        previewGlass.clipsToBounds = true
        previewGlass.layer.borderWidth = 0.75
        previewGlass.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        previewBubble.addSubview(previewGlass)

        previewLabel.font = .systemFont(ofSize: 27, weight: .semibold)
        previewLabel.textAlignment = .center
        previewLabel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        previewGlass.contentView.addSubview(previewLabel)

        view.addSubview(previewBubble)

        heightConstraint = view.heightAnchor.constraint(equalToConstant: CGFloat(engine.settings.keyboardHeight))
        heightConstraint?.priority = UILayoutPriority(999)
        heightConstraint?.isActive = true

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 0),

            symOverlayPanel.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            symOverlayPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            symOverlayPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            keySurface.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            keySurface.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keySurface.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keySurface.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func updateHeightConstraint() {
        let extraNum: CGFloat = engine.settings.showNumberRow ? 32 : 0
        heightConstraint?.constant = CGFloat(engine.settings.keyboardHeight) + extraNum
    }

    private func makeUtilityButton(title: String, tint: UIColor?, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        b.setTitleColor(tint ?? (isDarkMode() ? .white : .label), for: .normal)
        b.backgroundColor = isDarkMode()
            ? UIColor(red: 0.20, green: 0.22, blue: 0.28, alpha: 1)
            : UIColor(white: 1.0, alpha: 0.9)
        b.layer.cornerRadius = 6
        b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 7, bottom: 4, right: 7)
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func rebuildQuickBar() {
        quickStack.arrangedSubviews.forEach {
            quickStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        for sym in engine.settings.quickSymbols {
            let b = UIButton(type: .system)
            b.setTitle(sym == "()" ? "( )" : sym, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            b.setTitleColor(isDarkMode() ? .white : .label, for: .normal)
            b.backgroundColor = isDarkMode()
                ? UIColor(red: 0.20, green: 0.22, blue: 0.28, alpha: 1)
                : UIColor(white: 1.0, alpha: 0.9)
            b.layer.cornerRadius = 6
            b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            b.accessibilityIdentifier = sym
            b.addTarget(self, action: #selector(handleQuickSymbolTap(_:)), for: .touchUpInside)
            quickStack.addArrangedSubview(b)
        }
    }

    // MARK: - Quick Bar Actions
    @objc private func handleQuickSymbolTap(_ sender: UIButton) {
        guard let sym = sender.accessibilityIdentifier else { return }
        fireHaptic(isSnap: false)
        automaton.resetComposition()
        if MoaSettings.pairSymbols.contains(sym), sym.count == 2 {
            textDocumentProxy.insertText(sym)
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        } else {
            textDocumentProxy.insertText(sym)
        }
    }

    private func rebuildSymOverlayLists() {
        symPresetStack.arrangedSubviews.forEach { symPresetStack.removeArrangedSubview($0); $0.removeFromSuperview() }
        for sym in extraSymbolChoices {
            let exists = engine.settings.quickSymbols.contains(sym)
            let b = UIButton(type: .system)
            b.setTitle(exists ? "✓ \(sym)" : sym, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: exists ? .bold : .medium)
            b.setTitleColor(exists ? .white : (isDarkMode() ? .white : .label), for: .normal)
            b.backgroundColor = exists
                ? UIColor.systemBlue
                : (isDarkMode() ? UIColor(red: 0.22, green: 0.25, blue: 0.31, alpha: 1) : .white)
            b.layer.cornerRadius = 6
            b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            b.accessibilityIdentifier = sym
            b.addTarget(self, action: #selector(togglePresetSymbol(_:)), for: .touchUpInside)
            symPresetStack.addArrangedSubview(b)
        }

        symActiveStack.arrangedSubviews.forEach { symActiveStack.removeArrangedSubview($0); $0.removeFromSuperview() }
        for sym in engine.settings.quickSymbols {
            let b = UIButton(type: .system)
            b.setTitle("\(sym) ×", for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
            b.setTitleColor(isDarkMode() ? .white : .label, for: .normal)
            b.backgroundColor = isDarkMode()
                ? UIColor(red: 0.22, green: 0.25, blue: 0.31, alpha: 1)
                : .white
            b.layer.cornerRadius = 6
            b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            b.accessibilityIdentifier = sym
            b.addTarget(self, action: #selector(removeActiveSymbol(_:)), for: .touchUpInside)
            symActiveStack.addArrangedSubview(b)
        }
    }

    @objc private func toggleSymEditor() {
        symOverlayPanel.isHidden.toggle()
        if !symOverlayPanel.isHidden {
            symStatusLabel.text = "모아키 빠른 설정"
            rebuildSymOverlayLists()
            updateOverlayControls()
            view.bringSubviewToFront(symOverlayPanel)
        }
    }

    private func stylePill(_ btn: UIButton, title: String, active: Bool, color: UIColor) {
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(active ? .white : (isDarkMode() ? .lightGray : .darkGray), for: .normal)
        btn.backgroundColor = active ? color : (isDarkMode() ? UIColor(white: 1, alpha: 0.14) : UIColor(white: 0, alpha: 0.08))
    }

    private func currentPalette() -> MoaThemePalette {
        return MoaThemePalette.resolve(engine.settings.theme, systemDark: isDarkMode())
    }

    private func applyThemeColors() {
        let pal = currentPalette()
        view.backgroundColor = pal.bg
        previewGlass.effect = UIBlurEffect(style: pal.isDark ? .systemChromeMaterialDark : .systemChromeMaterialLight)
        previewGlass.backgroundColor = pal.keyBg.withAlphaComponent(pal.isDark ? 0.72 : 0.86)
        previewGlass.layer.borderColor = (pal.isDark ? UIColor(white: 1, alpha: 0.20) : UIColor(white: 0, alpha: 0.08)).cgColor
        previewBubble.layer.shadowOpacity = pal.isDark ? 0.38 : 0.18
        previewLabel.textColor = pal.text
        symOverlayPanel.backgroundColor = pal.panelBg
        symOverlayPanel.layer.borderColor = (pal.isDark ? UIColor(white: 1, alpha: 0.14) : UIColor(white: 0, alpha: 0.12)).cgColor
        symStatusLabel.textColor = pal.text
        sideWidthLabel.textColor = pal.text
        heightLabel.textColor = pal.text
    }

    private func rebuildThemeChips() {
        themeStack.arrangedSubviews.forEach { themeStack.removeArrangedSubview($0); $0.removeFromSuperview() }
        let sysDark = isDarkMode()
        for t in MoaTheme.allCases {
            let p = MoaThemePalette.resolve(t, systemDark: sysDark)
            let isSel = (engine.settings.theme == t)
            let b = UIButton(type: .system)
            b.setTitle(isSel ? "✓ \(t.displayName)" : t.displayName, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 11, weight: isSel ? .bold : .semibold)
            b.setTitleColor(isSel ? .white : p.text, for: .normal)
            b.backgroundColor = isSel ? p.accent : p.keyBg
            b.layer.cornerRadius = 7
            b.layer.borderWidth = isSel ? 0 : 1
            b.layer.borderColor = p.funcBg.cgColor
            b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
            b.accessibilityIdentifier = t.rawValue
            b.addTarget(self, action: #selector(selectThemeInline(_:)), for: .touchUpInside)
            themeStack.addArrangedSubview(b)
        }
    }

    @objc private func selectThemeInline(_ sender: UIButton) {
        guard let raw = sender.accessibilityIdentifier, let t = MoaTheme(rawValue: raw) else { return }
        engine.settings.theme = t
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: false)
        applyThemeColors()
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    private func updateOverlayControls() {
        applyThemeColors()
        rebuildThemeChips()
        let pct = Int(round(engine.settings.sideSymbolWidth * 100))
        sideWidthLabel.text = "양옆 \(pct)%"
        heightLabel.text = "높이 \(Int(engine.settings.keyboardHeight))"

        stylePill(proInlineBtn, title: engine.settings.proMode ? "🔥 개고수" : "일반모드", active: engine.settings.proMode, color: .systemOrange)
        stylePill(numRowToggleBtn, title: engine.settings.showNumberRow ? "123 ON" : "123 OFF", active: engine.settings.showNumberRow, color: .systemBlue)
        stylePill(tuneDotToggleBtn, title: engine.settings.showTuneDot ? "녹색점 ON" : "녹색점 OFF", active: engine.settings.showTuneDot, color: .systemGreen)

        let hapticTitles = ["햅틱 끔", "햅틱 담백", "햅틱 쫀득", "햅틱 묵직"]
        let lvl = max(0, min(3, engine.settings.hapticLevel))
        stylePill(hapticModeBtn, title: hapticTitles[lvl], active: lvl > 0, color: .systemPurple)
        stylePill(soundToggleBtn, title: engine.settings.soundEnabled ? "🔊 소리" : "🔇 무음", active: engine.settings.soundEnabled, color: .systemTeal)

        if let topPro = topProBtn {
            topPro.backgroundColor = engine.settings.proMode
                ? UIColor.systemOrange.withAlphaComponent(0.28)
                : (isDarkMode() ? UIColor(white: 1, alpha: 0.1) : UIColor(white: 1, alpha: 0.85))
        }
    }

    @objc private func toggleNumRowInline() {
        engine.settings.showNumberRow.toggle()
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: false)
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func cycleHapticModeInline() {
        engine.settings.hapticLevel = (engine.settings.hapticLevel + 1) % 4
        MoaConfigStore.shared.save(engine.settings)
        updateOverlayControls()
        lastHapticTime = 0
        fireHaptic(isSnap: false)
    }

    @objc private func toggleSoundInline() {
        engine.settings.soundEnabled.toggle()
        MoaConfigStore.shared.save(engine.settings)
        updateOverlayControls()
        lastHapticTime = 0
        fireHaptic(isSnap: false)
        if engine.settings.soundEnabled {
            playKeySound(id: 1104)
        }
    }

    @objc private func decreaseSideWidth() {
        engine.settings.sideSymbolWidth = max(0.25, ((engine.settings.sideSymbolWidth - 0.05) * 100).rounded() / 100)
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func increaseSideWidth() {
        engine.settings.sideSymbolWidth = min(1.00, ((engine.settings.sideSymbolWidth + 0.05) * 100).rounded() / 100)
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func decreaseHeight() {
        engine.settings.keyboardHeight = max(220, engine.settings.keyboardHeight - 8)
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func increaseHeight() {
        engine.settings.keyboardHeight = min(320, engine.settings.keyboardHeight + 8)
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func toggleTuneDotInline() {
        engine.settings.showTuneDot.toggle()
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        updateOverlayControls()
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func closeSymEditor() {
        symOverlayPanel.isHidden = true
    }

    @objc private func togglePresetSymbol(_ sender: UIButton) {
        guard let sym = sender.accessibilityIdentifier else { return }
        if let idx = engine.settings.quickSymbols.firstIndex(of: sym) {
            engine.settings.quickSymbols.remove(at: idx)
            symStatusLabel.text = "삭제됨: \(sym)"
        } else {
            engine.settings.quickSymbols.insert(sym, at: 0)
            symStatusLabel.text = "추가됨: \(sym)"
        }
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        rebuildQuickBar()
        rebuildSymOverlayLists()
    }

    @objc private func removeActiveSymbol(_ sender: UIButton) {
        guard let sym = sender.accessibilityIdentifier,
              let idx = engine.settings.quickSymbols.firstIndex(of: sym) else { return }
        engine.settings.quickSymbols.remove(at: idx)
        symStatusLabel.text = "삭제됨: \(sym)"
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: true)
        rebuildQuickBar()
        rebuildSymOverlayLists()
    }

    @objc private func addSymbolFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            symStatusLabel.text = "복사된 기호가 없습니다"
            return
        }
        let clipped = String(raw.prefix(12))
        if !engine.settings.quickSymbols.contains(clipped) {
            engine.settings.quickSymbols.insert(clipped, at: 0)
            MoaConfigStore.shared.save(engine.settings)
            rebuildQuickBar()
            rebuildSymOverlayLists()
            symStatusLabel.text = "추가됨: \(clipped)"
        } else {
            symStatusLabel.text = "이미 등록됨: \(clipped)"
        }
        fireHaptic(isSnap: true)
    }

    @objc private func resetAutoTuneInline() {
        engine.settings.globalCones = engine.settings.preset.defaultCones
        engine.settings.consCones = [:]
        engine.settings.autoTuneCount = 0
        engine.settings.autoTuneLogs = []
        MoaConfigStore.shared.save(engine.settings)
        symStatusLabel.text = "오토튜닝 초기화 완료"
        fireHaptic(isSnap: false)
        rebuildKeyboard()
        view.bringSubviewToFront(symOverlayPanel)
    }

    @objc private func resetQuickSymbols() {
        engine.settings.quickSymbols = MoaSettings.defaultQuickSymbols
        MoaConfigStore.shared.save(engine.settings)
        symStatusLabel.text = "기본값 복원됨"
        fireHaptic(isSnap: true)
        rebuildQuickBar()
        rebuildSymOverlayLists()
    }

    @objc private func moveCursorLeft() {
        automaton.resetComposition()
        textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        fireHaptic(isSnap: true)
    }

    @objc private func moveCursorRight() {
        automaton.resetComposition()
        textDocumentProxy.adjustTextPosition(byCharacterOffset: 1)
        fireHaptic(isSnap: true)
    }

    @objc private func toggleProModeInline() {
        engine.settings.proMode.toggle()
        MoaConfigStore.shared.save(engine.settings)
        fireHaptic(isSnap: false)
        updateOverlayControls()
        rebuildKeyboard()
        if !symOverlayPanel.isHidden { view.bringSubviewToFront(symOverlayPanel) }
    }

    @objc private func toggleLangLayer() {
        currentLayer = (currentLayer == .en) ? .ko : .en
        fireHaptic(isSnap: true)
        rebuildKeyboard()
    }

    @objc private func handleNextKeyboard() {
        advanceToNextInputMode()
    }

    // MARK: - Layouts (Normal / Pro No-Vowel 개고수 모드 / Symbols / English)
    private func makeConsRow(_ left: KeySpec, _ cons: [String], _ right: [KeySpec]) -> [KeySpec] {
        var row: [KeySpec] = [left]
        for c in cons {
            row.append(KeySpec(id: c, label: c, kind: .cons(c), flex: 1.0))
        }
        row.append(contentsOf: right)
        return row
    }

    private func buildLayoutRows() -> [[KeySpec]] {
        var rows: [[KeySpec]] = []
        switch currentLayer {
        case .ko:
            let sideFlex = CGFloat(max(0.25, min(1.0, engine.settings.sideSymbolWidth)))
            let bkspFlex: CGFloat = 1.0 + sideFlex
            if engine.settings.proMode {
                // 개고수 모드: 양옆 기호 컬럼(~^;? / !,.) 폭 조절 가능 (기본 0.62)
                rows.append(makeConsRow(KeySpec(id: "l-tilde", label: "~", kind: .punct("~"), flex: sideFlex), ["ㅃ","ㅉ","ㄸ","ㄲ","ㅆ"], [KeySpec(id: "r-excl", label: "!", kind: .punct("!"), flex: sideFlex)]))
                rows.append(makeConsRow(KeySpec(id: "l-caret", label: "^", kind: .punct("^"), flex: sideFlex), ["ㅂ","ㅈ","ㄷ","ㄱ","ㅅ"], [KeySpec(id: "r-comma", label: ",", kind: .punct(","), flex: sideFlex)]))
                rows.append(makeConsRow(KeySpec(id: "l-semi", label: ";", kind: .punct(";"), flex: sideFlex), ["ㅁ","ㄴ","ㅇ","ㄹ","ㅎ"], [KeySpec(id: "r-dot", label: ".", kind: .punct("."), flex: sideFlex)]))
                rows.append(makeConsRow(KeySpec(id: "l-quest", label: "?", kind: .punct("?"), flex: sideFlex), ["ㅋ","ㅌ","ㅊ","ㅍ"], [KeySpec(id: "bksp", label: "⌫", kind: .bksp, flex: bkspFlex)]))
                rows.append([
                    KeySpec(id: "sym", label: "!#1", kind: .layer(.sym), flex: 0.90),
                    KeySpec(id: "en-btn", label: "ABC", kind: .layer(.en), flex: 0.95),
                    KeySpec(id: "space", label: "스페이스", kind: .space, flex: 2.60),
                    KeySpec(id: "b-dot", label: "⚙", kind: .punct("__SETTINGS__"), flex: 0.72),
                    KeySpec(id: "enter", label: "↵", kind: .enter, flex: 1.07)
                ])
            } else if engine.settings.oneHandMode {
                rows.append(makeConsRow(KeySpec(id: "l-tilde", label: "~", kind: .punct("~"), flex: sideFlex), ["ㅃ","ㅉ","ㄸ","ㄲ","ㅆ"], [KeySpec(id: "r-excl", label: "!", kind: .punct("!"), flex: sideFlex)]))
                rows.append(makeConsRow(KeySpec(id: "l-caret", label: "^", kind: .punct("^"), flex: sideFlex), ["ㅂ","ㅈ","ㄷ","ㄱ","ㅅ"], [KeySpec(id: "r-comma", label: ",", kind: .punct(","), flex: sideFlex)]))
                rows.append(makeConsRow(KeySpec(id: "l-semi", label: ";", kind: .punct(";"), flex: sideFlex), ["ㅁ","ㄴ","ㅇ","ㄹ","ㅎ"], [KeySpec(id: "r-dot", label: ".", kind: .punct("."), flex: sideFlex)]))
                rows.append(makeConsRow(KeySpec(id: "l-quest", label: "?", kind: .punct("?"), flex: sideFlex), ["ㅋ","ㅌ","ㅊ","ㅍ"], [KeySpec(id: "bksp", label: "⌫", kind: .bksp, flex: bkspFlex)]))
                rows.append([
                    KeySpec(id: "sym", label: "!#1", kind: .layer(.sym), flex: 0.90),
                    KeySpec(id: "en-btn", label: "ABC", kind: .layer(.en), flex: 0.95),
                    KeySpec(id: "space", label: "스페이스", kind: .space, flex: 1.85),
                    KeySpec(id: "moa-v", label: "모음", sub: "긋기", kind: .vowelDrag, flex: 0.75),
                    KeySpec(id: "b-dot", label: "⚙", kind: .punct("__SETTINGS__"), flex: 0.72),
                    KeySpec(id: "enter", label: "↵", kind: .enter, flex: 1.07)
                ])
            } else {
                // 일반 모드: 왼쪽 기호 컬럼(~^;?) + 중앙 자음 5열 + 오른쪽 모음(ㅣㆍㅡ)/⌫
                rows.append(makeConsRow(KeySpec(id: "l-tilde", label: "~", kind: .punct("~"), flex: sideFlex), ["ㅃ","ㅉ","ㄸ","ㄲ","ㅆ"], [KeySpec(id: "ㅣ", label: "ㅣ", sub: "모음", kind: .vowelTap("ㅣ"), flex: 0.88)]))
                rows.append(makeConsRow(KeySpec(id: "l-caret", label: "^", kind: .punct("^"), flex: sideFlex), ["ㅂ","ㅈ","ㄷ","ㄱ","ㅅ"], [KeySpec(id: "ㆍ", label: "ㆍ", sub: "조합", kind: .vowelTap("ㆍ"), flex: 0.88)]))
                rows.append(makeConsRow(KeySpec(id: "l-semi", label: ";", kind: .punct(";"), flex: sideFlex), ["ㅁ","ㄴ","ㅇ","ㄹ","ㅎ"], [KeySpec(id: "ㅡ", label: "ㅡ", sub: "모음", kind: .vowelTap("ㅡ"), flex: 0.88)]))
                rows.append(makeConsRow(KeySpec(id: "l-quest", label: "?", kind: .punct("?"), flex: sideFlex), ["ㅋ","ㅌ","ㅊ","ㅍ"], [
                    KeySpec(id: "moa-v", label: "모음", sub: "긋기", kind: .vowelDrag, flex: 0.94),
                    KeySpec(id: "bksp", label: "⌫", kind: .bksp, flex: 0.94)
                ]))
                rows.append([
                    KeySpec(id: "sym", label: "!#1", kind: .layer(.sym), flex: 0.90),
                    KeySpec(id: "en-btn", label: "ABC", kind: .layer(.en), flex: 0.95),
                    KeySpec(id: "space", label: "스페이스", kind: .space, flex: 2.60),
                    KeySpec(id: "b-dot", label: "⚙", kind: .punct("__SETTINGS__"), flex: 0.72),
                    KeySpec(id: "enter", label: "↵", kind: .enter, flex: 1.07)
                ])
            }
        case .sym:
            let backLayer = prevLayerBeforeSym
            let otherLayer: KeyboardLayer = (backLayer == .en) ? .ko : .en
            let backLabel = (backLayer == .en) ? "ABC" : "한글"
            let otherLabel = (otherLayer == .en) ? "ABC" : "한글"
            rows = [
                ["1","2","3","4","5","6","7","8","9","0"].map { KeySpec(id: "s-\($0)", label: $0, kind: .punct($0)) },
                ["!","?","~","@","#","$","%","&","(",")"].map { KeySpec(id: "s-\($0)", label: $0, kind: .punct($0)) },
                ["-","_","+","=","/",":",";","\"","'"].map { KeySpec(id: "s-\($0)", label: $0, kind: .punct($0)) } + [KeySpec(id: "bksp", label: "⌫", kind: .bksp, flex: 1.35)],
                ["^^","ㅠㅠ","ㅋㅋ","♡","★","…",",","."].map { KeySpec(id: "em-\($0)", label: $0, kind: .punct($0)) },
                [
                    KeySpec(id: "sym-back", label: backLabel, kind: .layer(backLayer), flex: 0.90),
                    KeySpec(id: "sym-other", label: otherLabel, kind: .layer(otherLayer), flex: 0.95),
                    KeySpec(id: "space", label: "스페이스", kind: .space, flex: 2.60),
                    KeySpec(id: "b-dot", label: "⚙", kind: .punct("__SETTINGS__"), flex: 0.72),
                    KeySpec(id: "enter", label: "↵", kind: .enter, flex: 1.07)
                ]
            ]
        case .en:
            let tr: (String) -> String = { self.enShift ? $0.uppercased() : $0 }
            rows = [
                ["q","w","e","r","t","y","u","i","o","p"].map { KeySpec(id: "e-\($0)", label: tr($0), kind: .punct(tr($0))) },
                ["a","s","d","f","g","h","j","k","l"].map { KeySpec(id: "e-\($0)", label: tr($0), kind: .punct(tr($0))) },
                [KeySpec(id: "shift", label: enShift ? "⇪" : "⇧", kind: .shift, flex: 1.35)]
                    + ["z","x","c","v","b","n","m"].map { KeySpec(id: "e-\($0)", label: tr($0), kind: .punct(tr($0))) }
                    + [KeySpec(id: "bksp", label: "⌫", kind: .bksp, flex: 1.35)],
                [
                    KeySpec(id: "sym", label: "!#1", kind: .layer(.sym), flex: 0.90),
                    KeySpec(id: "ko", label: "한글", kind: .layer(.ko), flex: 0.95),
                    KeySpec(id: "space", label: "Space", kind: .space, flex: 1.92),
                    KeySpec(id: "en-punct", label: ".", sub: "!,\"", kind: .enPunct, flex: 0.68),
                    KeySpec(id: "b-dot", label: "⚙", kind: .punct("__SETTINGS__"), flex: 0.72),
                    KeySpec(id: "enter", label: "↵", kind: .enter, flex: 1.07)
                ]
            ]
        }

        if engine.settings.showNumberRow && currentLayer != .sym {
            let numRow = ["1","2","3","4","5","6","7","8","9","0"].map {
                KeySpec(id: "num-\($0)", label: $0, kind: .punct($0), isNumRow: true)
            }
            rows.insert(numRow, at: 0)
        }
        return rows
    }

    private func rebuildKeyboard() {
        forceClearPreviewAndStrokes()
        applyThemeColors()
        updateHeightConstraint()
        keySurface.render(rows: buildLayoutRows(), isDark: isDarkMode(), settings: engine.settings)
    }

    // MARK: - Haptic & Proxy Helpers (CoreHaptics "쫀득 도각!" Tactile Engine)
    private func ensureCoreHapticEngine() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
        if let eng = hapticEngine { return eng }
        do {
            let eng = try CHHapticEngine()
            eng.isAutoShutdownEnabled = true  // 타이핑 멈추면 iOS가 자동 절전 (배터리 소모 제로)
            eng.resetHandler = { [weak self] in
                try? self?.hapticEngine?.start()
            }
            eng.stoppedHandler = { [weak self] _ in
                self?.hapticEngine = nil
            }
            try eng.start()
            hapticEngine = eng
            return eng
        } catch {
            return nil
        }
    }

    private func getFallbackGenerator() -> UIImpactFeedbackGenerator {
        if let g = rigidHaptic { return g }
        let g: UIImpactFeedbackGenerator
        if #available(iOS 17.5, *) {
            g = UIImpactFeedbackGenerator(style: .rigid, view: view)
        } else {
            g = UIImpactFeedbackGenerator(style: .rigid)
        }
        rigidHaptic = g
        return g
    }

    private func playKeySound(id: SystemSoundID) {
        guard engine.settings.soundEnabled else { return }
        AudioServicesPlaySystemSound(id)
    }

    private func fireHaptic(isSnap: Bool) {
        let level = engine.settings.hapticLevel
        guard level > 0 else { return }
        let now = CACurrentMediaTime()
        let minGap: TimeInterval = isSnap ? 0.040 : 0.026
        guard (now - lastHapticTime) >= minGap else { return }
        lastHapticTime = now

        if let eng = ensureCoreHapticEngine() {
            do {
                var events: [CHHapticEvent] = []
                if isSnap {
                    // 트랙패드·연속지우기용 가벼운 틱
                    let tick = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: level == 1 ? 0.42 : 0.58),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.80)
                        ],
                        relativeTime: 0
                    )
                    events = [tick]
                } else if level == 1 {
                    // 1: 담백 (깔끔한 단일 톡)
                    events = [
                        CHHapticEvent(
                            eventType: .hapticTransient,
                            parameters: [
                                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.75),
                                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
                            ],
                            relativeTime: 0
                        )
                    ]
                } else if level == 2 {
                    // 2: 쫀득 (윤활 기계식 키캡 느낌 — 선명한 톡 + 11ms 뒤 부드러운 도각 여운)
                    let snap = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.92),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.76)
                        ],
                        relativeTime: 0
                    )
                    let thock = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.54),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.18)
                        ],
                        relativeTime: 0.011
                    )
                    events = [snap, thock]
                } else {
                    // 3: 묵직 (강한 타격감 + 깊은 도각)
                    let snap = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.62)
                        ],
                        relativeTime: 0
                    )
                    let thock = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.76),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.14)
                        ],
                        relativeTime: 0.013
                    )
                    events = [snap, thock]
                }
                let pattern = try CHHapticPattern(events: events, parameters: [])
                let player = try eng.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {
                hapticEngine = nil
            }
        }

        // CoreHaptics 불가 시 폴백
        let intensity: CGFloat = isSnap ? 0.5 : (level == 1 ? 0.65 : (level == 2 ? 0.88 : 1.0))
        let g = getFallbackGenerator()
        g.impactOccurred(intensity: intensity)
        g.prepare()
    }

    private func applyEdit(_ edit: ProxyEdit) {
        for _ in 0..<edit.deleteCount {
            textDocumentProxy.deleteBackward()
        }
        if !edit.insertText.isEmpty {
            textDocumentProxy.insertText(edit.insertText)
        }
    }

    private func stopBkspRepeat() {
        bkspDelayTimer?.invalidate(); bkspDelayTimer = nil
        bkspRepeatTimer?.invalidate(); bkspRepeatTimer = nil
        bkspRepeatCount = 0
    }

    private func hasActivePreviewStroke() -> Bool {
        for s in activeStrokes.values where !s.committed {
            switch s.spec.kind {
            case .cons, .vowelDrag, .enPunct:
                return true
            default:
                break
            }
        }
        return false
    }

    private func forceClearPreviewAndStrokes() {
        stopBkspRepeat()
        for s in activeStrokes.values {
            s.keyView.setPressed(false)
        }
        activeStrokes.removeAll()
        previewHideWorkItem?.cancel()
        previewHideWorkItem = nil
        previewWatchdogItem?.cancel()
        previewWatchdogItem = nil
        previewToken &+= 1
        previewBubble.layer.removeAllAnimations()
        previewLabel.layer.removeAllAnimations()
        previewBubble.alpha = 0
        previewBubble.transform = .identity
        previewLabel.transform = .identity
        previewBubble.isHidden = true
        lastPreviewKeyView = nil
        lastPreviewText = ""
    }

    private func schedulePreviewWatchdog(token: Int) {
        previewWatchdogItem?.cancel()
        let wd = DispatchWorkItem { [weak self] in
            guard let self = self, self.previewToken == token else { return }
            // 2.2초 이상 터치 변화 없이 창이 떠 있으면 고착 방지로 자동 숨김
            self.hidePreviewSmoothly(delay: 0.0)
        }
        previewWatchdogItem = wd
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: wd)
    }

    private func showPreview(text: String, above keyView: KeyCapView, isComposed: Bool = false) {
        previewHideWorkItem?.cancel()
        previewHideWorkItem = nil
        previewToken &+= 1
        let token = previewToken
        schedulePreviewWatchdog(token: token)

        let pal = currentPalette()
        let keyRect = keyView.convert(keyView.bounds, to: view)
        let w: CGFloat = 56
        let h: CGFloat = 48
        let x = max(6, min(view.bounds.width - w - 6, keyRect.midX - w / 2.0))
        let y = max(2, keyRect.minY - h - 10)
        let targetFrame = CGRect(x: x, y: y, width: w, height: h)

        let wasHidden = previewBubble.isHidden || previewBubble.alpha < 0.05
        let keyChanged = (lastPreviewKeyView !== keyView)
        let textChanged = (lastPreviewText != text)
        lastPreviewKeyView = keyView
        lastPreviewText = text

        previewLabel.text = text
        previewLabel.textColor = isComposed ? pal.accent : pal.text
        view.bringSubviewToFront(previewBubble)

        if wasHidden {
            previewBubble.layer.removeAllAnimations()
            previewBubble.transform = .identity
            previewBubble.frame = targetFrame
            previewGlass.frame = previewBubble.bounds
            previewLabel.frame = previewGlass.contentView.bounds
            previewBubble.isHidden = false
            previewBubble.alpha = 0
            previewBubble.transform = CGAffineTransform(translationX: 0, y: 6).scaledBy(x: 0.88, y: 0.88)
            UIView.animate(
                withDuration: 0.13,
                delay: 0,
                usingSpringWithDamping: 0.82,
                initialSpringVelocity: 0.6,
                options: [.beginFromCurrentState, .allowUserInteraction]
            ) {
                self.previewBubble.alpha = 1
                self.previewBubble.transform = .identity
            }
        } else if keyChanged {
            UIView.animate(
                withDuration: 0.10,
                delay: 0,
                options: [.beginFromCurrentState, .curveEaseOut, .allowUserInteraction]
            ) {
                self.previewBubble.alpha = 1
                self.previewBubble.transform = .identity
                self.previewBubble.frame = targetFrame
                self.previewGlass.frame = self.previewBubble.bounds
                self.previewLabel.frame = self.previewGlass.contentView.bounds
            }
        } else {
            if previewBubble.alpha < 1 {
                UIView.animate(withDuration: 0.08, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                    self.previewBubble.alpha = 1
                    self.previewBubble.transform = .identity
                }
            }
            if textChanged {
                previewLabel.transform = CGAffineTransform(scaleX: 0.90, y: 0.90)
                UIView.animate(withDuration: 0.11, delay: 0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0.4, options: [.beginFromCurrentState, .allowUserInteraction]) {
                    self.previewLabel.transform = .identity
                }
            }
        }
    }

    private func hidePreviewSmoothly(delay: TimeInterval = 0.075) {
        previewHideWorkItem?.cancel()
        previewWatchdogItem?.cancel()
        previewWatchdogItem = nil
        let token = previewToken
        let item = DispatchWorkItem { [weak self] in
            guard let self = self, self.previewToken == token else { return }
            UIView.animate(
                withDuration: 0.13,
                delay: 0,
                options: [.beginFromCurrentState, .curveEaseOut, .allowUserInteraction],
                animations: {
                    self.previewBubble.alpha = 0
                    self.previewBubble.transform = CGAffineTransform(translationX: 0, y: 4).scaledBy(x: 0.92, y: 0.92)
                },
                completion: { _ in
                    if self.previewToken == token {
                        self.previewBubble.isHidden = true
                        self.previewBubble.transform = .identity
                    }
                }
            )
        }
        previewHideWorkItem = item
        if delay <= 0 {
            DispatchQueue.main.async(execute: item)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    // MARK: - KeySurfaceDelegate (Multi-touch, Swipe, Trackpad, Word Delete)
    func surfaceDidTouchDown(_ surface: KeySurfaceView, touch: UITouch, keyView: KeyCapView, point: CGPoint) {
        let tid = ObjectIdentifier(touch)

        // Multi-touch handoff: commit earlier active drag strokes immediately
        if engine.settings.multitouchHandoff && !activeStrokes.isEmpty {
            for (oldId, oldStroke) in activeStrokes where oldId != tid && !oldStroke.committed {
                commitStroke(oldStroke)
            }
            if !hasActivePreviewStroke() {
                hidePreviewSmoothly()
            }
        }

        keyView.setPressed(true)
        fireHaptic(isSnap: false)
        switch keyView.spec.kind {
        case .bksp:
            playKeySound(id: 1155)
        case .space, .enter, .layer, .shift, .globe:
            playKeySound(id: 1156)
        default:
            playKeySound(id: 1104)
        }

        let stroke = ActiveStroke(keyView: keyView, point: point)

        switch keyView.spec.kind {
        case .bksp:
            stroke.committed = true
            engine.recordBackspace()
            applyEdit(automaton.backspace(contextBefore: textDocumentProxy.documentContextBeforeInput))
            stopBkspRepeat()
            bkspDelayTimer = Timer.scheduledTimer(withTimeInterval: 0.32, repeats: false) { [weak self] _ in
                guard let self = self else { return }
                self.bkspRepeatCount = 0
                self.bkspRepeatTimer = Timer.scheduledTimer(withTimeInterval: 0.068, repeats: true) { [weak self] _ in
                    guard let self = self else { return }
                    self.bkspRepeatCount += 1
                    if self.bkspRepeatCount <= 8 {
                        // 초반 0.5초: 1글자씩 확확 삭제
                        self.automaton.resetComposition()
                        self.textDocumentProxy.deleteBackward()
                        self.fireHaptic(isSnap: true)
                        self.playKeySound(id: 1155)
                    } else if self.bkspRepeatCount % 2 == 0 {
                        // 계속 누르고 있으면: 아이폰 순정처럼 단어 단위로 쭉쭉 삭제!
                        self.deleteWordBeforeCursor()
                        self.fireHaptic(isSnap: true)
                        self.playKeySound(id: 1155)
                    }
                }
            }
            activeStrokes[tid] = stroke

        case .space:
            activeStrokes[tid] = stroke

        case .cons(let c):
            activeStrokes[tid] = stroke
            showPreview(text: c, above: keyView)

        case .vowelDrag:
            activeStrokes[tid] = stroke
            showPreview(text: "ㆍ", above: keyView)

        case .vowelTap(let v):
            stroke.committed = true
            applyEdit(automaton.inputVowel(v))
            engine.recordNonSwipeCommit(isConsTap: false)
            activeStrokes[tid] = stroke

        case .punct(let str):
            stroke.committed = true
            if str == "__SETTINGS__" {
                toggleSymEditor()
                activeStrokes[tid] = stroke
                return
            }
            applyEdit(automaton.inputLiteral(str))
            engine.recordNonSwipeCommit(isConsTap: false)
            if currentLayer == .en && enShift && str.count == 1 && str == str.uppercased() && str != str.lowercased() {
                enShift = false
                rebuildKeyboard()
            }
            activeStrokes[tid] = stroke

        case .enter:
            stroke.committed = true
            applyEdit(automaton.inputLiteral("\n"))
            engine.recordNonSwipeCommit(isConsTap: false)
            activeStrokes[tid] = stroke

        case .enPunct:
            stroke.enPunctChar = "."
            activeStrokes[tid] = stroke
            showPreview(text: ".", above: keyView)

        case .layer(let target):
            stroke.committed = true
            if target == .sym && currentLayer != .sym {
                prevLayerBeforeSym = currentLayer
            }
            currentLayer = target
            rebuildKeyboard()
            activeStrokes[tid] = stroke

        case .shift:
            stroke.committed = true
            enShift.toggle()
            rebuildKeyboard()
            activeStrokes[tid] = stroke

        case .globe:
            stroke.committed = true
            advanceToNextInputMode()
            activeStrokes[tid] = stroke
        }
    }

    func surfaceDidTouchMove(_ surface: KeySurfaceView, touch: UITouch, point: CGPoint) {
        let tid = ObjectIdentifier(touch)
        guard let stroke = activeStrokes[tid] else { return }

        // Backspace left-swipe -> word delete
        if case .bksp = stroke.spec.kind {
            if !stroke.wordDeleted && (point.x - stroke.startPoint.x) <= -38 {
                stroke.wordDeleted = true
                stopBkspRepeat()
                deleteWordBeforeCursor()
                fireHaptic(isSnap: true)
            }
            return
        }

        // Spacebar trackpad cursor glide
        if case .space = stroke.spec.kind {
            if !stroke.trackpadActive && abs(point.x - stroke.startPoint.x) >= 14 {
                stroke.trackpadActive = true
                stroke.lastTrackX = point.x
                automaton.resetComposition()
            }
            if stroke.trackpadActive {
                let deltaX = point.x - stroke.lastTrackX
                let steps = Int(deltaX / 14.0)
                if steps != 0 {
                    stroke.lastTrackX += CGFloat(steps) * 14.0
                    textDocumentProxy.adjustTextPosition(byCharacterOffset: steps)
                    fireHaptic(isSnap: true)
                }
            }
            return
        }

        guard !stroke.committed else { return }

        // 영문 기호 플릭 키: 탭(.) / 위(!) / 왼(,) / 오른(") / 아래(?)
        if case .enPunct = stroke.spec.kind {
            let dx = Double(point.x - stroke.startPoint.x)
            let dy = Double(point.y - stroke.startPoint.y)
            let dist = hypot(dx, dy)
            let ch: String
            let flicked: Bool
            if dist < 16.0 {
                ch = "."
                flicked = false
            } else if abs(dx) >= abs(dy) {
                ch = (dx < 0) ? "," : "\""
                flicked = true
            } else {
                ch = (dy < 0) ? "!" : "?"
                flicked = true
            }
            stroke.enPunctChar = ch
            showPreview(text: ch, above: stroke.keyView, isComposed: flicked)
            return
        }

        let consKey: String
        switch stroke.spec.kind {
        case .cons(let c): consKey = c
        case .vowelDrag:   consKey = "모음"
        default: return
        }

        let baseDead = (consKey == "모음") ? max(10.0, engine.settings.deadzone * 0.75) : engine.settings.deadzone

        if stroke.segments.isEmpty {
            let dx = Double(point.x - stroke.startPoint.x)
            let dy = Double(point.y - stroke.startPoint.y)
            let dist = hypot(dx, dy)
            if dist >= baseDead {
                let res = engine.classifyDirection(dx: dx, dy: dy, consKey: consKey)
                let reqDist = res.dir.isDiagonal ? (baseDead * engine.settings.diagWeight) : baseDead
                if dist >= reqDist && engine.resolveVowel(for: [res.dir]) != nil {
                    stroke.segments.append(res.dir)
                    stroke.extreme = point
                    stroke.maxDistFromStart = dist
                    stroke.firstAngleDeg = res.deg
                }
            }
        } else if stroke.segments.count == 1 {
            // 직진 방향 투영(prog)이 전진할 때만 extreme 갱신 -> 90도 꺾기(ㅘ/ㅙ/ㅝ/ㅞ) 시 꼭짓점이 밀리지 않음!
            let curDir = stroke.segments[0]
            let (ux, uy) = curDir.unitVector
            let prog = Double(point.x - stroke.extreme.x) * ux + Double(point.y - stroke.extreme.y) * uy
            if prog > 0 {
                stroke.extreme = point
                let fullDx = Double(point.x - stroke.startPoint.x)
                let fullDy = Double(point.y - stroke.startPoint.y)
                let fullDist = hypot(fullDx, fullDy)
                if fullDist > stroke.maxDistFromStart {
                    stroke.maxDistFromStart = fullDist
                }
                // 초반 34pt 이내 직진 중에는 전체 벡터로 첫 방향(우/으 등)을 정밀 보정
                if fullDist <= 38.0 {
                    let res = engine.classifyDirection(dx: fullDx, dy: fullDy, consKey: consKey)
                    let reqDist = res.dir.isDiagonal ? (baseDead * engine.settings.diagWeight) : baseDead
                    if fullDist >= reqDist && engine.resolveVowel(for: [res.dir]) != nil {
                        stroke.segments[0] = res.dir
                        stroke.firstAngleDeg = res.deg
                    }
                }
            }
            // 꺾기 거리: ㅘ/ㅝ/ㅐ/ㅔ/ㅚ/ㅟ는 16pt로 가볍게, 대각선 ㅡ→ㅢ만 22pt로 오폭 방지
            let turnThresh: Double = curDir.isDiagonal ? 22.0 : 16.0
            let ex = Double(point.x - stroke.extreme.x)
            let ey = Double(point.y - stroke.extreme.y)
            if hypot(ex, ey) >= turnThresh {
                let res = engine.classifyDirection(dx: ex, dy: ey, consKey: consKey, applyDlurGuard: false)
                if res.dir != curDir {
                    let cand = [curDir, res.dir]
                    if engine.resolveVowel(for: cand) != nil {
                        stroke.segments.append(res.dir)
                        stroke.anchor = stroke.extreme
                        stroke.extreme = point
                    }
                }
            }
        } else {
            // 3·4단계 꺾기(ㅙ/ㅞ/ㅑ/ㅕ/ㅛ/ㅠ/ㅒ/ㅖ)는 이미 복모음 의도가 확실하므로 12pt로 아주 작고 경쾌하게!
            let curDir = stroke.segments.last!
            let (ux, uy) = curDir.unitVector
            let prog = Double(point.x - stroke.extreme.x) * ux + Double(point.y - stroke.extreme.y) * uy
            if prog > 0 {
                stroke.extreme = point
            }
            let ex = Double(point.x - stroke.extreme.x)
            let ey = Double(point.y - stroke.extreme.y)
            if hypot(ex, ey) >= 12.0 {
                let res = engine.classifyDirection(dx: ex, dy: ey, consKey: consKey, applyDlurGuard: false)
                if res.dir != curDir {
                    let cand = stroke.segments + [res.dir]
                    if engine.resolveVowel(for: cand) != nil {
                        stroke.segments.append(res.dir)
                        stroke.anchor = stroke.extreme
                        stroke.extreme = point
                    }
                }
            }
        }

        let previewText: String
        let composed: Bool
        if let v = engine.resolveVowel(for: stroke.segments) {
            previewText = (consKey == "모음") ? v : HangulAutomaton.compose(cho: consKey, jung: v)
            composed = true
        } else {
            previewText = (consKey == "모음") ? "ㆍ" : consKey
            composed = false
        }
        showPreview(text: previewText, above: stroke.keyView, isComposed: composed)
    }

    func surfaceDidTouchEnd(_ surface: KeySurfaceView, touch: UITouch, cancelled: Bool) {
        let tid = ObjectIdentifier(touch)
        guard let stroke = activeStrokes.removeValue(forKey: tid) else { return }
        stroke.keyView.setPressed(false)

        if case .bksp = stroke.spec.kind {
            stopBkspRepeat()
        } else if case .space = stroke.spec.kind {
            if !stroke.trackpadActive && !stroke.committed {
                commitSpaceTap()
            }
        } else if !stroke.committed {
            commitStroke(stroke)
        }

        if !hasActivePreviewStroke() {
            hidePreviewSmoothly()
        }
    }

    private func commitStroke(_ stroke: ActiveStroke) {
        guard !stroke.committed else { return }
        stroke.committed = true
        stroke.keyView.setPressed(false)

        switch stroke.spec.kind {
        case .cons(let c):
            if let vowel = engine.resolveVowel(for: stroke.segments), let firstDir = stroke.segments.first {
                applyEdit(automaton.inputConsonantVowel(cons: c, vowel: vowel))
                engine.recordCommittedSwipe(cons: c, dir: firstDir, deg: stroke.firstAngleDeg)
            } else {
                applyEdit(automaton.inputConsonant(c))
                engine.recordNonSwipeCommit(isConsTap: true)
            }
        case .vowelDrag:
            let vowel = engine.resolveVowel(for: stroke.segments) ?? "ㆍ"
            applyEdit(automaton.inputVowel(vowel))
            if let firstDir = stroke.segments.first {
                engine.recordCommittedSwipe(cons: "모음", dir: firstDir, deg: stroke.firstAngleDeg)
            }
        case .enPunct:
            applyEdit(automaton.inputLiteral(stroke.enPunctChar))
            engine.recordNonSwipeCommit(isConsTap: false)
        default:
            break
        }
    }

    private func commitSpaceTap() {
        let now = Date().timeIntervalSince1970
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if engine.settings.doubleSpacePeriod,
           (now - lastSpaceTapTime) < 0.34,
           before.count >= 2,
           before.hasSuffix(" "),
           let prevChar = before.dropLast().last,
           !" .!?\n".contains(prevChar) {
            automaton.resetComposition()
            textDocumentProxy.deleteBackward()
            textDocumentProxy.insertText(". ")
            lastSpaceTapTime = 0
        } else {
            applyEdit(automaton.inputLiteral(" "))
            lastSpaceTapTime = now
        }
        engine.recordNonSwipeCommit(isConsTap: false)
    }

    private func deleteWordBeforeCursor() {
        automaton.resetComposition()
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else { return }
        let chars = Array(before)
        var i = chars.count - 1
        while i >= 0 && (chars[i] == " " || chars[i] == "\t") { i -= 1 }
        while i >= 0 && chars[i] != " " && chars[i] != "\n" { i -= 1 }
        let count = chars.count - 1 - i
        for _ in 0..<max(1, count) {
            textDocumentProxy.deleteBackward()
        }
    }
}
