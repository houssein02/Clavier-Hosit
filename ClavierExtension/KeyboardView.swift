import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    private var palette: KeyPadTheme.Palette { model.palette }
    private var bg: Color { palette.bg }
    private var keyBg: Color { palette.key }
    private var specialBg: Color { palette.special }
    private var fg: Color { palette.fg }
    private var symbolFg: Color { palette.symbol }

    var body: some View {
        VStack(spacing: 7) {
            switch model.page {
            case .letters:
                ForEach(rows.indices, id: \.self) { i in rowView(rows[i]) }
                rowView(bottomRow)
            case .numbers:
                ForEach(numberRows.indices, id: \.self) { i in rowView(numberRows[i]) }
                rowView(bottomRow)
            case .emojis:
                emojiPage
                emojiCategoryBar
            case .themes:
                themePage
                themeBottomBar
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(bg)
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
            // Page 123 arabe comme Apple : chiffres arabes (appui long =
            // chiffres occidentaux), ponctuation arabe, voyelles.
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
        let r1 = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r2 = ["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""].map { letter($0) }
        let accents = ["é", "è", "ê", "à", "ù", "ç", "î", "ô", "ë", "ï"].map { letter($0) }
        let r3: [Key] = [
            Key(label: "#+=", action: .numbers, flex: 1.35, special: true),
            letter("."), letter(","), letter("?"), letter("!"), letter("'"),
            letter("_"), letter("+"), letter("="),
            Key(label: "⌫", action: .delete, flex: 1.35, special: true)
        ]
        return [r1, r2, accents, r3]
    }

    private var bottomRow: [Key] {
        var keys: [Key] = []
        if model.page == .letters {
            keys.append(Key(label: "123", action: .numbers, flex: 1.25, special: true))
        } else {
            keys.append(Key(label: model.arabic ? "أبج" : "ABC", action: .letters, flex: 1.25, special: true))
        }
        // Virgule avec engrenage en petit comme la photo,
        // appui long = thèmes.
        keys.append(Key(label: model.arabic ? "،" : ",", symbol: "⚙",
                        action: .text(model.arabic ? "،" : ","), flex: 0.85, special: true))
        keys.append(Key(label: "😊", action: .emojis, flex: 1.05, special: true))
        // Barre d'espace : FR / AR en petite taille en bas à gauche,
        // comme les photos. Toucher le petit FR/AR, glisser sur
        // l'espace ou appui long sur l'espace = changer de langue.
        keys.append(Key(label: model.arabic ? "AR" : "FR", action: .space,
                        flex: model.arabic ? 3.9 : 4.6))
        if model.arabic {
            // Touche voyelles comme la photo arabe.
            keys.append(Key(label: "◌ً", action: .harakat, flex: 0.85, special: true))
        }
        keys.append(Key(label: ".", symbol: "…", action: .text("."), flex: 0.85, special: true))
        keys.append(Key(label: "⏎", action: .returnKey, flex: 1.35, special: true))
        if model.needsGlobe {
            keys.insert(Key(label: "🌐", action: .globe, flex: 0.85, special: true), at: 1)
        }
        return keys
    }

    // MARK: - Touches

    private func rowView(_ keys: [Key]) -> some View {
        GeometryReader { geo in
            let spacing: CGFloat = 5
            let totalFlex = keys.reduce(0) { $0 + $1.flex }
            let unit = (geo.size.width - spacing * CGFloat(keys.count - 1)) / totalFlex
            HStack(spacing: spacing) {
                ForEach(keys) { key in
                    keyView(key).frame(width: unit * key.flex)
                }
            }
        }
        .frame(height: 52)
    }

    private func displayLabel(_ key: Key) -> String {
        if case .text = key.action, !model.arabic, (model.shifted || model.capsLock), key.label.count == 1 {
            return key.label.uppercased()
        }
        return key.label
    }

    @ViewBuilder
    private func keyView(_ key: Key) -> some View {
        if case .space = key.action {
            spaceKeyView
        } else {
            normalKeyView(key)
        }
    }

    /// Barre d'espace blanche comme les photos : FR / AR en petite
    /// taille en bas à gauche. Toucher l'espace = espace, toucher le
    /// petit FR/AR = changer de langue, glisser sur l'espace ou
    /// appui long sur l'espace = changer de langue.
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

    private func normalKeyView(_ key: Key) -> some View {
        let isShiftActive: Bool = {
            if case .shift = key.action { return model.shifted || model.capsLock }
            return false
        }()
        return ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 7)
                .fill(isShiftActive ? palette.accent : (key.special ? specialBg : keyBg))
                .shadow(color: .black.opacity(palette.isDark ? 0 : 0.25), radius: 0, y: 1)
            keyLabel(key, isShiftActive: isShiftActive)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let symbol = key.symbol {
                Text(symbol)
                    .font(.system(size: 10))
                    .foregroundColor(symbolFg)
                    .padding(.top, 3)
                    .padding(.trailing, 5)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.tap(key) }
        .onLongPressGesture(minimumDuration: 0.35) {
            if key.symbol == "⚙" {
                model.tap(Key(label: "⚙", action: .theme))
            } else if case .delete = key.action {
                for _ in 0..<12 { model.controller?.deleteBackward() }
            } else {
                model.longPress(key)
            }
        }
    }

    /// Libellés en contour comme les photos : majuscule, effacer,
    /// émoji et retour en icônes fines, le reste en texte.
    @ViewBuilder
    private func keyLabel(_ key: Key, isShiftActive: Bool) -> some View {
        let color = isShiftActive ? Color.white : fg
        switch key.action {
        case .shift:
            Image(systemName: model.capsLock ? "capslock" : "shift")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(color)
        case .delete:
            Image(systemName: "delete.left")
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(color)
        case .emojis:
            Image(systemName: "face.smiling")
                .font(.system(size: 22, weight: .regular))
                .foregroundColor(color)
        case .returnKey:
            Image(systemName: "return")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(color)
        case .globe:
            Image(systemName: "globe")
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(color)
        default:
            Text(displayLabel(key))
                .font(.system(size: key.label.count > 2 ? 14 : 21))
                .foregroundColor(color)
        }
    }

    // MARK: - Émojis, comme le clavier Apple d'origine

    private var allEmojiSections: [(id: String, name: String, icon: String, emojis: [String])] {
        var sections: [(String, String, String, [String])] = [
            ("recents", "Récents", "🕘", model.recentEmojis)
        ]
        for category in EmojiCatalog.categories {
            sections.append((category.id, category.name, category.icon, category.emojis))
        }
        return sections
    }

    /// Émojis taille Apple comme la photo : 4 rangées, grandes
    /// émojis, défilement HORIZONTAL, pas vertical.
    private var emojiPage: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(Array(allEmojiSections.enumerated()), id: \.element.id) { _, section in
                        Group {
                            if section.emojis.isEmpty {
                                Text("Aucun émoji récent")
                                    .font(.system(size: 13))
                                    .foregroundColor(symbolFg)
                                    .frame(width: 150)
                                    .frame(maxHeight: .infinity)
                            } else {
                                LazyHGrid(
                                    rows: Array(repeating: GridItem(.fixed(54), spacing: 3), count: 4),
                                    spacing: 3
                                ) {
                                    ForEach(section.emojis, id: \.self) { emoji in
                                        Text(emoji)
                                            .font(.system(size: 34))
                                            .frame(width: 46, height: 54)
                                            .contentShape(Rectangle())
                                            .onTapGesture { model.insertEmoji(emoji) }
                                    }
                                }
                            }
                        }
                        .id(section.id)
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(height: 52 * 4 + 21)
            .onChange(of: model.emojiCategory) { newValue in
                let sections = allEmojiSections
                guard sections.indices.contains(newValue) else { return }
                withAnimation {
                    proxy.scrollTo(sections[newValue].id, anchor: .leading)
                }
            }
        }
    }

    /// Barre des catégories en bas, comme la photo : ABC, horloge,
    /// visage, animal, nourriture, sport, voiture, objet, symbole,
    /// drapeau, effacer. Icônes en contour.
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
                .frame(width: 46, height: 44)
                .contentShape(Rectangle())
                .onTapGesture { model.page = .letters }
            ForEach(Array(allEmojiSections.enumerated()), id: \.element.id) { index, section in
                Image(systemName: categoryIcon(section.id))
                    .font(.system(size: 19, weight: .regular))
                    .foregroundColor(fg)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(
                        model.emojiCategory == index ? keyBg : Color.clear,
                        in: Capsule())
                    .contentShape(Rectangle())
                    .onTapGesture { model.emojiCategory = index }
            }
            Image(systemName: "delete.left")
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(fg)
                .frame(width: 46, height: 44)
                .contentShape(Rectangle())
                .onTapGesture { model.controller?.deleteBackward() }
                .onLongPressGesture(minimumDuration: 0.35) {
                    for _ in 0..<12 { model.controller?.deleteBackward() }
                }
        }
        .frame(height: 52)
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
        .frame(height: 52 * 4 + 21)
    }

    private func themeCard(_ theme: KeyPadTheme) -> some View {
        let p = theme.palette(systemDark: model.systemDark)
        let selected = model.theme == theme
        return VStack(spacing: 6) {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 4).fill(p.key).frame(height: 18)
                    }
                }
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 4).fill(p.special).frame(width: 34, height: 18)
                    RoundedRectangle(cornerRadius: 4).fill(p.key).frame(height: 18)
                    RoundedRectangle(cornerRadius: 4).fill(p.special).frame(width: 34, height: 18)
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
                .frame(width: 58, height: 44)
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
                .frame(width: 58, height: 44)
                .background(specialBg, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
                .onTapGesture { model.page = .emojis }
        }
        .frame(height: 52)
    }
}
