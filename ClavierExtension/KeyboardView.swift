import SwiftUI
import UIKit

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    private var palette: KeyPadTheme.Palette { model.palette }
    private var bg: Color { palette.bg }
    private var keyBg: Color { palette.key }
    private var specialBg: Color { palette.special }
    private var fg: Color { palette.fg }
    private var symbolFg: Color { palette.symbol }

    /// Taille mesurée sur la photo de Hosit (1290x2796, @3x, donc
    /// 430x932 pt) : rangée chiffres 37 pt, rangées lettres et bas
    /// 46 pt, clavier 296 pt du fond au bas des touches, barre
    /// Message entière au-dessus. En 1.4 : 248 pt, rangées 43 pt,
    /// trop petit selon Hosit. Ici clavier 290 pt, rangée chiffres
    /// 42 pt, autres rangées 51 pt, lettres 23 pt : touches plus
    /// grandes que la photo, barre Message toujours entière.
    /// Page 123 (français et arabe) : 4 rangées de 64 pt, même
    /// hauteur totale. Page #+= : 5 rangées, rangée du bas ABC.
    private let digitRowHeight: CGFloat = 42
    private let rowHeight: CGFloat = 51
    private let numbersRowHeight: CGFloat = 64
    private let rowSpacing: CGFloat = 7

    // État de l'appui long (bulle bleue) pour les touches et les émojis.
    @State private var pressedKeyID: String?
    @State private var pressStart: Date?
    @State private var pressWork: DispatchWorkItem?
    @State private var popupKeyID: String?
    /// 1.7 fluidité : touche texte déjà insérée dès l'appui.
    @State private var downInsertedKeyID: String?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                VStack(spacing: rowSpacing) {
                    switch model.page {
                    case .letters:
                        ForEach(rows.indices, id: \.self) { i in
                            rowView(rows[i], rowID: "r\(i)",
                                    height: i == 0 ? digitRowHeight : rowHeight)
                        }
                        rowView(bottomRow, rowID: "bottom", height: rowHeight)
                    case .numbers:
                        ForEach(numberRows.indices, id: \.self) { i in
                            rowView(numberRows[i], rowID: "n\(i)", height: numbersRowHeight)
                        }
                        rowView(bottomRow, rowID: "bottom", height: numbersRowHeight)
                    case .symbols:
                        ForEach(symbolRows.indices, id: \.self) { i in
                            rowView(symbolRows[i], rowID: "s\(i)",
                                    height: i == 0 ? digitRowHeight : rowHeight)
                        }
                        rowView(bottomRow, rowID: "bottom", height: rowHeight)
                    case .emojis:
                        emojiSearchBar
                        emojiPage
                        if model.emojiSearching {
                            // Recherche : lettres sous les résultats,
                            // comme Apple, clavier plus haut (387 pt).
                            // 1.8 : rangées 46 pt en recherche, le
                            // tout tient dans les 387 pt (avant
                            // 394 pt, touches coupées/bloquées).
                            ForEach(1..<rows.count, id: \.self) { i in
                                rowView(rows[i], rowID: "sr\(i)", height: 46)
                            }
                            rowView(searchBottomRow, rowID: "sbottom", height: 46)
                        } else {
                            emojiCategoryBar
                        }
                    case .themes:
                        themePage
                        themeBottomBar
                    }
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(bg)

                // 1.8 : la lettre reste affichée instantanément
                // pendant tout l'appui long, même bulle ouverte
                // (avant la bulle la faisait disparaître).
                if let preview = model.keyPreview {
                    keyPreviewView(preview, in: geo.size)
                }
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

    /// Touche agrandie au-dessus du doigt à chaque appui.
    /// 1.7 : zoom réduit demandé par Hosit, 50x64 pt, lettre 30 pt
    /// (avant 64x82, lettre 40), ancrée au centre de la touche,
    /// gardée 0,10 s après le relâchement pour rester fluide.
    private func keyPreviewView(_ preview: KeyPreview, in size: CGSize) -> some View {
        let width: CGFloat = 50
        let height: CGFloat = 64
        let x = min(max(preview.anchor.x - width / 2, 2), max(2, size.width - width - 2))
        // anchor.y = haut de la touche : l'aperçu finit juste au-dessus.
        // Rangée chiffres en haut : pas de place au-dessus, l'aperçu
        // recouvre les rangées du haut, bien visible quand même.
        let y = max(2, preview.anchor.y - height - 2)
        return ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 11)
                .fill(palette.key)
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .stroke(Color.gray.opacity(0.45), lineWidth: 1))
                .shadow(color: .black.opacity(0.30), radius: 5, y: 2)
            Text(preview.label)
                .font(.system(size: preview.label.count > 2 ? 18 : 30))
                .foregroundColor(fg)
                .padding(.top, 7)
            Triangle()
                .fill(palette.key)
                .frame(width: 18, height: 10)
                .rotationEffect(.degrees(180))
                .offset(x: min(max(preview.anchor.x - x - width / 2, -width / 2 + 13), width / 2 - 13),
                        y: height - 2)
        }
        .frame(width: width, height: height)
        .offset(x: x, y: y)
        .allowsHitTesting(false)
        .zIndex(5)
        // 1.8 : aucun délai ni animation, lettre instantanée.
        .transition(.identity)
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

    /// Page 123 comme la photo Apple de Hosit, français et arabe
    /// même structure en 2 pages (demandé en 1.5 pour l'arabe) :
    /// chiffres / - / : ; ( ) € & @ " / #+= . , ? ! ' effacer.
    /// Arabe : chiffres ١ à ٠ (chiffres occidentaux en petit),
    /// ponctuation arabe ، ؟ ؛, retour bleu en bas.
    private var numberRows: [[Key]] {
        if model.arabic {
            let digits = zip(["١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩", "٠"],
                             ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]).map { letter($0.0, $0.1) }
            let r2 = zip(["-", "/", ":", "؛", "(", ")", "€", "&", "@", "\""],
                         ["–", "\\", "", "،", "[", "]", "$", "§", "", "\""]).map {
                letter($0.0, $0.1.isEmpty ? nil : $0.1)
            }
            return [digits, r2, symbolBottomRow(pageKey: "#+=", action: .symbols)]
        }
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) }
        let r2 = zip(["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""],
                     ["–", "\\", "", "~", "[", "]", "$", "§", "", "\""]).map {
            letter($0.0, $0.1.isEmpty ? nil : $0.1)
        }
        return [digits, r2, symbolBottomRow(pageKey: "#+=", action: .symbols)]
    }

    /// Page #+= comme la photo Apple de Hosit, français et arabe
    /// même structure : chiffres / [ ] { } # % ^ * + = /
    /// _ \ | ~ < > $ £ ¥ • / 123 . , ? ! ' effacer.
    /// Arabe : chiffres ١ à ٠, ٪ à la place de %, ، ؟ à la place
    /// de , ?. Symboles en petit comme les photos, retour bleu.
    private var symbolRows: [[Key]] {
        if model.arabic {
            let digits = zip(["١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩", "٠"],
                             ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]).map { letter($0.0, $0.1) }
            let r2 = zip(["[", "]", "{", "}", "#", "٪", "^", "*", "+", "="],
                         ["", "", "", "", "", "%", "", "†", "±", "≠"]).map {
                letter($0.0, $0.1.isEmpty ? nil : $0.1)
            }
            let r3 = zip(["_", "\\", "|", "~", "<", ">", "$", "£", "¥", "•"],
                         ["", "", "", "", "", "", "€", "€", "€", "."]).map {
                letter($0.0, $0.1.isEmpty ? nil : $0.1)
            }
            return [digits, r2, r3, symbolBottomRow(pageKey: "123", action: .numbers)]
        }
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
        if model.arabic {
            return [
                Key(label: pageKey, action: action, flex: 1.35, special: true),
                wide(".", "…"), wide("،"), wide("؟"), wide("!"), wide("'"),
                Key(label: "⌫", action: .delete, flex: 1.35, special: true)
            ]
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
        let punct = onSymbols ? "/" : (model.arabic ? "،" : ",")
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

    private func rowView(_ keys: [Key], rowID: String, height: CGFloat) -> some View {
        GeometryReader { geo in
            let spacing: CGFloat = 5
            let totalFlex = keys.reduce(0) { $0 + $1.flex }
            let unit = (geo.size.width - spacing * CGFloat(keys.count - 1)) / totalFlex
            HStack(spacing: spacing) {
                ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                    keyView(key, id: "\(rowID)-\(index)", height: height)
                        .frame(width: unit * key.flex)
                }
            }
        }
        .frame(height: height)
    }

    private func displayLabel(_ key: Key) -> String {
        if case .text = key.action, !model.arabic, (model.shifted || model.capsLock), key.label.count == 1 {
            return key.label.uppercased()
        }
        return key.label
    }

    @ViewBuilder
    private func keyView(_ key: Key, id: String, height: CGFloat) -> some View {
        if case .space = key.action, !model.emojiSearching {
            spaceKeyView
        } else {
            normalKeyView(key, id: id, height: height)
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
                .font(.system(size: 12, weight: .semibold))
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
        // 1.7 : changement de langue plus rapide, 0,12 s.
        .onLongPressGesture(minimumDuration: 0.12) {
            model.toggleLanguage()
        }
    }

    /// 1.7 : aucun zoom pour shift, 123, suppression et entrer
    /// (demandé par Hosit), ni ABC / #+=, même famille que 123.
    private func noZoom(_ key: Key) -> Bool {
        switch key.action {
        case .shift, .numbers, .symbols, .letters, .delete, .returnKey:
            return true
        default:
            return false
        }
    }

    private func normalKeyView(_ key: Key, id: String, height: CGFloat) -> some View {
        let isShiftActive: Bool = {
            if case .shift = key.action { return model.shifted || model.capsLock }
            return false
        }()
        let isPressed = pressedKeyID == id
        return GeometryReader { geo in
            // Haut-centre de la touche dans le repère du clavier
            // entier : l'aperçu agrandi se pose juste au-dessus,
            // centré sur la touche, pas sur le bout du doigt.
            let frame = geo.frame(in: .named("keyboard"))
            let anchor = CGPoint(x: frame.midX, y: frame.minY)
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(key.accent ? Color(hex: 0x007AFF)
                          : isShiftActive ? palette.accent : (key.special ? specialBg : keyBg))
                    .shadow(color: .black.opacity(palette.isDark ? 0 : 0.25), radius: 0, y: 1)
                if isPressed && !isShiftActive && !key.accent {
                    // Léger gris sur la touche appuyée, comme la vidéo :
                    // la touche agrandie au-dessus reste blanche.
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.gray.opacity(0.20))
                }
                keyLabel(key, isShiftActive: isShiftActive, height: height)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if let symbol = key.symbol {
                    Text(symbol)
                        .font(.system(size: 10))
                        .foregroundColor(symbolFg)
                        .padding(.top, 3)
                        .padding(.trailing, 4)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            // 1.7 : zoom d'appui réduit (1,02 au lieu de 1,05),
            // aucun zoom pour shift, 123, suppression, entrer.
            .scaleEffect(isPressed && !noZoom(key) ? 1.02 : 1)
            .zIndex(isPressed ? 2 : 0)
            .animation(.easeOut(duration: 0.05), value: isPressed)
            .gesture(keyGesture(key, id: id, anchor: anchor))
        }
    }

    /// 1.7 fluidité, surtout demandée par Hosit : le caractère est
    /// inséré dès l'appui, pas au relâchement, comme le clavier
    /// Apple. Appui long rapide (bulle après 0,09 s) : glisser pour
    /// choisir, relâcher remplace le caractère déjà inséré.
    /// Français et arabe, L = juste @, sans la lettre elle-même.
    private func keyGesture(_ key: Key, id: String, anchor: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("keyboard"))
            .onChanged { value in
                if pressedKeyID != id {
                    pressedKeyID = id
                    pressStart = Date()
                    popupKeyID = nil
                    downInsertedKeyID = nil
                    // Aperçu agrandi réduit, jamais pour shift, 123,
                    // suppression, entrer, espace, émoji, globe.
                    switch key.action {
                    case .space, .emojis, .theme, .globe, .language, .harakat:
                        break
                    default:
                        if !noZoom(key) {
                            model.showKeyPreview(label: displayLabel(key), anchor: anchor)
                        }
                    }
                    // Insertion immédiate dès l'appui : texte et
                    // suppression. Les voyelles arabes combinantes
                    // attendent le relâchement, sinon le remplacement
                    // par la bulle effacerait aussi la lettre d'avant.
                    switch key.action {
                    case .text(let value) where !isCombiningMark(value):
                        model.tap(key)
                        downInsertedKeyID = id
                    case .delete:
                        model.tap(key)
                        downInsertedKeyID = id
                    default:
                        break
                    }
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
                model.hideKeyPreview(after: 0.10)
                if popupKeyID == id, let popup = model.popup {
                    let option = popup.options[popup.selected]
                    if downInsertedKeyID == id {
                        model.replaceInsertedWithPopupOption(option)
                    } else {
                        model.insertPopupOption(option)
                    }
                } else if downInsertedKeyID == id {
                    // Déjà inséré dès l'appui, rien à refaire.
                } else if !moved {
                    if case .shift = key.action, duration >= 0.25 {
                        model.capsLock = true
                        model.shifted = false
                    } else {
                        model.tap(key)
                    }
                }
                model.popup = nil
                popupKeyID = nil
                downInsertedKeyID = nil
                pressedKeyID = nil
                pressStart = nil
            }
    }

    /// Voyelle arabe combinante (harakat) : insérée au relâchement.
    private func isCombiningMark(_ value: String) -> Bool {
        value.count == 1 && ["ّ", "َ", "ً", "ُ", "ٌ", "ِ", "ٍ", "ْ", "ٰ"].contains(value)
    }

    private func scheduleKeyLongPress(_ key: Key, id: String, anchor: CGPoint) {
        if case .delete = key.action {
            // Premier effacement déjà fait dès l'appui, répétition
            // après 0,32 s tenue, comme Apple.
            let work = DispatchWorkItem { model.beginDeleteRepeat() }
            pressWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32, execute: work)
            return
        }
        let options = longPressOptions(for: key)
        // Un seul autre choix suffit (ex. L = juste @).
        guard !options.isEmpty else { return }
        let work = DispatchWorkItem {
            popupKeyID = id
            // Bulle au-dessus de la lettre agrandie, qui reste
            // affichée dessous pendant tout l'appui long.
            model.showPopup(options: options,
                            anchor: CGPoint(x: anchor.x, y: anchor.y - 72),
                            isEmoji: false)
        }
        pressWork = work
        // 1.7 : réaction appui long plus rapide, 0,09 s.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09, execute: work)
    }

    /// Appui long : juste les AUTRES lettres ou symboles, sans
    /// la lettre elle-même (demandé par Hosit : L = juste @,
    /// toutes les touches, français, arabe, chiffres, symboles).
    /// Accents français, formes arabes et harakat, symbole en
    /// petit de la touche inclus.
    private func longPressOptions(for key: Key) -> [String] {
        guard case .text(let value) = key.action else { return [] }
        var options: [String]
        if key.symbol == "⚙" {
            if value == "/" {
                options = ["/", "\\", "|", "⚙"]
            } else if model.arabic {
                options = ["،", "؛", "؟", "⚙"]
            } else {
                options = [",", ";", ":", "⚙"]
            }
        } else {
            if model.arabic {
                options = arabicOptions(for: value)
            } else {
                options = frenchOptions(for: value)
            }
            if let symbol = key.symbol, !options.contains(symbol) {
                options.append(symbol)
            }
        }
        let shifted = !model.arabic && (model.shifted || model.capsLock)
        if shifted {
            options = options.map { $0.uppercased() }
        }
        // Retirer la touche elle-même (majuscule comprise), garder
        // les autres choix dans l'ordre, sans doublon.
        let base = shifted ? value.uppercased() : value
        var seen = Set<String>()
        options = options.filter { $0 != base && seen.insert($0).inserted }
        return Array(options.prefix(10))
    }

    /// Choix d'appui long comme le clavier Apple français, sans
    /// lettres en trop (L : juste @ après retrait de la lettre,
    /// avant il y avait aussi ł et ľ). Chaque touche vérifiée.
    /// La lettre elle-même est retirée dans longPressOptions.
    private func frenchOptions(for value: String) -> [String] {
        switch value.lowercased() {
        case "a": return ["a", "à", "á", "â", "ä", "æ", "ã", "å"]
        case "z": return ["z", "ž"]
        case "e": return ["e", "é", "è", "ê", "ë"]
        case "r": return ["r", "ř"]
        case "t": return ["t", "ť"]
        case "y": return ["y", "ÿ", "ý"]
        case "u": return ["u", "ù", "ú", "û", "ü"]
        case "i": return ["i", "î", "ï", "í", "ì"]
        case "o": return ["o", "ô", "ö", "ò", "ó", "œ", "õ", "ø"]
        case "p": return ["p"]
        case "q": return ["q"]
        case "s": return ["s", "ß", "ś", "š"]
        case "d": return ["d", "ď", "đ"]
        case "f": return ["f"]
        case "g": return ["g", "ğ"]
        case "h": return ["h"]
        case "j": return ["j"]
        case "k": return ["k"]
        case "l": return ["l"]
        case "m": return ["m"]
        case "w": return ["w"]
        case "x": return ["x"]
        case "c": return ["c", "ç"]
        case "v": return ["v"]
        case "b": return ["b"]
        case "n": return ["n", "ñ"]
        case "'": return ["'", "’", "‘"]
        case "é": return ["é", "è", "ê", "ë", "e"]
        case "è": return ["è", "é", "ê", "ë", "e"]
        case "ê": return ["ê", "é", "è", "ë", "e"]
        case "à": return ["à", "á", "â", "ä", "a"]
        case "ù": return ["ù", "ú", "û", "ü", "u"]
        case "ç": return ["ç", "c"]
        case "î": return ["î", "ï", "í", "ì", "i"]
        case "ô": return ["ô", "ö", "ò", "ó", "o"]
        case "ë": return ["ë", "é", "è", "ê", "e"]
        case "ï": return ["ï", "î", "í", "ì", "i"]
        case "1": return ["1", "¹", "½"]
        case "2": return ["2", "²"]
        case "3": return ["3", "³"]
        case "4": return ["4", "⁴"]
        case "5": return ["5", "⁵"]
        case "6": return ["6", "⁶"]
        case "7": return ["7", "⁷"]
        case "8": return ["8", "⁸"]
        case "9": return ["9", "⁹"]
        case "0": return ["0", "°"]
        case ".": return [".", "…"]
        case ",": return [",", ";", ":"]
        case "-": return ["-", "–", "—"]
        case "/": return ["/", "\\", "|"]
        case ":": return [":", ";"]
        case ";": return [";", ":"]
        case "(": return ["(", "[", "{"]
        case ")": return [")", "]", "}"]
        case "€": return ["€", "$", "£", "¥"]
        case "&": return ["&", "§"]
        case "@": return ["@", "#"]
        case "\"": return ["\"", "«", "»", "“", "”"]
        case "?": return ["?", "¿"]
        case "!": return ["!", "¡"]
        case "_": return ["_", "-"]
        case "+": return ["+", "±"]
        case "=": return ["=", "≠"]
        case "[": return ["[", "{"]
        case "]": return ["]", "}"]
        case "{": return ["{", "["]
        case "}": return ["}", "]"]
        case "#": return ["#"]
        case "%": return ["%", "‰"]
        case "^": return ["^", "°"]
        case "*": return ["*", "†", "•"]
        case "\\": return ["\\", "/", "|"]
        case "|": return ["|", "\\", "/"]
        case "~": return ["~", "≈"]
        case "<": return ["<", "«"]
        case ">": return [">", "»"]
        case "$": return ["$", "€", "£", "¥"]
        case "£": return ["£", "€", "$", "¥"]
        case "¥": return ["¥", "€", "$", "£"]
        case "•": return ["•", "·"]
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
        case "٪": return ["٪", "%", "‰"]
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
            // Symboles des pages 123 et #+= arabes : mêmes choix
            // qu'en français (€ $ £ ¥, crochets, etc.).
            return frenchOptions(for: value)
        }
    }

    /// Libellés en contour comme les photos.
    @ViewBuilder
    private func keyLabel(_ key: Key, isShiftActive: Bool, height: CGFloat) -> some View {
        let color = (isShiftActive || key.accent) ? Color.white : fg
        switch key.action {
        case .shift:
            Image(systemName: model.capsLock ? "capslock" : "shift")
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(color)
        case .delete:
            Image(systemName: "delete.left")
                .font(.system(size: 21, weight: .regular))
                .foregroundColor(color)
        case .emojis:
            Image(systemName: "face.smiling")
                .font(.system(size: 23, weight: .regular))
                .foregroundColor(color)
        case .returnKey:
            Image(systemName: "return")
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(color)
        case .globe:
            Image(systemName: "globe")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(color)
        default:
            Text(displayLabel(key))
                .font(.system(size: key.label.count > 2 ? 17 : (height >= 64 ? 25 : (height <= 42 ? 21 : 23))))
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

    /// Barre « Rechercher un Emoji » en haut, exactement comme la
    /// photo Apple de Hosit. Toucher la barre = recherche : les
    /// lettres s'affichent sous les résultats pour taper le mot
    /// (chat, cœur, feu…), Annuler revient aux émojis.
    private var emojiSearchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16))
                    .foregroundColor(symbolFg)
                if model.emojiQuery.isEmpty {
                    Text("Rechercher un Emoji")
                        .font(.system(size: 17))
                        .foregroundColor(symbolFg)
                } else {
                    Text(model.emojiQuery)
                        .font(.system(size: 17))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                if model.emojiSearching {
                    Text("|")
                        .font(.system(size: 17, weight: .light))
                        .foregroundColor(Color(hex: 0x007AFF))
                }
                Spacer()
                if !model.emojiQuery.isEmpty {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(symbolFg)
                        .contentShape(Rectangle())
                        .onTapGesture { model.emojiQuery = "" }
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(palette.isDark ? specialBg : Color.white.opacity(0.65),
                        in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .onTapGesture {
                EmojiCatalog.warmSearchIndex()
                model.emojiSearching = true
            }
            if model.emojiSearching {
                Text("Annuler")
                    .font(.system(size: 16))
                    .foregroundColor(Color(hex: 0x007AFF))
                    .contentShape(Rectangle())
                    .onTapGesture { model.endEmojiSearch() }
            }
        }
        .frame(height: 40)
    }

    /// Rangée du bas pendant la recherche émojis.
    private var searchBottomRow: [Key] {
        [
            Key(label: model.arabic ? "أبج" : "ABC", action: .letters, flex: 1.25, special: true),
            Key(label: "espace", action: .space, flex: 4.6),
            Key(label: "⌫", action: .delete, flex: 1.35, special: true),
            Key(label: "⏎", action: .returnKey, flex: 1.5, special: true, accent: true)
        ]
    }

    /// Émojis comme la photo Apple de Hosit : 4 rangées de 8 grands
    /// émojis, défilement HORIZONTAL au doigt, catégories en bas.
    /// Pendant la recherche : 2 rangées de résultats au-dessus des
    /// lettres. Grille UIKit (UICollectionView), défilement fiable.
    private var emojiPage: some View {
        EmojiCollectionView(sections: model.emojiSearching
                                ? [(id: "search", name: "Recherche", icon: "🔍",
                                    items: EmojiCatalog.search(model.emojiQuery))]
                                : allEmojiSections,
                            model: model)
            .frame(height: model.emojiSearching ? 96 : 196)
    }

    /// Barre des catégories en bas, comme la photo.
    private func categoryIcon(_ id: String) -> String {
        switch id {
        case "recents": return "clock"
        case "smileys": return "face.smiling"
        case "animals": return "dog"
        case "food": return "carrot"
        case "activities": return "soccerball"
        case "travel": return "car"
        case "objects": return "lightbulb"
        case "symbols": return "heart"
        case "flags": return "flag"
        default: return "face.smiling"
        }
    }

    /// Icônes catégories comme la photo : horloge, visage, chien,
    /// pomme, ballon, voiture, ampoule, cœur, drapeau.
    @ViewBuilder
    private func categoryIconView(_ id: String) -> some View {
        if id == "food" {
            Image(systemName: UIImage(systemName: "apple.logo") != nil ? "apple.logo" : "carrot")
                .font(.system(size: 18, weight: .regular))
        } else if id == "animals" {
            Image(systemName: UIImage(systemName: "dog") != nil ? "dog" : "pawprint")
                .font(.system(size: 18, weight: .regular))
        } else {
            Image(systemName: categoryIcon(id))
                .font(.system(size: 18, weight: .regular))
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
                categoryIconView(section.id)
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
                .frame(width: 46, height: 44)
                .contentShape(Rectangle())
                .onTapGesture { model.controller?.deleteBackward() }
                .onLongPressGesture(minimumDuration: 0.25) {
                    for _ in 0..<12 { model.controller?.deleteBackward() }
                }
        }
        .frame(height: 44)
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
        .frame(height: 220)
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
        .onTapGesture {
            // Appliqué tout de suite et retour aux lettres pour le
            // voir en vrai (1.6 : avant on restait sur la page des
            // thèmes, Hosit voyait « ça ne fonctionne pas »).
            model.selectTheme(theme)
            model.page = .letters
        }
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

// MARK: - Grille émojis UIKit, défilement horizontal fiable

/// Grille émojis horizontale (4 rangées) en UICollectionView :
/// le défilement au doigt est celui d'iOS, comme Apple.
struct EmojiCollectionView: UIViewRepresentable {
    let sections: [(id: String, name: String, icon: String, items: [EmojiItem])]
    @ObservedObject var model: KeyboardModel

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UICollectionView {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        // 1.7 : 4 lignes de 8 exactement comme la photo de Hosit.
        layout.itemSize = CGSize(width: 50, height: 45)
        layout.minimumLineSpacing = 3
        layout.minimumInteritemSpacing = 3
        layout.sectionInset = UIEdgeInsets(top: 2, left: 4, bottom: 2, right: 4)
        let collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.alwaysBounceHorizontal = true
        collection.delaysContentTouches = false
        collection.dataSource = context.coordinator
        collection.delegate = context.coordinator
        collection.register(EmojiCell.self, forCellWithReuseIdentifier: "emoji")
        let longPress = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleLongPress(_:)))
        // 1.7 : appui long émoji plus rapide, 0,08 s, annulé dès
        // que le doigt glisse pour défiler.
        longPress.minimumPressDuration = 0.08
        longPress.allowableMovement = 12
        collection.addGestureRecognizer(longPress)
        context.coordinator.collectionView = collection
        DispatchQueue.main.async {
            context.coordinator.scrollToCategory(model.emojiCategory, animated: false)
        }
        return collection
    }

    func updateUIView(_ collection: UICollectionView, context: Context) {
        context.coordinator.parent = self
        // 8 émojis par rangée exactement comme la photo, quelle
        // que soit la largeur de l'iPhone.
        if collection.bounds.width > 0,
           let layout = collection.collectionViewLayout as? UICollectionViewFlowLayout {
            let cellW = (collection.bounds.width - 8 - 7 * 3) / 8
            if abs(layout.itemSize.width - cellW) > 0.5 {
                layout.itemSize = CGSize(width: cellW, height: 45)
                layout.invalidateLayout()
            }
        }
        let signature = sections.map { "\($0.id):\($0.items.count)" }.joined(separator: "|")
            + "#" + (sections.first?.items.map(\.value).joined() ?? "")
        if signature != context.coordinator.signature {
            context.coordinator.signature = signature
            collection.reloadData()
            if model.emojiSearching {
                collection.setContentOffset(.zero, animated: false)
            }
        }
        if model.emojiCategory != context.coordinator.lastCategory {
            context.coordinator.lastCategory = model.emojiCategory
            if !context.coordinator.suppressScroll {
                DispatchQueue.main.async {
                    context.coordinator.scrollToCategory(model.emojiCategory, animated: true)
                }
            }
            context.coordinator.suppressScroll = false
        }
    }

    final class Coordinator: NSObject, UICollectionViewDataSource, UICollectionViewDelegate {
        var parent: EmojiCollectionView
        weak var collectionView: UICollectionView?
        var signature = ""
        var lastCategory = -1
        var suppressScroll = false
        private var longPressStart: CGPoint = .zero
        private var suppressTapUntil = Date.distantPast

        init(parent: EmojiCollectionView) { self.parent = parent }

        func numberOfSections(in collectionView: UICollectionView) -> Int {
            parent.sections.count
        }

        func collectionView(_ collectionView: UICollectionView,
                            numberOfItemsInSection section: Int) -> Int {
            parent.sections[section].items.count
        }

        func collectionView(_ collectionView: UICollectionView,
                            cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: "emoji", for: indexPath) as! EmojiCell
            cell.label.text = parent.sections[indexPath.section].items[indexPath.item].value
            return cell
        }

        func collectionView(_ collectionView: UICollectionView,
                            didSelectItemAt indexPath: IndexPath) {
            guard Date() >= suppressTapUntil else { return }
            parent.model.insertEmoji(
                parent.sections[indexPath.section].items[indexPath.item].value)
        }

        func collectionView(_ collectionView: UICollectionView,
                            didHighlightItemAt indexPath: IndexPath) {
            collectionView.cellForItem(at: indexPath)?.backgroundColor =
                UIColor.gray.withAlphaComponent(0.25)
        }

        func collectionView(_ collectionView: UICollectionView,
                            didUnhighlightItemAt indexPath: IndexPath) {
            collectionView.cellForItem(at: indexPath)?.backgroundColor = .clear
        }

        func scrollToCategory(_ category: Int, animated: Bool) {
            guard let collection = collectionView,
                  parent.sections.indices.contains(category) else { return }
            lastCategory = category
            if parent.sections[category].items.isEmpty {
                collection.setContentOffset(.zero, animated: animated)
                return
            }
            collection.scrollToItem(
                at: IndexPath(item: 0, section: category),
                at: .left, animated: animated)
        }

        /// Catégorie en bas suit le défilement manuel, comme Apple.
        func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
            updateCategoryFromScroll()
        }

        func scrollViewDidEndDragging(_ scrollView: UIScrollView,
                                      willDecelerate decelerate: Bool) {
            if !decelerate { updateCategoryFromScroll() }
        }

        private func updateCategoryFromScroll() {
            guard let collection = collectionView else { return }
            let center = CGPoint(x: collection.contentOffset.x + collection.bounds.width / 2,
                                 y: collection.bounds.height / 2)
            guard let indexPath = collection.indexPathForItem(at: center),
                  indexPath.section != parent.model.emojiCategory else { return }
            suppressScroll = true
            parent.model.emojiCategory = indexPath.section
        }

        /// Appui long : bulle des variantes de teinte de peau,
        /// sélection bleue, glisser pour choisir, relâcher pour écrire.
        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard let collection = collectionView else { return }
            let location = gesture.location(in: collection)
            switch gesture.state {
            case .began:
                guard let indexPath = collection.indexPathForItem(at: location) else { return }
                let item = parent.sections[indexPath.section].items[indexPath.item]
                guard !item.variants.isEmpty,
                      let cell = collection.cellForItem(at: indexPath) else { return }
                longPressStart = location
                suppressTapUntil = Date().addingTimeInterval(10)
                // Ancre convertie dans la vue du clavier entier,
                // même repère que la bulle SwiftUI.
                var root: UIView = collection
                while let superview = root.superview { root = superview }
                let anchor = cell.superview?.convert(cell.center, to: root) ?? cell.center
                parent.model.showPopup(options: item.options, anchor: anchor, isEmoji: true)
            case .changed:
                guard parent.model.popup != nil else { return }
                parent.model.updatePopupSelection(translation: CGSize(
                    width: location.x - longPressStart.x,
                    height: location.y - longPressStart.y))
            case .ended, .cancelled, .failed:
                if let popup = parent.model.popup {
                    parent.model.insertEmoji(popup.options[popup.selected])
                    parent.model.popup = nil
                }
                suppressTapUntil = Date().addingTimeInterval(0.3)
            default:
                break
            }
        }
    }
}

/// Cellule émoji : grand émoji taille Apple (34 pt), 4 lignes de 8.
final class EmojiCell: UICollectionViewCell {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 34)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(label)
        layer.cornerRadius = 8
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilisé") }
}
