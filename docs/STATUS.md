# État des vérifications

Ce fichier ne liste que ce qui a été réellement exécuté. Ce qui n'a pas pu l'être est dit comme tel.

Machine : MacBook Pro Apple M3 Pro, macOS 26.6.2, écran intégré Retina 120 Hz, backend Metal. Outils : rustc 1.100.1, Xcode 26.2, Swift 6.2.3. Date : 2026-11-30.

## Commandes

Depuis la racine du dépôt :

| But | Commande |
| --- | --- |
| Construire D2O Studio (debug) | `scripts/build-studio.sh` |
| Construire D2O Studio (release) | `scripts/build-studio.sh release` |
| Ouvrir Studio sur l'exemple | `"dist/D2O Studio.app/Contents/MacOS/D2OStudio" --project examples/basic-scene` |
| Auto-test de Studio | `"dist/D2O Studio.app/Contents/MacOS/D2OStudio" --project examples/basic-scene --self-test "$PWD/artifacts/studio-selftest.json"` |
| Tests Swift du pont | `scripts/build-studio.sh test` |
| Tests Rust | `cargo test --workspace` |
| Runtime seul | `cargo run -p player` |
| Test de fumée du runtime | `cargo run -p player -- --smoke-frames 240 --screenshot artifacts/player.png` |

## Exécuté sur macOS ARM64

| Vérification | Résultat |
| --- | --- |
| `cargo fmt --all --check` | OK |
| `cargo clippy --workspace --all-targets --locked -- -D warnings` | OK, aucun avertissement |
| `cargo test --workspace --locked` | 38 tests, 38 réussis |
| Tests Swift (`EngineBridgeTests`) | 7 tests, 7 réussis |
| Auto-test de Studio, release, deux passes de suite | 30 contrôles sur 30, code de sortie 0 |
| Auto-test de Studio, écran verrouillé | 28 sur 31 : fenêtre non visible, image noire, plein écran refusé. Échec attendu et signalé par le test. |
| Test de fumée de l'ancien éditeur egui | 4 contrôles sur 4 |
| Test de fumée du player sur `examples/basic-scene` et `templates/empty-3d` | 4 contrôles sur 4 |
| `cargo tree` : ni egui ni éditeur dans `player`, ni winit ni egui dans `engine-ffi` | 0 occurrence |

