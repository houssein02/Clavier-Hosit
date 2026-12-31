import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    private var palette: KeyPadTheme.Palette { model.palette }
    private var bg: Color { palette.bg }
    private var keyBg: Color { palette.key }
    private var specialBg: Color { palette.special }
    private var fg: Color { palette.fg }
    private var symbolFg: Color { palette.symbol }

    /// Clavier moins haut (1.3) : 5 rangées de 43 pt au lieu de 52,
    /// pour que la barre d'écriture (Message) reste entière visible
    /// au-dessus du clavier, pas réduite comme sur la photo de Hosit.
    /// Pages 123 et #+= : 4 rangées au lieu de 5, touches plus
    /// hautes comme les photos Apple, même hauteur totale.
    private var rowHeight: CGFloat {
        (model.page == .numbers || model.page == .symbols) && !model.arabic ? 55 : 43
    }
    private let rowSpacing: CGFloat = 6

    // État de l'appui long (bulle bleue) pour les touches et les émojis.
    @State private var pressedKeyID: String?
    @State private var pressStart: Date?
    @State private var pressWork: DispatchWorkItem?
    @State private var popupKeyID: String?
    @State private var emojiWork: DispatchWorkItem?
    @State private var emojiPressed: String?
    @State private var emojiStart: Date?
    @State private var emojiCancelled = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                VStack(spacing: rowSpacing) {
                    switch model.page {
                    case .letters:
                        ForEach(rows.indices, id: \.self) { i in rowView(rows[i], rowID: "r\(i)") }
                        rowView(bottomRow, rowID: "bottom")
                    case .numbers:
                        ForEach(numberRows.indices, id: \.self) { i in rowView(numberRows[i], rowID: "n\(i)") }
                        rowView(bottomRow, rowID: "bottom")
                    case .symbols:
                        ForEach(symbolRows.indices, id: \.self) { i in rowView(symbolRows[i], rowID: "s\(i)") }
                        rowView(bottomRow, rowID: "bottom")
                    case .emojis:
                        emojiPage
                        emojiCategoryBar
                    case .themes:
                        themePage
                        themeBottomBar
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(bg)

                if let popup = model.popup {
                    popupView(popup, in: geo.size)
                }
            }
            .coordinateSpace(name: "keyboard")
        }
    }

    // MARK: - Bulle d'appui long, sélection bleue comme la photo

    private func popupView(_ popup: KeyPopup, in size: CGSize) -> some View {
        let cellW = popup.cellWidth
        let cellH = popup.cellHeight
        let width = CGFloat(popup.columns) * cellW + 8
        let height = CGFloat(popup.rows) * cellH + 8
        let x = min(max(popup.anchor.x - width / 2, 4), max(4, size.width - width - 4))
        let above = popup.anchor.y - height - 14 >= 0
        let y = above ? popup.anchor.y - height - 14
                      : min(popup.anchor.y + 26, max(2, size.height - height - 2))
        return ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(0..<popup.rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<popup.columns, id: \.self) { col in
                            let index = row * popup.columns + col
                            if index < popup.options.count {
                                Text(popup.options[index])
                                    .font(.system(size: popup.isEmoji ? 30 : 21))
                                    .foregroundColor(index == popup.selected ? .white : fg)
                                    .frame(width: cellW, height: cellH)
                                    .background(
                                        index == popup.selected
                                            ? Color(hex: 0x007AFF) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                            } else {
                                Color.clear.frame(width: cellW, height: cellH)
                            }
                        }
                    }
                }
            }
            .padding(4)
            .background(palette.key, in: RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.28), radius: 8, y: 3)

            // Petite pointe vers la touche, comme la bulle Apple.
            Triangle()
                .fill(palette.key)
                .frame(width: 18, height: 10)
                .rotationEffect(.degrees(above ? 180 : 0))
                .offset(x: min(max(popup.anchor.x - x - 9, 10), width - 28),
                        y: above ? height - 2 : -8)
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .offset(x: x, y: y)
        .allowsHitTesting(false)
    }

    // MARK: - Rangées

    private func letter(_ label: String, _ symbol: String? = nil) -> Key {
        Key(label: label, symbol: symbol, action: .text(label))
    }

    private var rows: [[Key]] {
        if model.arabic { return arabicRows }
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r1 = zip(["a", "z", "e", "r", "t", "y", "u", "i", "o", "p"],
                     ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="]).map { letter($0.0, $0.1) }
        let r2 = zip(["q", "s", "d", "f", "g", "h", "j", "k", "l", "m"],
                     ["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""]).map { letter($0.0, $0.1) }
        let r3: [Key] = [
            Key(label: model.capsLock ? "⇪" : "⇧", action: .shift, flex: 1.35, special: true),
            letter("w", "¯"), letter("x", "."), letter("c", "'"), letter("v", "?"),
            letter("b", "!"), letter("n", "…"), letter("'", "’"),
            Key(label: "⌫", action: .delete, flex: 1.35, special: true)
        ]
        return [digits, r1, r2, r3]
    }

    /// Touche voyelle arabe : affichée sur un trait, insère la voyelle seule.
    private func harakat(_ mark: String) -> Key {
        Key(label: "ـ" + mark, action: .text(mark))
    }

    /// Clavier arabe exactement comme la photo de Hosit (Apple) :
    /// chiffres 1 à 0 en haut, puis
    /// ض ص ث ق ف غ ع ه خ ح ج / ش س ي ب ل ا ت ن م ك ة /
    /// ء ظ ط ذ د ز ر و ى + effacer large. Symboles en petit comme photo.
    /// Voyelles (harakat) et formes hamza : touche voyelles en bas.
    private var arabicRows: [[Key]] {
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r3: [Key] = [
            letter("ء", "¯"), letter("ظ", "."), letter("ط", "'"), letter("ذ", "؟"),
            letter("د", "!"), letter("ز", "'"), letter("ر", "~"),
            letter("و", "ؤ"), letter("ى", "ئ"),
            Key(label: "⌫", action: .delete, flex: 1.9, special: true)
        ]
        if model.shifted || model.capsLock {
            let s1 = ["ّ", "َ", "ً", "ُ", "ٌ", "ِ", "ٍ", "ْ"].map { harakat($0) }
                + ["أ", "إ", "آ"].map { letter($0) }
            let s2 = ["ؤ", "ئ", "ء", "لا", "؟", "،", "؛", ".", ":", "-", "ـ"].map { letter($0) }
            return [digits, s1, s2, r3]
        }
        let r1 = zip(["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح", "ج"],
                     ["[", "]", "{", "}", "#", "%", "^", "*", "+", "=", "چ"]).map { letter($0.0, $0.1) }
        let r2: [Key] = [
            letter("ش", "-"), letter("س", "/"), letter("ي", ":"), letter("ب", "!"),
            letter("ل", "("), letter("ا", ")"), letter("ت", "€"), letter("ن", "&"),
            letter("م", "@"), letter("ك", "\""), letter("ة")
        ]
        return [digits, r1, r2, r3]
    }

    private var numberRows: [[Key]] {
        if model.arabic {
            let r1 = zip(["١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩", "٠"],
                         ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]).map { letter($0.0, $0.1) }
            let r2 = ["،", "؟", "؛", ".", "-", "/", ":", "(", ")", "٪"].map { letter($0) }
            let accents = ["َ", "ِ", "ُ", "ّ", "ْ", "ً", "ٍ", "ٌ", "ٰ"].map { harakat($0) }
                + [letter("ـ")]
            let r3: [Key] = [
                Key(label: "#+=", action: .numbers, flex: 1.35, special: true),
                letter("."), letter("،"), letter("؟"), letter("!"), letter("'"),
                letter("_"), letter("+"), letter("="),
                Key(label: "⌫", action: .delete, flex: 1.35, special: true)
            ]
            return [r1, r2, accents, r3]
        }
        // Page 123 exactement comme la photo de Hosit (Apple) :
        // chiffres / - / : ; ( ) € & @ " / #+= . , ? ! ' effacer.
        // Symboles en petit en haut à droite comme la photo.
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r2 = zip(["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""],
                     ["–", "\\", "", "~", "[", "]", "$", "§", "", "\""]).map {
            letter($0.0, $0.1.isEmpty ? nil : $0.1)
        }
        return [digits, r2, symbolBottomRow(pageKey: "#+=", action: .symbols)]
    }

    /// Page #+= exactement comme la photo de Hosit (Apple) :
    /// chiffres / [ ] { } # % ^ * + = / _ \ | ~ < > $ £ ¥ • /
    /// 123 . , ? ! ' effacer. Symboles en petit comme la photo.
    private var symbolRows: [[Key]] {
        if model.arabic { return numberRows }
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r2 = zip(["[", "]", "{", "}", "#", "%", "^", "*", "+", "="],
                     ["", "", "", "", "", "‰", "", "†", "±", "≠"]).map {
            letter($0.0, $0.1.isEmpty ? nil : $0.1)
        }
        let r3 = zip(["_", "\\", "|", "~", "<", ">", "$", "£", "¥", "•"],
                     ["", "", "", "", "", "", "€", "€", "€", "."]).map {
            letter($0.0, $0.1.isEmpty ? nil : $0.1)
        }
        return [digits, r2, r3, symbolBottomRow(pageKey: "123", action: .numbers)]
    }

    /// Rangée . , ? ! ' effacer des pages 123 et #+=, touches
    /// larges comme les photos, symboles en petit.
    private func symbolBottomRow(pageKey: String, action: Key.Action) -> [Key] {
        func wide(_ label: String, _ symbol: String? = nil) -> Key {
            Key(label: label, symbol: symbol, action: .text(label), flex: 1.35)
        }
        return [
            Key(label: pageKey, action: action, flex: 1.35, special: true),
            wide(".", "…"), wide(","), wide("?", "¿"), wide("!", "¡"), wide("'", "’"),
            Key(label: "⌫", action: .delete, flex: 1.35, special: true)
        ]
    }

    private var bottomRow: [Key] {
        var keys: [Key] = []
        if model.page == .letters {
            keys.append(Key(label: "123", action: .numbers, flex: 1.25, special: true))
        } else {
            keys.append(Key(label: model.arabic ? "أبج" : "ABC", action: .letters, flex: 1.25, special: true))
        }
        // Virgule avec engrenage en petit comme la photo ; sur les
        // pages 123 et #+=, c'est / avec engrenage, comme les photos.
        // Appui long = bulle avec ⚙ (⚙ ouvre les thèmes).
        let onSymbols = model.page == .numbers || model.page == .symbols
        let punct = model.arabic ? "،" : (onSymbols ? "/" : ",")
        keys.append(Key(label: punct, symbol: "⚙",
                        action: .text(punct), flex: 0.85, special: true))
        keys.append(Key(label: "😊", action: .emojis, flex: 1.05, special: true))
        // Barre d'espace : FR / AR en petite taille en bas à gauche.
        keys.append(Key(label: model.arabic ? "AR" : "FR", action: .space,
                        flex: model.arabic ? 3.9 : 4.6))
        if model.arabic {
            keys.append(Key(label: "◌ً", action: .harakat, flex: 0.85, special: true))
        }
        keys.append(Key(label: ".", symbol: "…", action: .text("."), flex: 0.85, special: true))
        // Retour bleu sur les pages 123 et #+=, comme les photos.
        keys.append(Key(label: "⏎", action: .returnKey, flex: 1.5,
                        special: true, accent: onSymbols))
        if model.needsGlobe {
            keys.insert(Key(label: "🌐", action: .globe, flex: 0.85, special: true), at: 1)
        }
        return keys
    }

    // MARK: - Touches

    private func rowView(_ keys: [Key], rowID: String) -> some View {
        GeometryReader { geo in
            let spacing: CGFloat = 5
            let totalFlex = keys.reduce(0) { $0 + $1.flex }
            let unit = (geo.size.width - spacing * CGFloat(keys.count - 1)) / totalFlex
            HStack(spacing: spacing) {
                ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                    keyView(key, id: "\(rowID)-\(index)").frame(width: unit * key.flex)
                }
            }
        }
        .frame(height: rowHeight)
    }

    private func displayLabel(_ key: Key) -> String {
        if case .text = key.action, !model.arabic, (model.shifted || model.capsLock), key.label.count == 1 {
            return key.label.uppercased()
        }
        return key.label
    }

    @ViewBuilder
    private func keyView(_ key: Key, id: String) -> some View {
        if case .space = key.action {
            spaceKeyView
        } else {
            normalKeyView(key, id: id)
        }
    }

    /// Barre d'espace blanche : FR / AR en petite taille en bas à
    /// gauche. Toucher l'espace = espace, toucher le petit FR/AR =
    /// changer de langue, glisser ou appui long = changer de langue.
    private var spaceKeyView: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 7)
                .fill(keyBg)
                .shadow(color: .black.opacity(palette.isDark ? 0 : 0.25), radius: 0, y: 1)
            Text(model.arabic ? "AR" : "FR")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(symbolFg)
                .padding(.leading, 8)
                .padding(.bottom, 5)
                .padding(.trailing, 14)
                .padding(.top, 14)
                .contentShape(Rectangle())
                .onTapGesture { model.toggleLanguage() }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.controller?.insert(" ") }
        .simultaneousGesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    if abs(value.translation.width) > 30 {
                        model.toggleLanguage()
                    }
                }
        )
        .onLongPressGesture(minimumDuration: 0.45) {
            model.toggleLanguage()
        }
    }

    private func normalKeyView(_ key: Key, id: String) -> some View {
        let isShiftActive: Bool = {
            if case .shift = key.action { return model.shifted || model.capsLock }
            return false
        }()
        let isPressed = pressedKeyID == id
        return ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 7)
                .fill(key.accent ? Color(hex: 0x007AFF)
                      : isShiftActive ? palette.accent : (key.special ? specialBg : keyBg))
                .shadow(color: .black.opacity(palette.isDark ? 0 : 0.25), radius: 0, y: 1)
            if isPressed && !isShiftActive && !key.accent {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color.gray.opacity(0.35))
            }
            keyLabel(key, isShiftActive: isShiftActive)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let symbol = key.symbol {
                Text(symbol)
                    .font(.system(size: 9))
                    .foregroundColor(symbolFg)
                    .padding(.top, 2)
                    .padding(.trailing, 4)
            }
        }
        .contentShape(Rectangle())
        .gesture(keyGesture(key, id: id))
    }

    /// Appui simple = touche. Appui long = bulle au-dessus avec plus
    /// de lettres, sélection bleue, glisser pour choisir, relâcher
    /// pour écrire. Français et arabe, comme la photo de Hosit.
    private func keyGesture(_ key: Key, id: String) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("keyboard"))
            .onChanged { value in
                if pressedKeyID != id {
                    pressedKeyID = id
                    pressStart = Date()
                    popupKeyID = nil
                    scheduleKeyLongPress(key, id: id, anchor: value.startLocation)
                } else if popupKeyID == id {
                    model.updatePopupSelection(translation: value.translation)
                } else if abs(value.translation.width) > 14 || abs(value.translation.height) > 14 {
                    // Glissement avant l'appui long : annuler la bulle.
                    pressWork?.cancel()
                    pressWork = nil
                }
            }
            .onEnded { value in
                pressWork?.cancel()
                pressWork = nil
                model.stopDeleteRepeat()
                let duration = pressStart.map { Date().timeIntervalSince($0) } ?? 0
                let moved = abs(value.translation.width) > 30
                    || abs(value.translation.height) > 30
                if popupKeyID == id, let popup = model.popup {
                    model.insertPopupOption(popup.options[popup.selected])
                } else if !moved {
                    if case .delete = key.action {
                        if duration < 0.35 { model.tap(key) }
                    } else if case .shift = key.action, duration >= 0.35 {
                        model.capsLock = true
                        model.shifted = false
                    } else {
                        model.tap(key)
                    }
                }
                model.popup = nil
                popupKeyID = nil
                pressedKeyID = nil
                pressStart = nil
            }
    }

    private func scheduleKeyLongPress(_ key: Key, id: String, anchor: CGPoint) {
        if case .delete = key.action {
            let work = DispatchWorkItem { model.beginDeleteRepeat() }
            pressWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
            return
        }
        let options = longPressOptions(for: key)
        guard options.count > 1 else { return }
        let work = DispatchWorkItem {
            popupKeyID = id
            model.showPopup(options: options, anchor: anchor, isEmoji: false)
        }
        pressWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32, execute: work)
    }

    /// Plus de lettres en appui long : accents français, formes
    /// arabes et harakat, symboles en petit, comme Apple.
    private func longPressOptions(for key: Key) -> [String] {
        guard case .text(let value) = key.action else { return [] }
        if key.symbol == "⚙" {
            if model.arabic { return ["،", "؛", "؟", "⚙"] }
            return value == "/" ? ["/", "\\", "|", "⚙"] : [",", ";", ":", "⚙"]
        }
        var options: [String]
        if model.arabic {
            options = arabicOptions(for: value)
        } else {
            options = frenchOptions(for: value)
        }
        if let symbol = key.symbol, !options.contains(symbol) {
            options.append(symbol)
        }
        if !model.arabic && (model.shifted || model.capsLock) {
            options = options.map { $0.uppercased() }
        }
        return Array(options.prefix(10))
    }

    private func frenchOptions(for value: String) -> [String] {
        switch value.lowercased() {
        case "a": return ["a", "à", "á", "â", "ä", "æ", "ã", "å"]
        case "z": return ["z", "ź", "ż", "ž"]
        case "e": return ["e", "é", "è", "ê", "ë", "ē", "ė", "ę"]
        case "r": return ["r", "ŕ", "ř"]
        case "t": return ["t", "ť", "ţ"]
        case "y": return ["y", "ÿ", "ý", "ŷ"]
        case "u": return ["u", "ù", "ú", "û", "ü", "ū"]
        case "i": return ["i", "ì", "í", "î", "ï", "ī"]
        case "o": return ["o", "ò", "ó", "ô", "ö", "œ", "õ", "ō"]
        case "p": return ["p", "þ"]
        case "q": return ["q"]
        case "s": return ["s", "ś", "š", "ş", "ß"]
        case "d": return ["d", "ď", "đ"]
        case "f": return ["f"]
        case "g": return ["g", "ğ"]
        case "h": return ["h", "ĥ"]
        case "j": return ["j"]
        case "k": return ["k"]
        case "l": return ["l", "ł", "ľ"]
        case "m": return ["m"]
        case "w": return ["w", "ŵ"]
        case "x": return ["x"]
        case "c": return ["c", ",", "ç", "ć", "č"]
        case "v": return ["v"]
        case "b": return ["b"]
        case "n": return ["n", "ñ", "ń", "ň"]
        case "'": return ["'", "’", "‘", "‚"]
        case "é": return ["é", "è", "ê", "ë", "e"]
        case "è": return ["è", "é", "ê", "ë", "e"]
        case "ê": return ["ê", "é", "è", "ë", "e"]
        case "à": return ["à", "á", "â", "ä", "a"]
        case "ù": return ["ù", "ú", "û", "ü", "u"]
        case "ç": return ["ç", "ć", "č", "c"]
        case "î": return ["î", "ì", "í", "ï", "i"]
        case "ô": return ["ô", "ò", "ó", "ö", "o"]
        case "ë": return ["ë", "é", "è", "ê", "e"]
        case "ï": return ["ï", "ì", "í", "î", "i"]
        case "1": return ["1", "¹", "₁", "١"]
        case "2": return ["2", "²", "₂", "٢"]
        case "3": return ["3", "³", "₃", "٣"]
        case "4": return ["4", "⁴", "₄", "٤"]
        case "5": return ["5", "⁵", "₅", "٥"]
        case "6": return ["6", "⁶", "₆", "٦"]
        case "7": return ["7", "⁷", "₇", "٧"]
        case "8": return ["8", "⁸", "₈", "٨"]
        case "9": return ["9", "⁹", "₉", "٩"]
        case "0": return ["0", "°", "٠"]
        case ".": return [".", "…", "·", "•"]
        case ",": return [",", ";", ":"]
        case "-": return ["-", "–", "—", "_"]
        case "/": return ["/", "\\", "|"]
        case ":": return [":", ";"]
        case ";": return [";", ":"]
        case "(": return ["(", "[", "{"]
        case ")": return [")", "]", "}"]
        case "€": return ["€", "$", "£", "¥"]
        case "&": return ["&", "§"]
        case "@": return ["@", "#"]
        case "\"": return ["\"", "«", "»", "“", "”"]
        case "?": return ["?", "¿", "‽"]
        case "!": return ["!", "¡", "‽"]
        case "_": return ["_", "-"]
        case "+": return ["+", "±"]
        case "=": return ["=", "≠", "≈"]
        case "[": return ["[", "]", "{"]
        case "]": return ["]", "[", "}"]
        case "{": return ["{", "}", "["]
        case "}": return ["}", "{", "]"]
        case "#": return ["#", "№"]
        case "%": return ["%", "‰"]
        case "^": return ["^", "°"]
        case "*": return ["*", "†", "•"]
        case "\\": return ["\\", "/", "|"]
        case "|": return ["|", "\\", "/"]
        case "~": return ["~", "≈"]
        case "<": return ["<", "«", "≤"]
        case ">": return [">", "»", "≥"]
        case "$": return ["$", "€", "£", "¥"]
        case "£": return ["£", "€", "$", "¥"]
        case "¥": return ["¥", "€", "$", "£"]
        case "•": return ["•", "·", "…"]
        default: return [value]
        }
    }

    private func arabicOptions(for value: String) -> [String] {
        let harakat = ["ّ", "َ", "ً", "ُ", "ٌ", "ِ", "ٍ", "ْ"]
        switch value {
        case "ا": return ["ا", "أ", "إ", "آ", "ٱ", "ٰ"]
        case "ل": return ["ل", "لا", "لأ", "لإ", "لآ"]
        case "ي": return ["ي", "ئ", "ى"]
        case "و": return ["و", "ؤ"]
        case "ه": return ["ه", "ة"]
        case "ة": return ["ة", "ه"]
        case "ء": return ["ء", "أ", "ؤ", "ئ"]
        case "أ": return ["أ", "إ", "آ", "ا"]
        case "إ": return ["إ", "أ", "آ", "ا"]
        case "آ": return ["آ", "أ", "إ", "ا"]
        case "ؤ": return ["ؤ", "و", "ء"]
        case "ئ": return ["ئ", "ي", "ء"]
        case "ى": return ["ى", "ي"]
        case "،": return ["،", "؛", "؟"]
        case "؟": return ["؟", "،", "؛"]
        case "؛": return ["؛", "،", "؟"]
        case ".": return [".", "…", "·"]
        case "١": return ["١", "1"]
        case "٢": return ["٢", "2"]
        case "٣": return ["٣", "3"]
        case "٤": return ["٤", "4"]
        case "٥": return ["٥", "5"]
        case "٦": return ["٦", "6"]
        case "٧": return ["٧", "7"]
        case "٨": return ["٨", "8"]
        case "٩": return ["٩", "9"]
        case "٠": return ["٠", "0"]
        default:
            if harakat.contains(value) {
                return [value] + harakat.filter { $0 != value }
            }
            // Lettre arabe : la lettre, puis la lettre avec chaque
            // voyelle (harakat), comme l'appui long Apple.
            if value.count == 1, let scalar = value.unicodeScalars.first,
               (0x0621...0x064A).contains(scalar.value) {
                return [value] + harakat.map { value + $0 }
            }
            return [value]
        }
    }

    /// Libellés en contour comme les photos.
    @ViewBuilder
    private func keyLabel(_ key: Key, isShiftActive: Bool) -> some View {
        let color = (isShiftActive || key.accent) ? Color.white : fg
        switch key.action {
        case .shift:
            Image(systemName: model.capsLock ? "capslock" : "shift")
                .font(.system(size: 18, weight: .regular))
                .foregroundColor(color)
        case .delete:
            Image(systemName: "delete.left")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(color)
        case .emojis:
            Image(systemName: "face.smiling")
                .font(.system(size: 21, weight: .regular))
                .foregroundColor(color)
        case .returnKey:
            Image(systemName: "return")
                .font(.system(size: 18, weight: .regular))
                .foregroundColor(color)
        case .globe:
            Image(systemName: "globe")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(color)
        default:
            Text(displayLabel(key))
                .font(.system(size: key.label.count > 2 ? 16 : (rowHeight > 43 ? 24 : 20)))
                .foregroundColor(color)
        }
    }

    // MARK: - Émojis, comme le clavier Apple d'origine

    private var allEmojiSections: [(id: String, name: String, icon: String, items: [EmojiItem])] {
        let recents = model.recentEmojis.map { value in
            EmojiItem(value: value,
                      variants: (EmojiCatalog.optionsByValue[value] ?? [value])
                        .filter { $0 != value })
        }
        var sections: [(String, String, String, [EmojiItem])] = [
            ("recents", "Récents", "🕘", recents)
        ]
        for category in EmojiCatalog.categories {
            sections.append((category.id, category.name, category.icon, category.items))
        }
        return sections
    }

    /// Émojis taille Apple comme la photo : 4 rangées, grandes
    /// émojis, défilement HORIZONTAL, catégories en bas.
    /// Appui long = bulle des teintes de peau, sélection bleue.
    private var emojiPage: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(Array(allEmojiSections.enumerated()), id: \.element.id) { _, section in
                        Group {
                            if section.items.isEmpty {
                                Text("Aucun émoji récent")
                                    .font(.system(size: 13))
                                    .foregroundColor(symbolFg)
                                    .frame(width: 150)
                                    .frame(maxHeight: .infinity)
                            } else {
                                LazyHGrid(
                                    rows: Array(repeating: GridItem(.fixed(rowHeight), spacing: 3), count: 4),
                                    spacing: 3
                                ) {
                                    ForEach(section.items) { item in
                                        emojiCell(item)
                                    }
                                }
                            }
                        }
                        .id(section.id)
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(height: rowHeight * 4 + 9)
            .scrollDisabled(model.popup != nil)
            .onChange(of: model.emojiCategory) { newValue in
                let sections = allEmojiSections
                guard sections.indices.contains(newValue) else { return }
                withAnimation {
                    proxy.scrollTo(sections[newValue].id, anchor: .leading)
                }
            }
        }
    }

    private func emojiCell(_ item: EmojiItem) -> some View {
        Text(item.value)
            .font(.system(size: 32))
            .frame(width: 46, height: rowHeight)
            .background(
                emojiPressed == item.value && model.popup != nil
                    ? Color.gray.opacity(0.25) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .simultaneousGesture(emojiGesture(item))
    }

    /// Toucher = émoji. Appui long = bulle des variantes de teinte
    /// de peau, sélection bleue, glisser pour choisir.
    /// Glisser tout de suite = défilement horizontal, pas d'émoji.
    private func emojiGesture(_ item: EmojiItem) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("keyboard"))
            .onChanged { value in
                if emojiPressed != item.value {
                    emojiPressed = item.value
                    emojiStart = Date()
                    emojiCancelled = false
                    if item.variants.isEmpty == false {
                        let options = item.options
                        let anchor = value.startLocation
                        let work = DispatchWorkItem {
                            model.showPopup(options: options, anchor: anchor, isEmoji: true)
                        }
                        emojiWork = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
                    }
                } else if model.popup != nil {
                    model.updatePopupSelection(translation: value.translation)
                } else if abs(value.translation.width) > 12
                            || abs(value.translation.height) > 12 {
                    emojiWork?.cancel()
                    emojiWork = nil
                    emojiCancelled = true
                }
            }
            .onEnded { value in
                emojiWork?.cancel()
                emojiWork = nil
                let moved = abs(value.translation.width) > 12
                    || abs(value.translation.height) > 12
                if let popup = model.popup, emojiPressed == item.value {
                    model.insertEmoji(popup.options[popup.selected])
                } else if !emojiCancelled && !moved {
                    model.insertEmoji(item.value)
                }
                model.popup = nil
                emojiPressed = nil
                emojiStart = nil
                emojiCancelled = false
            }
    }

    /// Barre des catégories en bas, comme la photo.
    private func categoryIcon(_ id: String) -> String {
        switch id {
        case "recents": return "clock"
        case "smileys": return "face.smiling"
        case "animals": return "pawprint"
        case "food": return "carrot"
        case "activities": return "soccerball"
        case "travel": return "car"
        case "objects": return "lightbulb"
        case "symbols": return "heart"
        case "flags": return "flag"
        default: return "face.smiling"
        }
    }

    private var emojiCategoryBar: some View {
        HStack(spacing: 2) {
            Text(model.arabic ? "أبج" : "ABC")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(fg)
                .frame(width: 46, height: rowHeight)
                .contentShape(Rectangle())
                .onTapGesture { model.page = .letters }
            ForEach(Array(allEmojiSections.enumerated()), id: \.element.id) { index, section in
                Image(systemName: categoryIcon(section.id))
                    .font(.system(size: 18, weight: .regular))
                    .foregroundColor(fg)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(
                        model.emojiCategory == index ? keyBg : Color.clear,
                        in: Capsule())
                    .contentShape(Rectangle())
                    .onTapGesture { model.emojiCategory = index }
            }
            Image(systemName: "delete.left")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(fg)
                .frame(width: 46, height: rowHeight)
                .contentShape(Rectangle())
                .onTapGesture { model.controller?.deleteBackward() }
                .onLongPressGesture(minimumDuration: 0.35) {
                    for _ in 0..<12 { model.controller?.deleteBackward() }
                }
        }
        .frame(height: rowHeight)
    }

    // MARK: - Thèmes

    private var themePage: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(KeyPadTheme.allCases) { theme in
                    themeCard(theme)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
        .frame(height: rowHeight * 4 + 9)
    }

    private func themeCard(_ theme: KeyPadTheme) -> some View {
        let p = theme.palette(systemDark: model.systemDark)
        let selected = model.theme == theme
        return VStack(spacing: 6) {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 4).fill(p.key).frame(height: 16)
                    }
                }
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 4).fill(p.special).frame(width: 34, height: 16)
                    RoundedRectangle(cornerRadius: 4).fill(p.key).frame(height: 16)
                    RoundedRectangle(cornerRadius: 4).fill(p.special).frame(width: 34, height: 16)
                }
            }
            .padding(7)
            .background(p.bg, in: RoundedRectangle(cornerRadius: 9))
            HStack(spacing: 4) {
                Text(theme.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(fg)
                    .lineLimit(1)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(palette.accent)
                }
            }
        }
        .padding(7)
        .background(keyBg.opacity(0.55), in: RoundedRectangle(cornerRadius: 11))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(selected ? palette.accent : Color.clear, lineWidth: 2))
        .contentShape(Rectangle())
        .onTapGesture { model.selectTheme(theme) }
    }

    private var themeBottomBar: some View {
        HStack(spacing: 6) {
            Text(model.arabic ? "أبج" : "ABC")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(fg)
                .frame(width: 58, height: rowHeight)
                .background(specialBg, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
                .onTapGesture { model.page = .letters }
            Text("🎨 Thème du clavier")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(fg)
                .frame(maxWidth: .infinity)
            Image(systemName: "face.smiling")
                .font(.system(size: 20))
                .foregroundColor(fg)
                .frame(width: 58, height: rowHeight)
                .background(specialBg, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
                .onTapGesture { model.page = .emojis }
        }
        .frame(height: rowHeight)
    }
}

/// Petite pointe de la bulle d'appui long.
struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
