# KeyPad

Clavier iPhone français AZERTY et arabe, version 1.5 :

- Toutes les touches blanches, fond gris clair, comme les photos de
  Hosit, pas de touches gris foncé (thème « Apple (automatique) »
  par défaut, toujours blanc même en mode sombre du téléphone)
- Clavier agrandi exactement comme la photo de Hosit, mesurée
  (1290x2796, @3x) : rangée chiffres 37 pt, rangées lettres
  46 pt, clavier 296 pt, barre Message entière au-dessus.
  Ici 290 pt, chiffres 42 pt, autres rangées 51 pt, lettres
  23 pt (en 1.4 : 248 pt, rangées 43 pt, trop petit selon
  Hosit). Barre Message toujours entière visible. Toutes les
  pages ont leur rangée du bas complète, touche ABC / أبج dans
  les pages 123 et #+= pour revenir direct aux lettres
- Touche agrandie au-dessus du doigt à chaque appui, comme la
  vidéo de Hosit (e, c, g, h, k en grand), français, arabe,
  chiffres et symboles : aperçu 64x82 pt, lettre 40 pt,
  bordure et ombre, centré sur la touche, gardé 0,18 s après
  le relâchement. En 1.4 il était blanc sur blanc et ne
  durait que le toucher : invisible en frappe rapide, masqué
  après 0,20 s par la bulle d'appui long. Appui long rapide
  (bulle après 0,20 s), la bulle remplace l'aperçu
- Rangée chiffres 1 à 0 en haut, symboles en petit sur les touches,
  majuscule, effacer, 123, virgule, point, retour
- Page 123 exactement comme la photo Apple de Hosit : chiffres /
  - / : ; ( ) € & @ " / #+= . , ? ! ' effacer, / ⚙ en bas,
  retour bleu. Page #+= exactement comme sa photo : chiffres /
  [ ] { } # % ^ * + = / _ \ | ~ < > $ £ ¥ • / 123 . , ? ! '
  effacer, symboles en petit (‰ † ± ≠ €…), retour bleu
- Appui long sur une touche = bulle au-dessus avec plus de lettres,
  sélection bleue, glisser pour choisir, relâcher pour écrire,
  comme la photo de Hosit. Français (accents é è ê à ù ç…) et
  arabe (formes hamza, lettre avec harakat). Le symbole en petit
  est aussi dans la bulle. Appui long sur la virgule : bulle
  , ; : ⚙, ⚙ ouvre les thèmes
- FR / AR en petite taille en bas à gauche de l'espace, comme les
  photos : toucher le petit FR/AR, glisser sur l'espace ou appui
  long sur l'espace pour changer de langue
- Clavier arabe exactement comme la photo de Hosit : chiffres 1 à 0,
  ض ص ث ق ف غ ع ه خ ح ج / ش س ي ب ل ا ت ن م ك ة /
  ء ظ ط ذ د ز ر و ى + effacer large, symboles en petit comme la
  photo, touche voyelles (harakat) en bas. Symboles arabes en
  2 pages comme en français (1.5) : 123 = chiffres ١ à ٠ /
  - / : ؛ ( ) € & @ " / #+= . ، ؟ ! ' effacer ; #+= = chiffres
  ١ à ٠ / [ ] { } # ٪ ^ * + = / _ \ | ~ < > $ £ ¥ • /
  123 . ، ؟ ! ' effacer, retour bleu, أبج pour revenir aux
  lettres. Harakat toujours par la touche voyelles et l'appui
  long sur les lettres
- Tous les émojis complets, liste officielle Unicode Emoji 17.0 :
  3 953 émojis accessibles (3 944 séquences fully-qualified + 9
  composants), familles, métiers, séquences ZWJ, drapeaux,
  symboles, sans rien oublier. Grille de 1 923 émojis de base
  plus grands, taille Apple (38 pt), 4 rangées, défilement
  horizontal au doigt corrigé en 1.4 (grille UIKit, en 1.3 les
  émojis ne défilaient pas du tout), catégories en
  bas (récents, smileys et personnes, animaux et nature,
  nourriture et boissons, activités, voyages et lieux, objets,
  symboles, drapeaux), émojis récents gardés. Appui long sur un
  émoji = bulle des 2 030 variantes de teinte de peau, sélection
  bleue, y compris les couples à teintes mixtes en grille.
  Emoji 18.0 est officiel mais pas encore dessiné par Apple sur
  l'iPhone de Hosit (iOS 27.3.1) : le catalogue s'arrête à la
  dernière version réellement affichée par son iPhone
- Thème du clavier, plusieurs choix : Apple automatique, Apple clair,
  Apple sombre, vert émeraude et doré, bleu, rose, violet, noir et doré.
  Choix dans l'application (aperçu) et dans le clavier
  (appui long sur la virgule, puis ⚙). Sans accès complet,
  l'application et le clavier ont chacun leur mémoire : appliquer
  le thème dans le clavier pour le voir tout de suite.
- Application + extension clavier, iOS 16+, SwiftUI
- Bundle ID : `com.hosit.clavier`, extension `com.hosit.clavier.keyboard`
- Sans internet, aucun envoi de données, pas d'accès complet demandé
  (`RequestsOpenAccess = false`)
- IPA non signé fabriqué par GitHub Actions (workflow Build IPA),
  à signer avec Signulous comme Athan Pro

## Activer sur l'iPhone

Réglages → Général → Clavier → Claviers → Ajouter un clavier →
KeyPad. Ensuite, appui long sur 🌐 pour le choisir.
