import Foundation

public struct ProxyEdit {
    public let deleteCount: Int
    public let insertText: String

    public init(deleteCount: Int, insertText: String) {
        self.deleteCount = deleteCount
        self.insertText = insertText
    }
}

public final class HangulAutomaton {
    public static let choList = ["ㄱ","ㄲ","ㄴ","ㄷ","ㄸ","ㄹ","ㅁ","ㅂ","ㅃ","ㅅ","ㅆ","ㅇ","ㅈ","ㅉ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ"]
    public static let jungList = ["ㅏ","ㅐ","ㅑ","ㅒ","ㅓ","ㅔ","ㅕ","ㅖ","ㅗ","ㅘ","ㅙ","ㅚ","ㅛ","ㅜ","ㅝ","ㅞ","ㅟ","ㅠ","ㅡ","ㅢ","ㅣ"]
    public static let jongList = ["","ㄱ","ㄲ","ㄳ","ㄴ","ㄵ","ㄶ","ㄷ","ㄹ","ㄺ","ㄻ","ㄼ","ㄽ","ㄾ","ㄿ","ㅀ","ㅁ","ㅂ","ㅄ","ㅅ","ㅆ","ㅇ","ㅈ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ"]

    private static let compoundJong: [String: String] = [
        "ㄱㅅ": "ㄳ", "ㄴㅈ": "ㄵ", "ㄴㅎ": "ㄶ",
        "ㄹㄱ": "ㄺ", "ㄹㅁ": "ㄻ", "ㄹㅂ": "ㄼ", "ㄹㅅ": "ㄽ", "ㄹㅌ": "ㄾ", "ㄹㅍ": "ㄿ", "ㄹㅎ": "ㅀ",
        "ㅂㅅ": "ㅄ"
    ]

    private static let splitJong: [String: (String, String)] = {
        var map: [String: (String, String)] = [:]
        for (pair, comp) in compoundJong {
            let chars = Array(pair)
            map[comp] = (String(chars[0]), String(chars[1]))
        }
        return map
    }()

    private static let decomposeJung: [String: (String, String)] = [
        "ㅐ": ("ㅏ", "ㅣ"), "ㅒ": ("ㅑ", "ㅣ"), "ㅔ": ("ㅓ", "ㅣ"), "ㅖ": ("ㅕ", "ㅣ"),
        "ㅘ": ("ㅗ", "ㅏ"), "ㅙ": ("ㅘ", "ㅣ"), "ㅚ": ("ㅗ", "ㅣ"),
        "ㅝ": ("ㅜ", "ㅓ"), "ㅞ": ("ㅝ", "ㅣ"), "ㅟ": ("ㅜ", "ㅣ"), "ㅢ": ("ㅡ", "ㅣ")
    ]

    private static let vowelCombine: [String: String] = [
        "ㆍ+ㆍ": "ᆢ", "ᆢ+ㆍ": "ㆍ",
        "ㆍ+ㅡ": "ㅗ", "ᆢ+ㅡ": "ㅛ",
        "ㆍ+ㅣ": "ㅓ", "ᆢ+ㅣ": "ㅕ",
        "ㅡ+ㆍ": "ㅜ", "ㅜ+ㆍ": "ㅠ", "ㅠ+ㆍ": "ㅜ",
        "ㅡ+ㅣ": "ㅢ", "ㅣ+ㆍ": "ㅏ", "ㅏ+ㆍ": "ㅑ", "ㅑ+ㆍ": "ㅏ",
        "ㅏ+ㅣ": "ㅐ", "ㅑ+ㅣ": "ㅒ", "ㅐ+ㆍ": "ㅒ",
        "ㅓ+ㆍ": "ㅕ", "ㅕ+ㆍ": "ㅓ", "ㅓ+ㅣ": "ㅔ", "ㅕ+ㅣ": "ㅖ", "ㅔ+ㆍ": "ㅖ",
        "ㅗ+ㆍ": "ㅛ", "ㅛ+ㆍ": "ㅗ", "ㅗ+ㅣ": "ㅚ", "ㅗ+ㅏ": "ㅘ", "ㅘ+ㅣ": "ㅙ", "ㅚ+ㆍ": "ㅘ",
        "ㅜ+ㅣ": "ㅟ", "ㅜ+ㅓ": "ㅝ", "ㅝ+ㅣ": "ㅞ", "ㅟ+ㆍ": "ㅝ"
    ]

