import UIKit
import SwiftUI

final class KeyboardViewController: UIInputViewController {
    private var hosting: UIHostingController<KeyboardView>?
    private var model: KeyboardModel?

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
            // Clavier moins haut (1.3) : 248 pt au lieu de 302, pour que
            // la barre d'écriture reste entière visible au-dessus.
            view.heightAnchor.constraint(equalToConstant: 248)
        ])
        host.didMove(toParent: self)
        hosting = host
        updateAppearance()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateAppearance()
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
    /// Bulle d'appui long affichée au-dessus de la touche ou de l'émoji.
    @Published var popup: KeyPopup?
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
        popup = KeyPopup(options: options, selected: 0, anchor: anchor, isEmoji: isEmoji)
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
        controller?.deleteBackward()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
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
