import UIKit
import SwiftUI

final class KeyboardViewController: UIInputViewController {
    private var hosting: UIHostingController<KeyboardView>?

    override func viewDidLoad() {
        super.viewDidLoad()
        let model = KeyboardModel(controller: self)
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
    @Published var dark: Bool {
        didSet { UserDefaults.standard.set(dark, forKey: "clavierDark") }
    }

    enum Page { case letters, numbers, emojis }

    init(controller: KeyboardViewController) {
        self.controller = controller
        self.dark = UserDefaults.standard.object(forKey: "clavierDark") as? Bool ?? true
    }

    var needsGlobe: Bool { controller?.needsInputModeSwitchKey ?? false }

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
            arabic.toggle()
            page = .letters
            shifted = false; capsLock = false
        case .theme:
            dark.toggle()
        case .globe:
            controller?.advanceToNextInputMode()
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
        case numbers, letters, emojis, language, theme, globe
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
