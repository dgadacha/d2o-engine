# État des vérifications

Ce fichier ne liste que ce qui a été réellement exécuté. Ce qui n'a pas pu l'être est dit comme tel.

Machine : MacBook Pro Apple M3 Pro, macOS 26.6.2, écran intégré Retina 120 Hz, backend Metal. Outils : rustc 1.100.1, Xcode 26.2, Swift 6.2.3. Date : 2026-11-30.

## Commandes

Depuis la racine du dépôt :

| But | Commande |
| --- | --- |
| Construire D2O Studio (debug) | `scripts/build-studio.sh` |
| Construire D2O Studio (release) | `scripts/build-studio.sh release` |
| Lancer Studio | `open "dist/D2O Studio.app"` |
| Ouvrir Studio sur l'exemple | `"dist/D2O Studio.app/Contents/MacOS/D2OStudio" --project examples/basic-scene` |
| Auto-test de Studio | `"dist/D2O Studio.app/Contents/MacOS/D2OStudio" --project examples/basic-scene --self-test "$PWD/artifacts/studio-selftest.json"` |
| Tests Swift | `scripts/build-studio.sh test` |
| Tests Rust | `cargo test --workspace` |
| Mémoire de Studio par catégorie | `scripts/measure-memory.sh [projet]` |
| Runtime seul | `cargo run -p player` |
| Test de fumée du runtime | `cargo run -p player -- --smoke-frames 240 --screenshot artifacts/player.png` |

## Exécuté sur macOS ARM64

