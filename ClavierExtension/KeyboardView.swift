import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    private var bg: Color { model.dark ? Color(red: 0.07, green: 0.07, blue: 0.08) : Color(red: 0.82, green: 0.84, blue: 0.87) }
    private var keyBg: Color { model.dark ? Color(red: 0.22, green: 0.22, blue: 0.23) : .white }
    private var specialBg: Color { model.dark ? Color(red: 0.16, green: 0.16, blue: 0.17) : Color(red: 0.66, green: 0.69, blue: 0.73) }
    private var fg: Color { model.dark ? .white : .black }
    private var symbolFg: Color { model.dark ? Color(white: 0.62) : Color(white: 0.42) }

    var body: some View {
        VStack(spacing: 7) {
            switch model.page {
            case .letters:
                ForEach(rows.indices, id: \.self) { i in rowView(rows[i]) }
            case .numbers:
                ForEach(numberRows.indices, id: \.self) { i in rowView(numberRows[i]) }
            case .emojis:
                emojiPage
            }
            rowView(bottomRow)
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

    private var arabicRows: [[Key]] {
        let digits = ["١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩", "٠"].map { letter($0) }
        let r1 = ["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح"].map { letter($0) }
        let r2 = ["ج", "د", "ش", "س", "ي", "ب", "ل", "ا", "ت", "ن"].map { letter($0) }
        let r3: [Key] = [
            Key(label: "⇧", action: .shift, flex: 1.2, special: true),
            letter("م"), letter("ك"), letter("ط"), letter("ئ"), letter("ء"),
            letter("ؤ"), letter("ر"), letter("لا"), letter("ى"), letter("ة"),
            Key(label: "⌫", action: .delete, flex: 1.2, special: true)
        ]
        return [digits, r1, r2, r3]
    }

    private var numberRows: [[Key]] {
        let r1 = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r2 = ["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""].map { letter($0) }
        let accents = model.arabic
            ? ["َ", "ِ", "ُ", "ّ", "ْ", "ً", "ٍ", "ٌ", "ٰ", "ـ"].map { letter($0) }
            : ["é", "è", "ê", "à", "ù", "ç", "î", "ô", "ë", "ï"].map { letter($0) }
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
        keys.append(Key(label: ",", symbol: "⚙", action: .text(","), flex: 0.85, special: true))
        keys.append(Key(label: "😊", action: .emojis, flex: 1.05, special: true))
        keys.append(Key(label: model.arabic ? "عربي" : "FR", action: .space, flex: 4.2, special: true))
        keys.append(Key(label: model.arabic ? "FR" : "عربي", action: .language, flex: 1.05, special: true))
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

    private func keyView(_ key: Key) -> some View {
        let isShiftActive: Bool = {
            if case .shift = key.action { return model.shifted || model.capsLock }
            return false
        }()
        return ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 7)
                .fill(isShiftActive ? Color.white : (key.special ? specialBg : keyBg))
                .shadow(color: .black.opacity(model.dark ? 0 : 0.25), radius: 0, y: 1)
            Text(displayLabel(key))
                .font(.system(size: key.label.count > 2 ? 14 : 21))
                .foregroundColor(isShiftActive ? .black : fg)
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
            if case .text(",") = key.action, key.symbol == "⚙" {
                model.tap(Key(label: "⚙", action: .theme))
            } else if case .delete = key.action {
                for _ in 0..<12 { model.controller?.deleteBackward() }
            } else {
                model.longPress(key)
            }
        }
    }

    // MARK: - Émojis

    private static let emojis: [String] = [
        "😀", "😁", "😂", "🤣", "😊", "😍", "😘", "😎", "🤔", "😴",
        "😢", "😭", "😡", "🥳", "😇", "🙏", "👍", "👎", "👏", "🤲",
        "❤️", "💚", "💙", "🔥", "⭐", "🌙", "☀️", "🌹", "🎉", "🎁",
        "☕", "🍵", "🍕", "🍔", "🍎", "⚽", "🚗", "✈️", "🏠", "📱",
        "🕌", "📿", "🤍", "💯", "✅", "❌", "⚠️", "👀", "💪", "🫶"
    ]

    private var emojiPage: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 10), spacing: 4) {
                ForEach(Self.emojis, id: \.self) { emoji in
                    Text(emoji)
                        .font(.system(size: 30))
                        .frame(height: 46)
                        .onTapGesture { model.controller?.insert(emoji) }
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(height: 52 * 4 + 21)
    }
}
