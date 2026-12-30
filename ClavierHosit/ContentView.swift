import SwiftUI

struct ContentView: View {
    @State private var test = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Activer le clavier") {
                    step(1, "Ouvre Réglages sur ton iPhone")
                    step(2, "Général, puis Clavier, puis Claviers")
                    step(3, "Ajouter un clavier, puis Clavier Hosit")
                    step(4, "Dans une application, appuie longuement sur 🌐 et choisis Clavier Hosit")
                }
                Section("Ton clavier") {
                    Label("Français AZERTY, chiffres 1 à 0 en haut", systemImage: "keyboard")
                    Label("Arabe en un bouton : عربي / FR", systemImage: "globe")
                    Label("Bouton 😊 dans le clavier pour les émojis", systemImage: "face.smiling")
                    Label("Appui long sur une touche = le symbole en petit", systemImage: "hand.tap")
                    Label("Appui long sur la virgule = thème sombre ou clair", systemImage: "moon")
                }
                Section("Essayer ici") {
                    TextField("Écris quelque chose…", text: $test, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("Vie privée") {
                    Text("Sans internet. Rien de ce que tu écris ne sort de ton iPhone. Aucun accès complet demandé.")
                }
            }
            .navigationTitle("Clavier Hosit")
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
