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
            view.heightAnchor.constraint(equalToConstant: 302)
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
    @Published var recentEmojis: [String] {
        didSet { UserDefaults.standard.set(recentEmojis, forKey: "keypadRecentEmojis") }
    }

    enum Page { case letters, numbers, emojis, themes }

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

    func longPress(_ key: Key) {
        if let symbol = key.symbol {
            controller?.insert(symbol)
        }
    }
}

struct Key: Identifiable {
    enum Action {
        case text(String), space, returnKey, delete, shift
        case numbers, letters, emojis, language, theme, globe, harakat
    }
    let id = UUID()
    let label: String
    var symbol: String? = nil
    var action: Action
    var flex: CGFloat = 1
    var special = false
}

extension KeyboardViewController: UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}
