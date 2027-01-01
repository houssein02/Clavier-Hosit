import SwiftUI

/// Thèmes du clavier KeyPad, partagés entre l'application et l'extension.
/// Le thème par défaut « Apple » suit le clair / sombre du système,
/// avec les couleurs du clavier iPhone d'origine.
enum KeyPadTheme: String, CaseIterable, Identifiable {
    case apple
    case appleLight
    case appleDark
    case emeraldGold
    case blue
    case rose
    case violet
    case blackGold

    var id: String { rawValue }

    var name: String {
        switch self {
        case .apple: return "Apple (automatique)"
        case .appleLight: return "Apple clair"
        case .appleDark: return "Apple sombre"
        case .emeraldGold: return "Vert émeraude et doré"
        case .blue: return "Bleu"
        case .rose: return "Rose"
        case .violet: return "Violet"
        case .blackGold: return "Noir et doré"
        }
    }

    struct Palette {
        let bg: Color
        let key: Color
        let special: Color
        let fg: Color
        let symbol: Color
        let accent: Color
        let isDark: Bool
    }

    // Comme les photos de Hosit : fond gris clair, TOUTES les touches
    // blanches, majuscule, effacer, 123, virgule, émoji, espace, point
    // et retour aussi. Pas de touches gris foncé.
    static let appleLightPalette = Palette(
        bg: Color(hex: 0xD8DAE0), key: .white, special: .white,
        fg: .black, symbol: Color(hex: 0x8A8A8E), accent: Color(hex: 0x007AFF),
        isDark: false)

    // Couleurs du clavier iPhone d'origine, mode sombre.
    static let appleDarkPalette = Palette(
        bg: Color(hex: 0x1C1C1E), key: Color(hex: 0x3F3F42), special: Color(hex: 0x2E2E30),
        fg: .white, symbol: Color(hex: 0x9E9EA3), accent: Color(hex: 0x0A84FF),
        isDark: true)

    func palette(systemDark: Bool) -> Palette {
        switch self {
        case .apple:
            // 1.7 : automatique selon le système, demandé par Hosit.
            // Clair = toutes touches blanches des photos, sombre =
            // couleurs du clavier iPhone d'origine en mode sombre.
            return systemDark ? Self.appleDarkPalette : Self.appleLightPalette
        case .appleLight:
            // Vrai clair Apple d'origine, touches spéciales grises :
            // distinct du thème par défaut tout blanc des photos
            // (avant, Apple et Apple clair étaient identiques,
            // changer entre les deux ne montrait rien).
            return Palette(bg: Color(hex: 0xD1D3D9), key: .white,
                           special: Color(hex: 0xABB0BA), fg: .black,
                           symbol: Color(hex: 0x8A8A8E),
                           accent: Color(hex: 0x007AFF), isDark: false)
        case .appleDark:
            return Self.appleDarkPalette
        case .emeraldGold:
            return Palette(bg: Color(hex: 0x06231B), key: Color(hex: 0x0E3B2C),
                           special: Color(hex: 0x082A20), fg: Color(hex: 0xF5E7C1),
                           symbol: Color(hex: 0xC9A227), accent: Color(hex: 0xC9A227),
                           isDark: true)
        case .blue:
            return Palette(bg: Color(hex: 0xC7D8EE), key: .white,
                           special: .white, fg: Color(hex: 0x0B2A4A),
                           symbol: Color(hex: 0x3A6EA5), accent: Color(hex: 0x007AFF),
                           isDark: false)
        case .rose:
            return Palette(bg: Color(hex: 0xF7DCE5), key: .white,
                           special: .white, fg: Color(hex: 0x5A1030),
                           symbol: Color(hex: 0xB04A6E), accent: Color(hex: 0xE91E63),
                           isDark: false)
        case .violet:
            return Palette(bg: Color(hex: 0x1E1033), key: Color(hex: 0x35205E),
                           special: Color(hex: 0x281747), fg: Color(hex: 0xF1E9FF),
                           symbol: Color(hex: 0xB79CFF), accent: Color(hex: 0x9B6DFF),
                           isDark: true)
        case .blackGold:
            return Palette(bg: Color(hex: 0x0A0A0A), key: Color(hex: 0x1F1F1F),
                           special: Color(hex: 0x141414), fg: Color(hex: 0xF5D67B),
                           symbol: Color(hex: 0xC9A227), accent: Color(hex: 0xC9A227),
                           isDark: true)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

/// Sauvegarde du thème choisi. Sans accès complet ni groupe d'applications,
/// l'application et le clavier ont chacun leur mémoire : le choix fait
/// dans le clavier s'applique tout de suite, celui fait dans l'application
/// sert d'aperçu et de choix par défaut à recopier dans le clavier.
enum ThemeStore {
    static let key = "keypadTheme"

    static func load() -> KeyPadTheme {
        if let raw = UserDefaults.standard.string(forKey: key),
           let theme = KeyPadTheme(rawValue: raw) {
            return theme
        }
        return .apple
    }

    static func save(_ theme: KeyPadTheme) {
        UserDefaults.standard.set(theme.rawValue, forKey: key)
    }
}