    private var cho: String = ""
    private var jung: String = ""
    private var jong: String = ""
    private var pendingDot: String = ""
    private var displayedLength: Int = 0

    public init() {}

    public static func compose(cho: String, jung: String, jong: String = "") -> String {
        if !cho.isEmpty, !jung.isEmpty,
           let ci = choList.firstIndex(of: cho),
           let ji = jungList.firstIndex(of: jung),
           let ki = jongList.firstIndex(of: jong) {
            let scalar = 0xAC00 + (ci * 21 + ji) * 28 + ki
            if let u = UnicodeScalar(scalar) {
                return String(Character(u))
            }
        }
        return cho + jung + jong
    }

    private func currentActiveText() -> String {
        if !cho.isEmpty && !jung.isEmpty {
            return Self.compose(cho: cho, jung: jung, jong: jong)
        } else if !cho.isEmpty && !pendingDot.isEmpty {
            return cho + pendingDot
        } else if !cho.isEmpty {
            return cho
        } else if !jung.isEmpty {
            return jung
        } else if !pendingDot.isEmpty {
            return pendingDot
        }
        return ""
    }

    public func resetComposition() {
        cho = ""
        jung = ""
        jong = ""
        pendingDot = ""
        displayedLength = 0
    }

    public func inputConsonantVowel(cons: String, vowel: String) -> ProxyEdit {
        // Flush previous active syllable by keeping it in proxy and starting a fresh syllable
        cho = cons
        jung = vowel
        jong = ""
        pendingDot = ""
        let text = currentActiveText()
        displayedLength = text.count
        return ProxyEdit(deleteCount: 0, insertText: text)
    }

