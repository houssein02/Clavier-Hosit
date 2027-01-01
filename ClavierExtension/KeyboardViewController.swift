import UIKit
import SwiftUI
import Combine

final class KeyboardViewController: UIInputViewController {
    private var hosting: UIHostingController<KeyboardView>?
    private var model: KeyboardModel?
    private var heightConstraint: NSLayoutConstraint?
    private var cancellables: Set<AnyCancellable> = []

    override func viewDidLoad() {
        super.viewDidLoad()
        let model = KeyboardModel(controller: self)
        self.model = model
        let host = UIHostingController(rootView: KeyboardView(model: model))
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            // Taille mesurée sur la photo de Hosit (1290x2796, @3x) :
            // fond du clavier à 555 pt, bas des touches à 851 pt,
            // soit 296 pt, barre Message entière au-dessus (500-544 pt).
            // 290 pt ici : touches agrandies comme la photo, barre
            // Message toujours entière. En 1.4, 248 pt = trop petit.
        ])
        // Hauteur selon la page, comme Apple : lettres 290 pt,
        // émojis 306 pt (barre de recherche + 4 rangées de 8 +
        // catégories, comme la photo), recherche émojis 387 pt
        // (résultats + lettres dessous).
        let height = view.heightAnchor.constraint(equalToConstant: 290)
        height.isActive = true
        heightConstraint = height
        Publishers.CombineLatest(model.$page, model.$emojiSearching)
            .sink { [weak self] page, searching in
                guard let self else { return }
                let target: CGFloat = searching ? 387 : (page == .emojis ? 306 : 290)
                if self.heightConstraint?.constant != target {
                    self.heightConstraint?.constant = target
                    self.view.layoutIfNeeded()
                }
            }
            .store(in: &cancellables)
        host.didMove(toParent: self)
        hosting = host
        updateAppearance()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateAppearance()
        // Relire le thème à chaque ouverture du clavier.
        if let model { model.theme = ThemeStore.load() }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        // 1.7 : clair/sombre automatique en direct si le système change.
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateAppearance()
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAppearance()
    }

    /// Clair / sombre comme le clavier Apple d'origine : on suit
    /// l'apparence demandée par l'application, sinon celle du système.
    private func updateAppearance() {
        switch textDocumentProxy.keyboardAppearance {
        case .dark:
            model?.systemDark = true
        case .light:
            model?.systemDark = false
        default:
            model?.systemDark = traitCollection.userInterfaceStyle == .dark
        }
    }

    func insert(_ text: String) {
        textDocumentProxy.insertText(text)
        UIDevice.current.playInputClick()
    }

    func deleteBackward() {
        textDocumentProxy.deleteBackward()
        UIDevice.current.playInputClick()
    }
}

final class KeyboardModel: ObservableObject {
    weak var controller: KeyboardViewController?

    @Published var arabic = false
    @Published var shifted = false
    @Published var capsLock = false
    @Published var page: Page = .letters
    @Published var systemDark = true
    @Published var theme: KeyPadTheme {
        didSet { ThemeStore.save(theme) }
    }
    @Published var emojiCategory = 0 // 0 = récents, ensuite les catégories
    /// Recherche émojis comme la photo Apple : barre en haut,
    /// lettres dessous pour taper le mot, résultats filtrés.
    @Published var emojiSearching = false
    @Published var emojiQuery = ""

    func endEmojiSearch() {
        emojiSearching = false
        emojiQuery = ""
    }
    /// Bulle d'appui long affichée au-dessus de la touche ou de l'émoji.
    @Published var popup: KeyPopup?
    /// Touche agrandie au-dessus du doigt à chaque appui, comme la
    /// vidéo de Hosit. Dans le modèle (pas en @State de la vue) :
    /// en 1.4 l'aperçu blanc sur blanc n'existait que pendant le
    /// toucher, donc invisible en frappe rapide et masqué après
    /// 0,20 s par la bulle d'appui long. Ici il reste affiché
    /// 0,18 s après le relâchement, le temps d'être vu.
    @Published var keyPreview: KeyPreview?
    private var previewToken = 0
    private var previewHideWork: DispatchWorkItem?
    private var deleteTimer: Timer?
    @Published var recentEmojis: [String] {
        didSet { UserDefaults.standard.set(recentEmojis, forKey: "keypadRecentEmojis") }
    }

