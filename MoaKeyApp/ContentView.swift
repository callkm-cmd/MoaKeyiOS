import SwiftUI

struct ContentView: View {
    @State private var settings = MoaConfigStore.shared.load()
    @State private var testText = ""
    @State private var selectedCons = "ALL"
    @State private var selectedDir: VowelDir = .R
    @State private var newSymbol = ""
    @State private var importJSONText = ""
    @State private var toastMsg: String?

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("1. 아이폰 키보드 활성화 방법")) {
                    Text("설정 → 일반 → 키보드 → 키보드 → 새로운 키보드 추가 → '모아키' 선택 후, '전체 접근 허용'을 켜면 햅틱과 자음·모음 오토튜닝이 연동됩니다.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    TextField("여기서 모아키로 바로 테스트해 보세요", text: $testText)
                }

                Section(header: Text("2. 키보드 모드 & 편의기능")) {
                    Toggle("🔥 개고수 모드 (모음 키 숨김 · 자음 5열 확장)", isOn: $settings.proMode)
                    Toggle("한손 모아키 모드", isOn: $settings.oneHandMode)
                    Toggle("상단 숫자 행 표시", isOn: $settings.showNumberRow)
                    Toggle("스페이스 2연타 마침표", isOn: $settings.doubleSpacePeriod)
                    Toggle("DLUR 대각선 오타 보정", isOn: $settings.dlurGuard)
                    Toggle("멀티터치 즉시 확정", isOn: $settings.multitouchHandoff)

                    Picker("햅틱 강도", selection: $settings.hapticLevel) {
                        Text("끔").tag(0)
                        Text("약").tag(1)
                        Text("중").tag(2)
                        Text("강").tag(3)
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading) {
                        Text("키보드 높이: \(Int(settings.keyboardHeight)) pt")
                        Slider(value: $settings.keyboardHeight, in: 220...320, step: 4)
                    }

                    VStack(alignment: .leading) {
                        Text("양옆 특수기호 폭: \(Int(round(settings.sideSymbolWidth * 100)))%")
                        Slider(value: $settings.sideSymbolWidth, in: 0.25...1.0, step: 0.05)
                    }
                }

                Section(header: Text("3. 자음·모음별 오토튜닝 (\(settings.autoTuneCount)건 학습)")) {
                    Toggle("🧠 오토튜닝 사용 (오타→⌫→재입력 학습)", isOn: $settings.autoTuneEnabled)
                    Toggle("자음별 분리 학습", isOn: $settings.perConsonantAutoTune)
                    Toggle("학습 완료 녹색 점 표시", isOn: $settings.showTuneDot)
                    Picker("삼성 APK 각도 프리셋", selection: $settings.preset) {
                        ForEach(MoaPreset.allCases, id: \.self) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .onChange(of: settings.preset) { newPreset in
                        settings.globalCones = newPreset.defaultCones
                        save()
                    }
                    Button("오토튜닝 학습 초기화", role: .destructive) {
                        settings.globalCones = settings.preset.defaultCones
                        settings.consCones = [:]
                        settings.autoTuneCount = 0
                        settings.autoTuneLogs = []
                        save()
                        showToast("학습 데이터가 초기화되었습니다")
                    }
                }

                Section(header: Text("4. 자음 × 모음별 개별 각도 미세 조정")) {
                    Picker("대상 자음", selection: $selectedCons) {
                        ForEach(MoaSettings.consonantKeys, id: \.self) { k in
                            Text(k == "ALL" ? "전체 공통" : (settings.hasConsOverride(k) ? "\(k) ●" : k)).tag(k)
                        }
                    }
                    Picker("모음 방향", selection: $selectedDir) {
                        ForEach(VowelDir.allCases, id: \.self) { d in
                            Text("\(d.vowelLabel) (\(d.arrow))").tag(d)
                        }
                    }

                    let cone = settings.effectiveCone(consKey: selectedCons, dir: selectedDir)
                    VStack(alignment: .leading) {
                        Text("중심각 오프셋: \(Int(cone.offset))°")
                        Slider(
                            value: Binding(
                                get: { cone.offset },
                                set: { setCone(offset: $0, width: cone.width) }
                            ),
                            in: -22...22, step: 1
                        )
                    }
                    VStack(alignment: .leading) {
                        Text("인식 폭: \(Int(cone.width))° (0° = 끄기)")
                        Slider(
                            value: Binding(
                                get: { cone.width },
                                set: { setCone(offset: cone.offset, width: $0) }
                            ),
                            in: 0...76, step: 2
                        )
                    }
                }

                Section(header: Text("5. 자주 쓰는 특수문자 관리")) {
                    HStack {
                        TextField("기호 추가 (예: ^^, 「」, ※)", text: $newSymbol)
                        Button("추가") {
                            let s = newSymbol.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !s.isEmpty && !settings.quickSymbols.contains(s) {
                                settings.quickSymbols.insert(s, at: 0)
                                newSymbol = ""
                                save()
                            }
                        }
                    }
                    Text("현재 등록: \(settings.quickSymbols.joined(separator: "  "))")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Button("특수문자 기본값 복원") {
                        settings.quickSymbols = MoaSettings.defaultQuickSymbols
                        save()
                    }
                }

                Section(header: Text("6. 튜닝 백업 / 복원 (JSON)")) {
                    Button("현재 설정 JSON 클립보드 복사") {
                        if let json = MoaConfigStore.shared.exportJSON(settings) {
                            UIPasteboard.general.string = json
                            showToast("설정 JSON이 복사되었습니다")
                        }
                    }
                    HStack {
                        TextField("JSON 붙여넣기", text: $importJSONText)
                        Button("적용") {
                            if let loaded = MoaConfigStore.shared.importJSON(importJSONText) {
                                settings = loaded
                                importJSONText = ""
                                showToast("설정을 불러왔습니다")
                            } else {
                                showToast("올바른 JSON 형식이 아닙니다")
                            }
                        }
                    }
                }
            }
            .navigationTitle("모아키 설정")
            .onChange(of: settings.proMode) { _ in save() }
            .onChange(of: settings.oneHandMode) { _ in save() }
            .onChange(of: settings.showNumberRow) { _ in save() }
            .onChange(of: settings.doubleSpacePeriod) { _ in save() }
            .onChange(of: settings.dlurGuard) { _ in save() }
            .onChange(of: settings.multitouchHandoff) { _ in save() }
            .onChange(of: settings.hapticLevel) { _ in save() }
            .onChange(of: settings.keyboardHeight) { _ in save() }
            .onChange(of: settings.sideSymbolWidth) { _ in save() }
            .onChange(of: settings.showTuneDot) { _ in save() }
            .onChange(of: settings.autoTuneEnabled) { _ in save() }
            .onChange(of: settings.perConsonantAutoTune) { _ in save() }
            .overlay(alignment: .top) {
                if let msg = toastMsg {
                    Text(msg)
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.82))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                        .padding(.top, 8)
                }
            }
        }
    }

    private func setCone(offset: Double, width: Double) {
        let updated = VowelCone(offset: offset, width: width)
        if selectedCons == "ALL" {
            settings.globalCones[selectedDir.rawValue] = updated
        } else {
            if settings.consCones[selectedCons] == nil {
                settings.consCones[selectedCons] = [:]
            }
            settings.consCones[selectedCons]?[selectedDir.rawValue] = updated
        }
        save()
    }

    private func save() {
        MoaConfigStore.shared.save(settings)
    }

    private func showToast(_ msg: String) {
        toastMsg = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if toastMsg == msg { toastMsg = nil }
        }
    }
}