    public func inputConsonant(_ cons: String) -> ProxyEdit {
        if !pendingDot.isEmpty {
            cho = cons
            jung = ""
            jong = ""
            pendingDot = ""
            let text = currentActiveText()
            displayedLength = text.count
            return ProxyEdit(deleteCount: 0, insertText: text)
        }

        if cho.isEmpty && jung.isEmpty {
            cho = cons
            let text = currentActiveText()
            displayedLength = text.count
            return ProxyEdit(deleteCount: 0, insertText: text)
        }

        if !cho.isEmpty && jung.isEmpty {
            cho = cons
            let text = currentActiveText()
            displayedLength = text.count
            return ProxyEdit(deleteCount: 0, insertText: text)
        }

        if !cho.isEmpty && !jung.isEmpty && jong.isEmpty {
            if Self.jongList.contains(cons) {
                let prevLen = displayedLength
                jong = cons
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: prevLen, insertText: text)
            } else {
                cho = cons
                jung = ""
                jong = ""
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: 0, insertText: text)
            }
        }

        if !cho.isEmpty && !jung.isEmpty && !jong.isEmpty {
            if let combined = Self.compoundJong[jong + cons] {
                let prevLen = displayedLength
                jong = combined
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: prevLen, insertText: text)
            } else {
                cho = cons
                jung = ""
                jong = ""
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: 0, insertText: text)
            }
        }

        return ProxyEdit(deleteCount: 0, insertText: cons)
    }

    public func inputVowel(_ v: String) -> ProxyEdit {
        let prevLen = displayedLength

        if v == "ㆍ" {
            if !jong.isEmpty {
                if let (j1, j2) = Self.splitJong[jong] {
                    jong = j1
                    let finalized = currentActiveText()
                    cho = j2
                    jung = ""
                    jong = ""
                    pendingDot = "ㆍ"
                    let nextText = currentActiveText()
                    displayedLength = nextText.count
                    return ProxyEdit(deleteCount: prevLen, insertText: finalized + nextText)
                } else {
                    let moved = jong
                    jong = ""
                    let finalized = currentActiveText()
                    cho = moved
                    jung = ""
                    pendingDot = "ㆍ"
                    let nextText = currentActiveText()
                    displayedLength = nextText.count
                    return ProxyEdit(deleteCount: prevLen, insertText: finalized + nextText)
                }
            }
            if !jung.isEmpty {
                if let combined = Self.vowelCombine[jung + "+ㆍ"] {
                    jung = combined
                    let text = currentActiveText()
                    displayedLength = text.count
                    return ProxyEdit(deleteCount: prevLen, insertText: text)
                }
                cho = ""; jung = ""; jong = ""; pendingDot = "ㆍ"
                displayedLength = 1
                return ProxyEdit(deleteCount: 0, insertText: "ㆍ")
            }
            if !pendingDot.isEmpty {
                pendingDot = Self.vowelCombine[pendingDot + "+ㆍ"] ?? "ㆍ"
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: prevLen, insertText: text)
            }
            pendingDot = "ㆍ"
            let text = currentActiveText()
            displayedLength = text.count
            return ProxyEdit(deleteCount: prevLen, insertText: text)
        }

        if !pendingDot.isEmpty {
            if let combined = Self.vowelCombine[pendingDot + "+" + v] {
                pendingDot = ""
                jung = combined
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: prevLen, insertText: text)
            }
            cho = ""; jung = v; jong = ""; pendingDot = ""
            displayedLength = 1
            return ProxyEdit(deleteCount: 0, insertText: v)
        }

        if !cho.isEmpty && jung.isEmpty {
            jung = v
            let text = currentActiveText()
            displayedLength = text.count
            return ProxyEdit(deleteCount: prevLen, insertText: text)
        }

        if !cho.isEmpty && !jung.isEmpty && jong.isEmpty {
            if let combined = Self.vowelCombine[jung + "+" + v] {
                jung = combined
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: prevLen, insertText: text)
            }
            cho = ""; jung = v; jong = ""
            displayedLength = 1
            return ProxyEdit(deleteCount: 0, insertText: v)
        }

        if !cho.isEmpty && !jung.isEmpty && !jong.isEmpty {
            if let (j1, j2) = Self.splitJong[jong] {
                jong = j1
                let finalized = currentActiveText()
                cho = j2
                jung = v
                jong = ""
                let nextText = currentActiveText()
                displayedLength = nextText.count
                return ProxyEdit(deleteCount: prevLen, insertText: finalized + nextText)
            } else {
                let moved = jong
                jong = ""
                let finalized = currentActiveText()
                cho = moved
                jung = v
                let nextText = currentActiveText()
                displayedLength = nextText.count
                return ProxyEdit(deleteCount: prevLen, insertText: finalized + nextText)
            }
        }

        if cho.isEmpty && !jung.isEmpty {
            if let combined = Self.vowelCombine[jung + "+" + v] {
                jung = combined
                let text = currentActiveText()
                displayedLength = text.count
                return ProxyEdit(deleteCount: prevLen, insertText: text)
            }
        }

        cho = ""; jung = v; jong = ""; pendingDot = ""
        displayedLength = 1
        return ProxyEdit(deleteCount: 0, insertText: v)
    }

    public func inputLiteral(_ str: String) -> ProxyEdit {
        resetComposition()
        return ProxyEdit(deleteCount: 0, insertText: str)
    }

    public func backspace(contextBefore: String?) -> ProxyEdit {
        // 지금 조합 중인 글자만 자모 단위로 지움 (예: 한→하→ㅎ→삭제)
        if displayedLength > 0 {
            let prevLen = displayedLength
            if !pendingDot.isEmpty {
                pendingDot = (pendingDot == "ᆢ") ? "ㆍ" : ""
            } else if !jong.isEmpty {
                if let (j1, _) = Self.splitJong[jong] {
                    jong = j1
                } else {
                    jong = ""
                }
            } else if !jung.isEmpty {
                if let (v1, _) = Self.decomposeJung[jung] {
                    jung = v1
                } else {
                    jung = ""
                }
            } else if !cho.isEmpty {
                cho = ""
            }
            let text = currentActiveText()
            displayedLength = text.count
            return ProxyEdit(deleteCount: prevLen, insertText: text)
        }

        // 이미 입력 끝난 앞 글자들은 자모 분해 없이 1글자씩 확확 삭제
        return ProxyEdit(deleteCount: 1, insertText: "")
    }
}