| Vérification | Résultat |
| --- | --- |
| `cargo fmt --all --check` | OK |
| `cargo clippy --workspace --all-targets -- -D warnings` | OK, aucun avertissement |
| `cargo test --workspace` | 38 tests, 38 réussis |
| Tests Swift (`EngineBridgeTests` 8, `StudioKitTests` 26) | 34 tests, 34 réussis |
| Auto-test de Studio, release, `examples/basic-scene`, écran déverrouillé | 56 contrôles sur 56 |
| Auto-test après l'ajout de trois contrôles (59 au total), écran verrouillé | 55 sur 59 : les trois nouveaux passent ; les quatre échecs dépendent de l'écran (fenêtre visible, image, application active, plein écran). **Une passe à 59 sur 59 reste à faire, écran déverrouillé.** |
| Test de fumée du player sur `examples/basic-scene` | 4 contrôles sur 4 |
| Auto-test lancé par `open` (LaunchServices, comme un double-clic) | 54 sur 54 (avant l'ajout des cinq derniers contrôles) |
| Auto-test sur `benchmarks/cubes-1000` (avant le shell) | 31 sur 31 |
| CI du commit `e01cfc5` | macOS ARM64 et Windows x64 : succès |

Tests Rust par crate : `engine-core` 14, `engine-runtime` 8, `engine-scripting` 7, `engine-editor-api` 5, `engine-ffi` 4.

Tests Swift de `StudioKit` : contraste des tokens (WCAG AA en clair et en sombre), registre de commandes, recherche floue, création de projet (copie du template, jamais d'écrasement, noms invalides, dossier parent absent), manifeste illisible, récents (ordre, doublons, limite, disque absent), réglages et mises en page endommagés, modèle de scène (arbre, filtre, composants inconnus), angles d'Euler, présentation des composants.

### Ce que couvre l'auto-test de Studio

L'application pilote ses vraies fenêtres par les mêmes commandes que l'utilisateur, puis quitte avec un code d'erreur si un contrôle échoue. Il utilise ses propres réglages (`com.deedoolabs.d2o.studio.selftest`) et ne touche pas aux récents de l'utilisateur.

Viewport (M0) : calque Metal, géométrie après chaque resize, resize continu, souris et molette, image présentée, 20 cycles détacher/attacher, minimisation, plein écran, coût par image.

Shell (M1) :

1. Studio est l'application active ;
2. le navigateur liste les objets que le moteur annonce, à la même révision de scène ;
3. sélectionner un objet alimente l'inspecteur ; la fenêtre porte le nom du projet et de la scène ;
4. à 1024 × 640, chaque panneau garde sa taille minimale, sans chevauchement, et le viewport reste au moins à 320 × 240 ;
5. chaque panneau se masque et revient à sa taille par sa commande, dont le titre passe de « Hide » à « Show » ;
6. masquer des panneaux ne recrée jamais la surface du viewport ;
7. chaque commande du registre a un élément de menu et inversement ; aucun raccourci en double ; l'activation du menu suit la commande ;
8. la palette trouve et exécute une commande, sélectionne un objet de la scène, n'affiche rien pour une recherche absurde ;
9. apparence sombre, claire, système ;
10. Tab sort du viewport (filtre, liste des objets) et y revient ;
11. fermer le projet affiche Welcome avec le projet en tête des récents ; la mise en page (panneau masqué, largeur) est restaurée à la réouverture ;
12. New Project ouvre sa feuille, Settings ouvre sa fenêtre ;
13. un dossier sans `project.json` est refusé avec un message, le projet ouvert reste ouvert ;
14. un projet est créé depuis le template embarqué et s'ouvre ; recréer au même endroit est refusé ;
15. un récent dont le dossier a disparu reste listé, marqué indisponible ;
16. un projet dont la scène est refusée par le moteur, ouvert alors qu'un autre est ouvert : message, retour à Welcome, jamais zéro fenêtre ;
17. fermer la fenêtre du projet comme l'utilisateur (`performClose`) ferme le projet et affiche Welcome ;
18. créer un projet avec la feuille New Project ouverte ferme la feuille et Welcome.

Images produites dans `artifacts/` et regardées : viewport (scène éclairée avec ombres), workspace en sombre et en clair, Welcome avec l'icône, feuille New Project, Settings, palette.

## Mesures (release)

| Mesure | Valeur | Cible |
| --- | --- | --- |
| Coût de `tick` sur le thread principal, médiane | 0,8 à 0,9 ms | — |
| Coût de `tick`, p95 (trois passes) | 1,2 à 2,0 ms | moitié d'une image : 4,2 ms |
| Coût de `tick`, pire des 240 dernières images | 2,0 à 4,1 ms | 8,33 ms à 120 Hz |
| Cadence | 119 à 123 ticks/s sur un écran 120 Hz | — |
| Ticks quand la fenêtre est minimisée | 0 | cadence réduite si masquée |
| Ouverture d'un projet (création de la session) | 38 à 52 ms | — |
| Première image après l'attache du viewport | 118 à 135 ms | — |
| Fermeture d'un projet | 11 à 24 ms | — |
| Empreinte mémoire, Studio ouvert sur l'exemple | 343 à 349 Mo | < 300 Mo |
| Empreinte mémoire, 1000 cubes | 342 Mo | — |
| `D2O Studio.app` | 77 Mio | < 100 Mo |

**Thread principal.** `tick` attendait le thread de rendu, qui attendait lui-même l'écran : p95 autour de 7 ms. Le viewport passe en présentation sans synchronisation verticale (`PresentMode::AutoNoVsync`). La cadence reste celle du display link qui appelle `tick`. Le p95 est descendu à 1,2–2,0 ms.

**Mémoire.** Mesurée avec `footprint` sur un lancement normal, fenêtre visible. Avant réglage : 391 à 400 Mo, dont 270 Mo de mémoire graphique.

| Essai | Empreinte |
| --- | --- |
| Réglages par défaut de Bevy | 391 à 400 Mo |
| Cartes d'ombre à 1024 au lieu de 2048 | 335 à 338 Mo |
| Cartes d'ombre à 512 | 326 Mo |
| Cartes d'ombre à 4096 | 687 Mo |
| MSAA désactivé | 404 Mo : non concluant |
| Rendu au quart de la résolution | 392 Mo : non concluant |
| Rendu au quart et ombres à 512 | 397 Mo, alors que les ombres à 512 seules donnent 326 Mo |
| Carte d'ombre des lumières ponctuelles à 256 | 679 Mo, inexpliqué |

Retenu : ombres à 1024 dans le viewport d'édition, le player garde 2048. Seul l'effet de la taille des ombres est reproductible (mesuré deux fois). Les essais sur le MSAA et l'échelle de rendu ne prouvent rien : je n'ai pas vérifié que ces réglages étaient bien appliqués, et deux résultats se contredisent. Il reste environ 195 Mo de mémoire graphique dont l'origine n'est pas identifiée, et 105 Mo de tas. Le budget de 300 Mo n'est pas atteint.

Les 680 à 830 Mio relevés pendant M0 venaient de l'auto-test lui-même (captures, plein écran, sessions recréées). Il mesure encore 560 à 740 Mio pendant son déroulement ; ce n'est pas l'usage normal.

## Non exécuté

- **Clics réels dans l'interface.** L'auto-test passe par les commandes et les modèles. Personne n'a cliqué sur un bouton de la barre d'outils, un élément de menu, une ligne des récents ou le bouton Create. Les raccourcis clavier ne sont pas frappés : seule leur présence et leur unicité dans les menus sont vérifiées.
- **VoiceOver, Full Keyboard Access, Increase Contrast, Reduce Motion** : libellés et réglages écrits, aucun essai.
- **Trackpad** (pincement, défilement à deux doigts) : code présent, aucun événement réel.
- **Second écran** et changement d'écran.
- **Déplacement des séparateurs à la souris** : les positions sont posées par le test, pas glissées.
- **Barre d'outils** : sur les images des fenêtres, ses boutons apparaissent comme des pastilles blanches (le matériau du système n'est pas rendu hors écran). Leurs icônes et leur position n'ont pas été vues.
- **Déchirement de l'image** : la présentation sans synchronisation verticale n'est validée que par des chiffres.
- **Aspect du viewport à côté des panneaux** : les images des fenêtres ne contiennent pas le rendu Metal ; il est vérifié à part.
- **Play/Stop** : n'existe pas encore (M3).
- **Windows** : aucune exécution locale ; seule la CI compile et teste le socle Rust.
- **CI de ce jalon** : rien de M1 n'a encore tourné en CI.

### À vérifier à la main

1. `open "dist/D2O Studio.app"` : Welcome apparaît avec l'icône. Créer un projet avec New Project…, puis le rouvrir depuis les récents par double-clic.
2. Regarder la barre d'outils : trois boutons aux icônes lisibles. Cliquer chacun, puis chaque élément des menus File et View.
3. ⌘K, taper quelques lettres, flèches haut et bas, Entrée, Échap.
4. ⌘0, ⌥⌘0, ⇧⌘Y, ⇧⌘N, ⌘O, ⇧⌘W, ⌘,.
5. Glisser les séparateurs jusqu'à leurs butées ; réduire la fenêtre au minimum.
6. Glisser dans le viewport, clic droit glissé, molette, pincement. Regarder s'il y a du déchirement pendant l'orbite, le resize et en plein écran.
7. VoiceOver sur le navigateur et l'inspecteur ; Full Keyboard Access avec Tab.
8. Apparence claire et sombre depuis Settings.
9. Déplacer la fenêtre sur un autre écran, si disponible.

## Anomalies et limites connues

- **Mémoire au-dessus du budget** : 343 à 349 Mo pour 300 Mo. Voir les mesures.
- **Première image de 120 à 135 ms** à l'ouverture d'un projet, sur le thread principal (création de la surface et des pipelines). Quelques images de 30 à 65 ms environ deux secondes après, quand le modèle GLB arrive.
- **L'auto-test exige que Studio reste l'application active.** Si une autre application prend le focus, la palette et la capture échouent ; le test le signale par son premier contrôle du shell.
- **Navigateur et inspecteur en lecture seule.** Ils affichent le document de scène du moteur. Renommer, déplacer, modifier une valeur arrivent avec le protocole de commandes (M2).
- **Menus Object, Scene et Run absents**, bouton Play et Export absents : aucune commande réelle à y mettre avant M2 et M3.
- **Panneau du bas** : Diagnostics seulement. Assets et Console arrivent avec l'import (M2) et la capture des logs.
- **Palette** : catégories Actions et Objects. Assets arrive avec l'import.
- **Composants du design system non écrits** : NumericField, Vector3Field éditable, AssetPicker, AssetThumbnail. Ils arrivent avec l'édition, quand ils auront une action.
- **Textes non localisables** : les titres des commandes, des menus et des panneaux sont des chaînes en dur, en anglais. Le document demande des chaînes localisables.
- **Templates** : Empty 3D seulement. Third Person et Project Island arrivent avec le gameplay.
- **Une fenêtre entièrement masquée n'est pas dessinée**, et une capture demandée à ce moment-là est noire.
- **La physique tourne dans le viewport d'édition** jusqu'à Play/Stop (ADR 0004).
- L'ancien éditeur egui est gelé et sera supprimé à la fin de M2.
- La VM de scripts n'est reliée à aucun objet avant M3. Elle n'est pas un bac à sable de sécurité.
- Les modèles manquants n'ont pas encore de placeholder magenta.

## Prochaine tâche

Vérifications manuelles de M1, puis M2 : protocole de commandes entre Studio et le moteur, pour rendre le navigateur et l'inspecteur éditables.
