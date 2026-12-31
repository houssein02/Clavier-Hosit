import SwiftUI

struct ContentView: View {
    @State private var test = ""
    @State private var theme: KeyPadTheme = ThemeStore.load()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            List {
                Section("Activer le clavier") {
                    step(1, "Ouvre Réglages sur ton iPhone")
                    step(2, "Général, puis Clavier, puis Claviers")
                    step(3, "Ajouter un clavier, puis KeyPad")
                    step(4, "Dans une application, appuie longuement sur 🌐 et choisis KeyPad")
                }
                Section("Thème du clavier") {
                    ForEach(KeyPadTheme.allCases) { choice in
                        themeRow(choice)
                    }
                    Text("Apple sépare la mémoire de l'application et du clavier : le thème choisi ici ne peut pas arriver tout seul dans le clavier. Pour l'appliquer pour de vrai : dans KeyPad, appui long sur la virgule ⚙, choisis le thème, il s'applique tout de suite.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Ton clavier") {
                    Label("Français AZERTY, chiffres 1 à 0 en haut", systemImage: "keyboard")
                    Label("Toutes les touches blanches, fond gris clair, comme tes photos", systemImage: "circle.lefthalf.filled")
                    Label("FR / AR en petite taille dans l'espace : toucher, glisser ou appui long pour changer de langue", systemImage: "globe")
                    Label("Clavier arabe comme ta photo, touche voyelles en bas, symboles en 2 pages 123 et #+= comme en français", systemImage: "character.book.closed")
                    Label("Tous les émojis, 3 953, barre Rechercher un Emoji en haut comme Apple, 4 rangées de 8, catégories en bas, défilement horizontal", systemImage: "face.smiling")
                    Label("Appui long instantané = bulle tout de suite, sélection bleue, français et arabe, juste les autres lettres ou symboles sans la lettre elle-même, L donne juste @", systemImage: "hand.tap")
                    Label("Clavier agrandi comme ta photo, touches plus grandes, barre d'écriture entière visible", systemImage: "rectangle.expand.vertical")
                    Label("Touche agrandie au-dessus du doigt à chaque appui, comme ta vidéo", systemImage: "hand.tap.fill")
                    Label("Appui long sur la virgule ⚙ = changer le thème", systemImage: "paintpalette")
                }
                Section("Essayer ici") {
                    TextField("Écris quelque chose…", text: $test, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("Vie privée") {
                    Text("Sans internet. Rien de ce que tu écris ne sort de ton iPhone. Aucun accès complet demandé.")
                }
                Section {
                    Text("KeyPad version 1.6")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("KeyPad")
        }
    }

    private func themeRow(_ choice: KeyPadTheme) -> some View {
        let palette = choice.palette(systemDark: colorScheme == .dark)
        return Button {
            theme = choice
            ThemeStore.save(choice)
        } label: {
            HStack(spacing: 12) {
                VStack(spacing: 3) {
                    HStack(spacing: 3) {
                        ForEach(0..<4, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 3).fill(palette.key).frame(height: 13)
                        }
                    }
                    HStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3).fill(palette.special).frame(width: 22, height: 13)
                        RoundedRectangle(cornerRadius: 3).fill(palette.key).frame(height: 13)
                        RoundedRectangle(cornerRadius: 3).fill(palette.special).frame(width: 22, height: 13)
                    }
                }
                .padding(6)
                .frame(width: 86)
                .background(palette.bg, in: RoundedRectangle(cornerRadius: 8))
                Text(choice.name)
                    .foregroundStyle(.primary)
                Spacer()
                if theme == choice {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text("\(n)")
                .font(.headline)
                .frame(width: 28, height: 28)
                .background(Color.accentColor.opacity(0.18), in: Circle())
            Text(text)
        }
    }
}