    enum Page { case letters, numbers, symbols, emojis, themes }

    init(controller: KeyboardViewController) {
        self.controller = controller
        self.theme = ThemeStore.load()
        self.recentEmojis = UserDefaults.standard.stringArray(forKey: "keypadRecentEmojis") ?? []
        // Sans émoji récent, ouvrir sur les smileys, pas sur une page vide.
        self.emojiCategory = self.recentEmojis.isEmpty ? 1 : 0
    }

    var needsGlobe: Bool { controller?.needsInputModeSwitchKey ?? false }
    var palette: KeyPadTheme.Palette { theme.palette(systemDark: systemDark) }

    func toggleLanguage() {
        arabic.toggle()
        page = .letters
        shifted = false
        capsLock = false
    }

    func insertEmoji(_ emoji: String) {
        controller?.insert(emoji)
        recentEmojis.removeAll { $0 == emoji }
        recentEmojis.insert(emoji, at: 0)
        if recentEmojis.count > 40 {
            recentEmojis = Array(recentEmojis.prefix(40))
        }
    }

    func selectTheme(_ newTheme: KeyPadTheme) {
        theme = newTheme
    }

    func tap(_ key: Key) {
        // Pendant la recherche émojis, les lettres tapent dans la
        // barre de recherche, pas dans le message.
        if emojiSearching {
            switch key.action {
            case .text(let value):
                var text = value
                if !arabic && (shifted || capsLock) { text = text.uppercased() }
                emojiQuery += text
                if shifted && !capsLock { shifted = false }
                return
            case .space:
                emojiQuery += " "
                return
            case .delete:
                if !emojiQuery.isEmpty { emojiQuery.removeLast() }
                return
            case .returnKey:
                endEmojiSearch()
                return
            case .letters:
                endEmojiSearch()
                page = .letters
                return
            case .shift:
                break // majuscule normale, traitée plus bas
            default:
                return
            }
        }
        switch key.action {
        case .text(let value):
            var text = value
            if !arabic && (shifted || capsLock) { text = text.uppercased() }
            controller?.insert(text)
            if shifted && !capsLock { shifted = false }
        case .space:
            controller?.insert(" ")
        case .returnKey:
            controller?.insert("\n")
        case .delete:
            controller?.deleteBackward()
        case .shift:
            if shifted && !capsLock { capsLock = true }
            else if capsLock { capsLock = false; shifted = false }
            else { shifted = true }
        case .numbers:
            page = .numbers
        case .symbols:
            page = .symbols
        case .letters:
            page = .letters
        case .emojis:
            EmojiCatalog.warmSearchIndex()
            page = .emojis
        case .language:
            toggleLanguage()
        case .theme:
            page = .themes
        case .globe:
            controller?.advanceToNextInputMode()
        case .harakat:
            // Touche voyelles arabe : montre / cache les harakat.
            shifted.toggle()
            capsLock = false
        }
    }

    // MARK: - Bulle d'appui long, sélection bleue

    func showPopup(options: [String], anchor: CGPoint, isEmoji: Bool) {
        // 1.8 : pour une touche, la lettre agrandie reste affichée
        // pendant l'appui long, la bulle s'ouvre au-dessus d'elle.
        // Pour un émoji, pas de lettre à garder.
        if isEmoji {
            previewHideWork?.cancel()
            keyPreview = nil
        }
        popup = KeyPopup(options: options, selected: 0, anchor: anchor, isEmoji: isEmoji)
    }

    /// Affiche la touche agrandie au-dessus de la touche appuyée.
    /// anchor = haut-centre de la touche, repère du clavier entier.
    func showKeyPreview(label: String, anchor: CGPoint) {
        previewHideWork?.cancel()
        previewToken += 1
        keyPreview = KeyPreview(label: label, anchor: anchor, token: previewToken)
    }

