import Foundation

/// Catalogue émojis complet, même configuration que le clavier Apple :
/// récents, smileys et personnes, animaux et nature, nourriture et
/// boissons, activités, voyages et lieux, objets, symboles, drapeaux.
/// Les émojis sont générés depuis les plages Unicode officielles et
/// filtrés par les propriétés Unicode du système : seuls les vrais
/// émojis de la version d'iOS installée sont gardés.
struct EmojiCategory: Identifiable {
    let id: String
    let name: String
    let icon: String
    let emojis: [String]
}

enum EmojiCatalog {
    static let categories: [EmojiCategory] = build()

    private static func build() -> [EmojiCategory] {
        var seen = Set<String>()

        func collect(_ ranges: [ClosedRange<UInt32>], extra: [String] = []) -> [String] {
            var result: [String] = []
            for range in ranges {
                for value in range {
                    guard let scalar = Unicode.Scalar(value) else { continue }
                    let props = scalar.properties
                    // Pas de propriété isEmojiComponent en Swift : composants
                    // exclus explicitement (teintes de peau, tags, keycap, ZWJ).
                    if (0x1F3FB...0x1F3FF).contains(value) { continue }
                    if (0xE0020...0xE007F).contains(value) { continue }
                    if value == 0x20E3 || value == 0x200D { continue }
                    guard props.isEmoji, !props.isEmojiModifier else { continue }
                    // Chiffres, # et * seuls ne sont pas des émojis affichés :
                    // ils sont ajoutés en touches spéciales dans les symboles.
                    if value < 0x2000 { continue }
                    // Indicateurs régionaux : drapeaux générés à part.
                    if (0x1F1E6...0x1F1FF).contains(value) { continue }
                    var emoji = String(scalar)
                    if !props.isEmojiPresentation {
                        emoji += "\u{FE0F}" // présentation émoji, comme Apple
                    }
                    if seen.insert(emoji).inserted {
                        result.append(emoji)
                    }
                }
            }
            for emoji in extra where seen.insert(emoji).inserted {
                result.append(emoji)
            }
            return result
        }

        let smileys = collect([
            0x1F600...0x1F64F,   // visages et gestes
            0x1F910...0x1F939,   // visages, mains, personnes
            0x1F970...0x1F97A,   // visages récents
            0x1F9B0...0x1F9B9,   // cheveux, corps
            0x1F9CD...0x1F9DF,   // personnes, personnages
            0x1F9E0...0x1F9E0,   // cerveau
            0x1FAE0...0x1FAE7,   // visages récents
            0x1F440...0x1F450,   // yeux, oreille, mains
            0x1F466...0x1F487,   // personnes
            0x1F4A9...0x1F4AD,
            0x261D...0x261D, 0x270A...0x270D, 0x1F590...0x1F590, 0x1F595...0x1F596
        ], extra: ["🫶", "🫰", "🫵", "🫠", "🫡", "🫥", "🫤", "🫣", "🫢", "🫨",
                   "🧑‍🧑‍🧒", "👨‍👩‍👧", "👨‍👩‍👦", "👩‍👩‍👧", "👨‍👨‍👦", "🫂"])

        let animals = collect([
            0x1F400...0x1F43F,   // animaux
            0x1F980...0x1F9AE,   // crabe, papillon, animaux récents
            0x1FAB0...0x1FABF,   // insectes, plantes récentes
            0x1F330...0x1F343,   // plantes
            0x1F300...0x1F32F,   // météo, nature
            0x2600...0x26C5, 0x26C8...0x26C8, 0x26F0...0x26F5, 0x26F7...0x26FA,
            0x1F3D4...0x1F3D6, 0x1F9A0...0x1F9A9
        ], extra: ["🫎", "🫏", "🪿", "🪼", "🪻", "🪷", "🪺", "🪹", "🪨", "🪵"])

        let food = collect([
            0x1F345...0x1F37F,   // fruits, plats, boissons
            0x1F32D...0x1F32F,
            0x1F950...0x1F96F,   // croissant, avocat, plats récents
            0x1F942...0x1F944, 0x1F9C0...0x1F9CB, 0x1FAD0...0x1FADF,
            0x2615...0x2615
        ], extra: ["🫐", "🫒", "🫑", "🫓", "🫔", "🫕", "🫖", "🫗", "🫘", "🫙", "🫚", "🫛", "🫜"])

        let activities = collect([
            0x1F3A0...0x1F3D3,   // fêtes, sports, jeux
            0x1F3F5...0x1F3FA,
            0x26BD...0x26BE, 0x26F3...0x26F3, 0x26F8...0x26F9,
            0x1F93A...0x1F945    // sports récents
        ], extra: ["🛹", "🪀", "🪁", "🪂", "🪃", "🪅", "🪆", "🪇", "🪈"])

        let travel = collect([
            0x1F680...0x1F6FF,   // transports, lieux
            0x1F3D4...0x1F3F4,   // lieux, bâtiments, drapeaux
            0x1F5FA...0x1F5FF,   // carte, lieux
            0x2708...0x2708, 0x26F2...0x26F2, 0x26EA...0x26EA,
            0x1F6D1...0x1F6DF
        ], extra: ["🛻", "🛼", "🛝", "🛞", "🛟", "🛜", "🕌", "🕋"])

        let objects = collect([
            0x1F4A0...0x1F4FF,   // objets, bureautique
            0x1F50A...0x1F53D,   // son, outils, serrures
            0x1F97B...0x1F97F,   // vêtements récents
            0x1F9BA...0x1F9BF, 0x1F9E2...0x1F9FF,   // objets, outils récents
            0x1FA70...0x1FAFF,   // objets récents
            0x231A...0x231B, 0x2328...0x2328, 0x23CF...0x23CF, 0x23E9...0x23F3,
            0x23F8...0x23FA, 0x260E...0x260E, 0x2611...0x2611, 0x2614...0x2615,
            0x2618...0x2618, 0x261C...0x261C, 0x261E...0x261E, 0x2620...0x2623,
            0x2626...0x262A, 0x262E...0x262F, 0x2638...0x263A, 0x2640...0x2642,
            0x2648...0x2653, 0x265F...0x2668, 0x266E...0x267F, 0x2692...0x2697,
            0x2699...0x269C, 0x26A0...0x26A1, 0x26AA...0x26AB, 0x26B0...0x26B1,
            0x26BD...0x26BD, 0x26C4...0x26C4, 0x26CE...0x26CF, 0x26D0...0x26D4,
            0x26E9...0x26E9, 0x26F0...0x26F0, 0x26F4...0x26F4, 0x26F6...0x26F6,
            0x26FA...0x26FA, 0x2702...0x2702, 0x2705...0x2705, 0x2709...0x2709,
            0x270C...0x270C, 0x270F...0x270F, 0x2712...0x2712, 0x2714...0x2714,
            0x2716...0x2716, 0x271D...0x271D, 0x2721...0x2721, 0x2728...0x2728,
            0x2733...0x2734, 0x2744...0x2744, 0x2747...0x2747, 0x274C...0x274C,
            0x274E...0x274E, 0x2753...0x2755, 0x2757...0x2757, 0x2763...0x2764,
            0x2795...0x2797, 0x27A1...0x27A1, 0x27B0...0x27B0, 0x27BF...0x27BF
        ], extra: ["🪑", "🪒", "🪓", "🪔", "🪕", "🪖", "🪗", "🪘", "🪙", "🪚",
                   "🪛", "🪜", "🪝", "🪞", "🪟", "🪠", "🪡", "🪢", "🪣", "🪤",
                   "🪥", "🪦", "🪧", "🪨", "🪪", "🪫", "🪬", "🪭", "🪮", "🪯"])

        let symbols = collect([
            0x2194...0x2199, 0x21A9...0x21AA, 0x2934...0x2935,
            0x25AA...0x25FE, 0x2B05...0x2B07, 0x2B1B...0x2B1C, 0x2B50...0x2B50, 0x2B55...0x2B55,
            0x203C...0x203C, 0x2049...0x2049, 0x2122...0x2122, 0x2139...0x2139,
            0x1F170...0x1F19A, 0x1F201...0x1F251, 0x3030...0x3030, 0x303D...0x303D,
            0x3297...0x3297, 0x3299...0x3299, 0x1F004...0x1F004, 0x1F0CF...0x1F0CF,
            0x1F18E...0x1F18E, 0x1F191...0x1F19A
        ], extra: ["❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔",
                   "❣️", "💕", "💞", "💓", "💗", "💖", "💘", "💝", "💟", "🩷",
                   "🩵", "🩶", "☮️", "✝️", "☪️", "🕉️", "☸️", "✡️", "🔯", "🕎",
                   "☯️", "☦️", "🛐", "⛎", "♈", "♉", "♊", "♋", "♌", "♍",
                   "♎", "♏", "♐", "♑", "♒", "♓", "#️⃣", "*️⃣", "0️⃣", "1️⃣",
                   "2️⃣", "3️⃣", "4️⃣", "5️⃣", "6️⃣", "7️⃣", "8️⃣", "9️⃣", "🔟",
                   "🔠", "🔡", "🔢", "🔣", "🔤", "🆎", "🆑", "🆒", "🆓", "🆔",
                   "🆕", "🆖", "🆗", "🆘", "🆙", "🆚", "🈁", "🈂️", "🈷️", "🈶",
                   "🈯", "🉐", "🈹", "🈚", "🈲", "🉑", "🈸", "🈴", "🈳", "㊗️",
                   "㊙️", "🈺", "🈵", "🔴", "🟠", "🟡", "🟢", "🔵", "🟣", "🟤",
                   "⚫", "⚪", "🟥", "🟧", "🟨", "🟩", "🟦", "🟪", "🟫", "⬛",
                   "⬜", "◼️", "◻️", "◾", "◽", "▪️", "▫️", "🔶", "🔷", "🔸",
                   "🔹", "🔺", "🔻", "💠", "🔘", "🔳", "🔲"])

        let flags = flagEmojis(seen: &seen)

        return [
            EmojiCategory(id: "smileys", name: "Smileys et personnes", icon: "😀", emojis: smileys),
            EmojiCategory(id: "animals", name: "Animaux et nature", icon: "🐶", emojis: animals),
            EmojiCategory(id: "food", name: "Nourriture et boissons", icon: "🍔", emojis: food),
            EmojiCategory(id: "activities", name: "Activités", icon: "⚽", emojis: activities),
            EmojiCategory(id: "travel", name: "Voyages et lieux", icon: "🚗", emojis: travel),
            EmojiCategory(id: "objects", name: "Objets", icon: "💡", emojis: objects),
            EmojiCategory(id: "symbols", name: "Symboles", icon: "🔣", emojis: symbols),
            EmojiCategory(id: "flags", name: "Drapeaux", icon: "🏳️", emojis: flags)
        ]
    }

    /// Drapeaux de pays (codes ISO) + drapeaux spéciaux, comme Apple.
    private static func flagEmojis(seen: inout Set<String>) -> [String] {
        var result: [String] = []
        for emoji in ["🏁", "🚩", "🎌", "🏴", "🏳️", "🏳️‍🌈", "🏳️‍⚧️", "🏴‍☠️"] {
            if seen.insert(emoji).inserted { result.append(emoji) }
        }
        let codes = """
        AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ \
        CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR \
        GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO \
        JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR \
        MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO \
        RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV \
        TW TZ UA UG UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW
        """
        for code in codes.split(separator: " ") {
            var flag = ""
            for letter in code.unicodeScalars {
                guard let scalar = Unicode.Scalar(0x1F1E6 + (letter.value - 65)) else { continue }
                flag.unicodeScalars.append(scalar)
            }
            if flag.count == 1, seen.insert(flag).inserted {
                result.append(flag)
            }
        }
        return result
    }
}
