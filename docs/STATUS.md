# État des vérifications

Ce fichier ne liste que ce qui a été réellement exécuté. Ce qui n'a pas pu l'être est dit comme tel.

## Jalon M0 — 2026-11-30

Machine : MacBook Pro Apple M3 Pro, macOS (Darwin 25.6.0), backend Metal. Toolchain : rustc 1.100.1.

### Exécuté sur macOS ARM64

| Vérification | Commande | Résultat |
| --- | --- | --- |
| Format | `cargo fmt --all --check` | OK |
| Lints | `cargo clippy --workspace --all-targets --locked -- -D warnings` | OK, aucun avertissement |
| Tests | `cargo test --workspace --locked` | 12 tests, 12 réussis |
| Player sans éditeur | `cargo tree -p player --locked --edges normal` filtré sur `egui` et `engine-editor` | 0 occurrence |
| Build release | `cargo build --release --locked -p engine-editor -p player` | OK, 5 min 02 s à froid |
| Smoke player (debug et release) | `player --smoke-frames 240 --screenshot …` | 5 contrôles sur 5, code de sortie 0 |
| Smoke éditeur (debug et release) | `engine-editor --smoke-frames 240 --screenshot …` | 5 contrôles sur 5, code de sortie 0 |

Détail des 12 tests :

- `engine-scripting` (7) : expression évaluée, fonction globale appelée, messages `log()` collectés, exception remontée avec son message, boucle infinie interrompue au budget et VM réutilisable ensuite, interruption impossible à avaler avec `try/catch`, limite mémoire de 4 MiB respectée et VM réutilisable ensuite.
- `engine-runtime` (5) : un body dynamique tombe de la distance attendue en chute libre sur les ticks comptés (un double pas de physique échouerait) puis se pose à y = 0,5 m sur le sol, un tick fixe par image à 60 Hz, une image d'une seconde ne lance pas plus de 4 ticks et compte un dépassement, lecture des options de lancement, rejet des options invalides.

Les 5 contrôles du smoke test, faits par l'application elle-même avant de quitter :

1. le cube est tombé et repose au sol (y = 0,500) ;
2. le modèle GLB est chargé avec ses dépendances ;
3. la fonction JS `spin` pilote la rotation du modèle, sans erreur ;
4. le script `while (true) {}` est interrompu (10,0 ms mesurées pour un budget de 10 ms) ;
5. la simulation fixe a tourné.

Les captures produites par Bevy (debug et release) ont été regardées : sol, cube, modèle GLB et ombres visibles dans les deux binaires, panneau egui lisible dans l'éditeur.

### Lancer et essayer à la main

Depuis la racine du dépôt :

- éditeur : `cargo run -p engine-editor`
- player : `cargo run -p player`
- test de fumée : `cargo run -p player -- --smoke-frames 240 --screenshot artifacts/player.png`

Scénario manuel dans l'éditeur :

1. Le cube orange tombe et se pose sur le sol. « Cube height » affiche 0.50 m.
2. Le modèle GLB bleu tourne sur lui-même. « Script » affiche l'angle renvoyé par `spin()`.
3. Cliquer « Drop cube again » : le cube repart de 4 m et retombe.
4. Cliquer « Run infinite-loop script » : la ligne « Runaway script » affiche une interruption après 10 ms, l'éditeur reste fluide.
5. Modifier le coefficient dans `examples/m0-spike/scripts/spike.js` et relancer : la vitesse de rotation change, sans recompiler de Rust.

Les étapes 3 et 5 n'ont pas été jouées dans cette session.

### Graphe de dépendances

`cargo tree -d` sur le workspace réel, pour `aarch64-apple-darwin` et `x86_64-pc-windows-msvc` : aucun doublon de glam, winit, nalgebra, egui, wgpu, rapier, parry ni d'une crate `bevy_*`. C'est une résolution de graphe, pas une compilation Windows.

### Mesures relevées (indicatives)

Ce ne sont pas des benchmarks. Le protocole du cahier des charges (1080p, VSync coupée, échauffement, trois répétitions) n'est pas encore en place.

| Mesure | Valeur | Budget du cahier des charges |
| --- | --- | --- |
| `player` release | 55,4 MiB, 19,7 MiB en zip | runtime vide compressé ≤ 30 MiB |
| `engine-editor` release | 59,6 MiB, 21,7 MiB en zip | éditeur compressé ≤ 100 MiB |
| RSS max du player, scène du spike | 290 MiB | — |
| RSS max de l'éditeur, scène du spike | 272 MiB | scène vide ≤ 300 MiB |
| FPS affichés dans l'éditeur (debug, VSync active) | 124 | — |

### Non exécuté

- **Windows x64 : rien n'a été compilé ni lancé.** Aucune machine Windows n'est accessible depuis cet environnement. Restent à vérifier : compilation de QuickJS avec MSVC, rendu DX12, smoke tests.
- **CI : le workflow `.github/workflows/ci.yml` est écrit mais n'a jamais tourné.** Il se lancera au premier push sur le dépôt distant. Les noms des runners (`macos-15`, `windows-2025`) sont à confirmer à ce moment-là.
- macOS Intel : non testé, non prévu à ce stade.
- Clics dans le panneau egui : le panneau est rendu et vérifié sur capture, mais les deux boutons n'ont pas été cliqués par un test. Les actions qu'ils déclenchent sont couvertes autrement : le script en boucle infinie par le smoke test, la remise à zéro du cube ne l'est pas.

### Anomalies et limites connues

- **Image très longue au démarrage, non reproduite.** Une image de 3,8 à 4,2 s a été mesurée lors des deux premiers lancements du player (debug puis release). Les quatre lancements suivants, dont deux après recompilation du binaire release, plafonnent à 120–180 ms. L'hypothèse est un cache de pipelines Metal vide au tout premier lancement ; elle n'est pas démontrée. À mesurer à froid et à chaud avec le protocole de benchmark. La simulation ne rattrape pas ce temps, comme prévu (dépassement compté et journalisé).
- La mémoire résidente du spike est déjà proche du budget de 300 MiB de l'éditeur. À suivre dès M1 avec une vraie scène vide.
- La scène du spike est codée en dur dans `engine_runtime::spike`. C'est assumé pour M0 et supprimé à M1.
- Le script du spike est du JavaScript lu directement sur disque. Il n'y a ni TypeScript, ni SDK, ni liaison avec les objets de la scène avant M2.
- La VM n'est pas un bac à sable de sécurité. Les limites protègent d'un script bogué, pas d'un script hostile.
- Avertissement de bevy_egui sur Metal : « Bindless textures are not yet supported ». Sans effet visible.
- Aucun gizmo de transformation tiers n'existe pour Bevy 0.20 (voir ADR 0001).

### Blocages pour clore M0

1. Lancer la CI sur le dépôt distant pour obtenir une première compilation et les tests sur Windows x64.
2. Lancer les deux smoke tests sur une machine Windows réelle : la CI n'a pas de GPU garanti.

### Prochaine tâche

M1, en commençant par `engine-core` : schéma de scène JSON versionné, UUID, validation, puis chargement de la scène dans le runtime à la place du module `spike`.