Tests Rust par crate : `engine-core` 14 (format de scène, validation, écriture atomique, fichier projet, chemins), `engine-runtime` 8 (boucle fixe, physique, chargement de scène, index des objets, désactivation héritée), `engine-scripting` 7 (VM, interruption, limite mémoire), `engine-editor-api` 5 (caméra orbitale), `engine-ffi` 4 (en-tête, codes d'état, arguments nuls, refus hors thread principal).

Tests Swift : version d'ABI, projet absent, dossier sans `project.json`, session sans viewport (8 objets, ticks), entrées qui déplacent la caméra, session fermée deux fois, 20 sessions ouvertes et fermées.

### Ce que couvre l'auto-test de Studio

L'application pilote sa vraie fenêtre puis quitte avec un code d'erreur si un contrôle échoue :

1. projet ouvert, viewport attaché, ticks reçus du display link ;
2. le calque de la vue est le `CAMetalLayer` dans lequel le moteur dessine, sans sous-calque ;
3. fenêtre visible à l'écran (sinon macOS ne présente rien) ;
4. accord entre la vue, le calque et le moteur sur la taille du drawable : au lancement, après quatre resizes dont la taille minimale, après un resize continu de 60 pas, après minimisation, en plein écran et à sa sortie ;
5. le moteur continue de dessiner pendant le resize continu ;
6. un glisser de souris, passé par les handlers AppKit, fait tourner la caméra de l'angle attendu (−0,720 et −0,300 rad) ; une molette zoome ;
7. l'image présentée a la taille du drawable et contient une scène éclairée (80 couleurs distinctes sur une grille de 32 × 32) ;
8. 20 cycles détacher/attacher, mémoire stable ;
9. projet fermé et rouvert 3 fois ;
10. le dessin reprend après minimisation ;
11. coût par image et cadence.

L'image produite (`artifacts/studio-viewport.png`) a été regardée : sol, cylindre, modèle GLB, cube, sphère, ombres, vus depuis la caméra déplacée par le test.

## Mesures (release)

Viewport de 2346 × 1550 px (1173 × 775 points à 2x). Ce ne sont pas encore des benchmarks au protocole du cahier des charges.

| Mesure | Valeur | Cible |
| --- | --- | --- |
| Coût de `tick` sur le thread principal, médiane, scène de 8 objets | 0,8 à 0,9 ms | — |
| Coût de `tick`, p95 (quatre passes) | 1,1 à 4,1 ms | — |
| Coût de `tick`, pire des 240 dernières images | 1,9 à 8,9 ms | 8,33 ms par image à 120 Hz |
| Cadence | 119 à 123 ticks/s sur un écran 120 Hz | — |
| Ticks quand la fenêtre est minimisée | 0 | cadence réduite si masquée |
| Empreinte mémoire (`phys_footprint`) | 680 à 830 Mio | < 300 Mo |
| `D2O Studio.app` | 76 Mio, 19,5 Mio en zip | < 100 Mo |

**Ces temps ne valent que pour une scène légère.** Avec le thread de rendu, `tick` attend le retour de l'image précédente avant d'extraire la suivante (`renderer_extract` dans `bevy_render`). Si le rendu dépasse l'intervalle d'affichage, le thread principal attend d'autant. La scène de 1000 cubes (`benchmarks/cubes-1000`) existe mais n'a pas pu être mesurée fenêtre visible : l'écran s'est verrouillé avant. La question du thread UI n'est donc pas close.

Mémoire sur 120 cycles détacher/attacher, relevée tous les 20 cycles : 812, 811, 805, 809, 805, 825 Mio. Pas de tendance. Les relevés bougent d'environ 20 Mio d'une seconde à l'autre, d'où un seuil de contrôle à 5 %.

## Non exécuté

- **Aspect à l'écran.** L'auto-test vérifie l'image que le moteur présente et la géométrie du calque, pas ce que l'œil voit dans la fenêtre. Les captures d'écran système ne sont pas disponibles dans cet environnement.
- **Trackpad** (pincement, défilement à deux doigts) : le code existe, aucun événement réel n'a été envoyé. La molette est testée par un événement synthétique.
- **Changement d'écran** et écran externe : non testés, un seul écran disponible.
- **Fermeture de la fenêtre puis réouverture** par l'utilisateur : remplacée par la fermeture et la réouverture du projet.
- **Play/Stop répété** : n'existe pas encore (M3).
- **Fluidité ressentie du resize en direct** à la souris : seul un resize programmatique image par image est testé.
- **Scène de 1000 cubes** : projet généré, aucune mesure valable (écran verrouillé pendant le passage).
- **Lancement normal par `open` ou double-clic** : tenté écran verrouillé, sans résultat. Au lancement en ligne de commande, la fenêtre s'ouvre derrière les autres applications et n'est dessinée qu'une fois amenée au premier plan ; l'auto-test le fait lui-même. Le comportement d'un lancement normal reste à constater.
- **Contrôle du focus clavier** (ajouté après les passes à 30 sur 30) : passé une fois, écran verrouillé. Le total de l'auto-test est maintenant de 31 contrôles ; une passe complète à 31 sur 31 n'a pas encore eu lieu.
- **Windows** : aucune exécution locale. La CI du commit `7d71d9a` a réussi en entier sur Windows x64 (format, clippy, tests, build release). Rien de ce qui a suivi ce commit n'a tourné en CI.
- **CI macOS** : le job du commit `7d71d9a` a échoué sur le test de limite mémoire de la VM. Sur ce runner, QuickJS signale le dépassement par un `null` nu au lieu d'une erreur « out of memory ». Le cas est maintenant reconnu ; le correctif n'a pas encore tourné en CI. La nouvelle étape « Studio bridge tests », qui crée un périphérique GPU sur le runner, n'a jamais tourné.

### À vérifier à la main

1. Lancer Studio sur `examples/basic-scene`. La scène apparaît nette, sans bandes noires ni image étirée.
2. Glisser dans le viewport : la caméra tourne. Clic droit glissé : elle se déplace. Molette, défilement à deux doigts et pincement : elle zoome.
3. Redimensionner la fenêtre à la souris et déplacer le séparateur du panneau : pas de scintillement ni d'image déformée.
4. Masquer et afficher le panneau Diagnostics avec le bouton de la barre d'outils.
5. Déplacer la fenêtre sur un autre écran, si disponible.
6. Passer en plein écran, minimiser, restaurer.

## Anomalies et limites connues

- **Empreinte mémoire deux à trois fois au-dessus du budget.** Mesurée fenêtre visible avec un drawable Retina. Fenêtre masquée, donc sans rendu, elle était d'environ 200 Mio. L'écart vient donc du rendu ; les pistes sont le MSAA 4x par défaut, les cartes d'ombre en cascade et la résolution native. Rien n'est encore démontré. Première tâche de M1.
- **Ouverture de projet bloquante.** Créer une session initialise le rendu sur le thread principal. Des images de 2,1 à 2,7 s ont été relevées autour des ouvertures. Non conforme à « pas de travail lourd sur le thread UI ». À déplacer hors du thread principal en M1.
- **Pic au démarrage.** Des images de 100 à 500 ms dans les premières secondes, probablement la compilation des pipelines.
- **Une fenêtre entièrement masquée n'est pas dessinée**, et une capture demandée à ce moment-là est noire. C'est ce qui a rendu noires les premières captures du spike.
- **Le contrôle p95 de l'auto-test est proche de son seuil** (4,11 ms mesurés une fois pour 4,17 ms). Il peut échouer sur une machine chargée.
- **La physique tourne dans le viewport d'édition** (ADR 0004).
- **Ordre des racines dans l'ancien éditeur egui** : il ne suit pas l'ordre du fichier. Non corrigé, l'éditeur egui est gelé.
- **Insérer un composant `Camera` neuf sur une caméra existante casse le rendu bevy_egui** (écran noir). Le chargeur de scène modifie désormais le composant en place.
- La VM de scripts n'est reliée à aucun objet avant M3. Elle n'est pas un bac à sable de sécurité.
- Les modèles manquants n'ont pas encore de placeholder magenta.
- Une image de 3,8 à 4,2 s vue aux deux tout premiers lancements du player n'a pas été reproduite depuis.

## Prochaine tâche

M1, en commençant par la mémoire du viewport et l'ouverture de projet hors du thread principal, avant toute interface.