    /// Cache la touche agrandie après un court délai, sauf si une
    /// autre touche a été appuyée entre-temps.
    func hideKeyPreview(after delay: TimeInterval) {
        let token = previewToken
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.previewToken == token else { return }
            self.keyPreview = nil
        }
        previewHideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Glisser le doigt déplace la sélection bleue dans la bulle.
    func updatePopupSelection(translation: CGSize) {
        guard var current = popup else { return }
        let col = min(max(Int((translation.width / current.cellWidth).rounded()), 0),
                      current.columns - 1)
        let row = current.rows > 1
            ? min(max(Int((translation.height / current.cellHeight).rounded()), 0),
                  current.rows - 1)
            : 0
        current.selected = min(row * current.columns + col, current.options.count - 1)
        if current.selected != popup?.selected {
            popup = current
        }
    }

    /// Relâcher sur un choix de la bulle l'écrit.
    /// ⚙ ouvre les thèmes, le reste est du texte.
    func insertPopupOption(_ option: String) {
        if emojiSearching && option != "⚙" {
            emojiQuery += option
            if shifted && !capsLock { shifted = false }
            return
        }
        if option == "⚙" {
            page = .themes
            return
        }
        controller?.insert(option)
        if shifted && !capsLock { shifted = false }
    }

    /// 1.7 fluidité : la lettre est insérée dès l'appui (pas au
    /// relâchement). Si l'appui long ouvre la bulle et qu'un autre
    /// choix est relâché, on remplace le caractère déjà inséré.
    func replaceInsertedWithPopupOption(_ option: String) {
        if emojiSearching && option != "⚙" {
            if !emojiQuery.isEmpty { emojiQuery.removeLast() }
            emojiQuery += option
            if shifted && !capsLock { shifted = false }
            return
        }
        controller?.deleteBackward()
        if option == "⚙" {
            page = .themes
            return
        }
        controller?.insert(option)
        if shifted && !capsLock { shifted = false }
    }

    // MARK: - Effacer en appui long

    func beginDeleteRepeat() {
        stopDeleteRepeat()
        // 1.7 : premier effacement déjà fait dès l'appui dans la vue,
        // ici seulement la répétition, un peu plus rapide (0,06 s).
        if emojiSearching {
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
                guard let self, !self.emojiQuery.isEmpty else { return }
                self.emojiQuery.removeLast()
            }
            return
        }
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            self?.controller?.deleteBackward()
        }
    }

    func stopDeleteRepeat() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }
}

/// Bulle d'appui long : choix de lettres ou variantes d'émoji,
/// sélection bleue, affichée au-dessus de la touche comme Apple.
struct KeyPopup {
    let options: [String]
    var selected: Int
    let anchor: CGPoint
    let isEmoji: Bool

    /// Émojis à beaucoup de variantes (couples) : grille de 5.
    /// Sinon une seule rangée, comme la bulle Apple.
    var columns: Int { isEmoji && options.count > 6 ? 5 : options.count }
    var rows: Int { (options.count + columns - 1) / columns }
    var cellWidth: CGFloat { isEmoji ? 42 : (options.count > 8 ? 34 : 42) }
    var cellHeight: CGFloat { isEmoji && rows > 1 ? 38 : 46 }
}

/// Touche agrandie à l'appui, comme la vidéo de Hosit.
struct KeyPreview: Equatable {
    let label: String
    let anchor: CGPoint
    let token: Int
}

struct Key: Identifiable {
    enum Action {
        case text(String), space, returnKey, delete, shift
        case numbers, symbols, letters, emojis, language, theme, globe, harakat
    }
    let id = UUID()
    let label: String
    var symbol: String? = nil
    var action: Action
    var flex: CGFloat = 1
    var special = false
    /// Retour bleu des pages 123 et #+=, comme les photos Apple.
    var accent = false
}

extension KeyboardViewController: UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}
