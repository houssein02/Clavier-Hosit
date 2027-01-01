#!/usr/bin/env python3
"""Contrôles KeyPad 1.8 : recherche émojis fluide, lettre appui long instantanée."""
import pathlib, re, sys
root = pathlib.Path(__file__).parent.parent
def read(p): return (root / p).read_text()
view = read("ClavierExtension/KeyboardView.swift")
ctrl = read("ClavierExtension/KeyboardViewController.swift")
theme = read("SharedTheme.swift")
pbx = read("ClavierHosit.xcodeproj/project.pbxproj")
emoji = read("ClavierExtension/EmojiData.swift")
workflow = read(".github/workflows/build-ipa.yml")
content = read("ClavierHosit/ContentView.swift")
checks = []
def check(name, ok): checks.append((name, bool(ok)))

check("version 1.8 build 9", pbx.count("MARKETING_VERSION = 1.8;") == 4
      and pbx.count("CURRENT_PROJECT_VERSION = 9;") == 4
      and '= "1.8"' in workflow and '= "9"' in workflow
      and "KeyPad version 1.8" in content)
check("zoom aperçu réduit 50x64 lettre 30",
      "let width: CGFloat = 50" in view and "let height: CGFloat = 64" in view
      and "preview.label.count > 2 ? 18 : 30" in view)
check("zoom touche 1,02", "isPressed && !noZoom(key) ? 1.02 : 1" in view)
check("pas zoom shift 123 suppression entrer",
      "case .shift, .numbers, .symbols, .letters, .delete, .returnKey:" in view
      and "if !noZoom(key)" in view)
check("insertion dès l'appui", "downInsertedKeyID = id" in view
      and "replaceInsertedWithPopupOption" in ctrl)
check("appui long rapide 0,09 / émoji 0,08",
      "+ 0.09" in view and "minimumPressDuration = 0.08" in view)
check("thème Apple automatique système",
      "systemDark ? Self.appleDarkPalette : Self.appleLightPalette" in theme
      and "traitCollectionDidChange" in ctrl)
# 4 lignes de 8 : cellule 45, espacement 3, marges 2+2, hauteur page 196
check("émojis 4 lignes de 8", 4 * 45 + 3 * 3 + 4 <= 196
      and "height: 45" in view and "(collection.bounds.width - 8 - 7 * 3) / 8" in view
      and "Rechercher un Emoji" in view and "emojiCategoryBar" in view)
check("AZERTY + chiffres haut", '"a", "z", "e", "r", "t", "y", "u", "i", "o", "p"' in view
      and '"1", "2", "3", "4", "5", "6", "7", "8", "9", "0"' in view)
check("arabe + FR/AR espace", "arabicRows" in view and '"AR" : "FR"' in view)
check("L juste @ sans la lettre", 'case "l": return ["l"]' in view
      and 'letter("l", "@")' not in view and '"€", "&", "@"' in view
      and "$0 != base" in view)
check("symboles Apple 123 et #+=", "numberRows" in view and "symbolRows" in view)

def code_only(src):
    """Retire chaînes et commentaires, garde le code des interpolations."""
    out, i, n = [], 0, len(src)
    while i < n:
        if src.startswith("//", i):
            j = src.find("\n", i); i = n if j < 0 else j
        elif src.startswith('"""', i):
            j = src.find('"""', i + 3); i = n if j < 0 else j + 3; out.append('""')
        elif src[i] == '"':
            i += 1
            while i < n and src[i] != '"':
                if src.startswith("\\(", i):  # interpolation : code réel
                    depth, i = 1, i + 2
                    while i < n and depth:
                        if src[i] == "(": depth += 1
                        elif src[i] == ")": depth -= 1
                        if depth: out.append(src[i])
                        i += 1
                elif src[i] == "\\":
                    i += 2
                else:
                    i += 1
            i += 1; out.append('""')
        else:
            out.append(src[i]); i += 1
    return "".join(out)

for f in ["ClavierExtension/KeyboardView.swift",
          "ClavierExtension/KeyboardViewController.swift",
          "ClavierExtension/EmojiData.swift", "SharedTheme.swift",
          "ClavierHosit/ContentView.swift", "ClavierHosit/ClavierHositApp.swift"]:
    s = code_only(read(f))
    check(f"accolades équilibrées {f}", s.count("{") == s.count("}")
          and s.count("(") == s.count(")") and s.count("[") == s.count("]"))

check("recherche émojis index en cache, pas recalcul par lettre",
      "private static let searchIndex" in emoji
      and "searchCache[folded] = results" in emoji
      and "warmSearchIndex" in emoji and "warmSearchIndex()" in view
      and emoji.count("unicodeScalars") <= 3)
check("recherche tient dans 387 pt",
      40 + 96 + 3 * 46 + 46 + 5 * 7 + 12 <= 387
      and 'rowID: "sbottom", height: 46' in view)
check("lettre appui long instantanée et gardée bulle ouverte",
      "if let preview = model.keyPreview {" in view
      and "model.popup == nil" not in view
      and ".transition(.identity)" in view
      and "anchor.y - 72" in view
      and "if isEmoji {" in ctrl)

failed = [n for n, ok in checks if not ok]
for n, ok in checks: print(("OK  " if ok else "ÉCHEC ") + n)
print(f"{len(checks)-len(failed)}/{len(checks)} contrôles OK")
sys.exit(1 if failed else 0)

