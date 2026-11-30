# Plan d'implémentation — D2O Engine, D2O Studio et Project Island

Références : `docs/STUDIO_MAC_FIRST_UI_UX.md` (prévaut pour l'éditeur, l'UI/UX et les plateformes) et `docs/CAHIER_DES_CHARGES.md` (moteur et Project Island). Décisions dans `docs/adr/`, vérifications exécutées dans `docs/STATUS.md`.

Règles de conduite :

- macOS ARM64 d'abord (ADR 0003). Windows est compilé et testé par la CI, sans bloquer ;
- un jalon se termine sur un résultat réel, reproductible, avec tests verts ;
- une case n'est cochée que si la vérification figure dans `docs/STATUS.md` ;
- pas d'écran factice, pas d'API vide.

## Socle moteur déjà en place

- [x] Workspace, toolchain épinglée, matrice de dépendances (ADR 0001)
- [x] VM JavaScript avec budget de temps et limite mémoire
- [x] Boucle fixe 60 Hz, rattrapage limité, Rapier une fois par tick
- [x] `engine-core` : scène JSON versionnée, UUID, validation, composants inconnus préservés, écriture atomique
- [x] Chargement de la scène principale dans le runtime, hiérarchie, désactivation héritée
- [x] `player` sans dépendance à l'éditeur, test de fumée intégré

## M0 — Spike natif

- [x] `engine-ffi` : ABI C versionnée, en-tête testé, aucun panic ne traverse
- [x] `engine-editor-api` : session pilotée par l'hôte, sans winit
- [x] Viewport `NSView` + `CAMetalLayer` dans une fenêtre SwiftUI, scène éclairée et animée
- [x] Resize ponctuel et continu, Retina
- [x] Entrées souris via AppKit : orbite, zoom
- [x] Minimisation, plein écran
- [x] 20 cycles détacher/attacher, fermeture et réouverture de projet, sans fuite
- [x] Coût par image sur le thread principal mesuré
- [x] ADR 0004
- [ ] Vérifications manuelles : rendu à l'écran, trackpad, second écran (liste dans STATUS)
- [ ] Play/Stop répété (dépend de M3)
- [ ] Empreinte mémoire ramenée vers le budget, ou budget révisé

## M1 — Shell Studio

- [ ] Réduire l'empreinte mémoire du viewport (MSAA, ombres, échelle de rendu) avant d'empiler l'interface
- [ ] Ouverture de projet hors du thread principal, avec progression
- [ ] Fenêtre Welcome : New, Open, récents ; templates Empty 3D
- [ ] Workspace : navigateur, viewport, inspecteur, tiroir bas, panneaux redimensionnables et masquables, état restauré
- [ ] Toolbar et menus natifs sur un registre de commandes unique
- [ ] Design system : tokens, composants (PropertyRow, NumericField, Vector3Field, EmptyState…)
- [ ] Thèmes clair et sombre, préférences
- [ ] Palette de commandes ⌘K
- [ ] Mode de langage Swift 6
- [ ] Gate : navigation clavier et resize sans clipping

## M2 — Édition

- [ ] Protocole FFI : commandes groupées, snapshot initial, deltas versionnés, révisions de scène
- [ ] Scene Navigator : arbre, sélection, renommage, duplication, suppression, reparentage sans cycle
- [ ] Picking et surbrillance
- [ ] Gizmos translation, rotation, échelle, local/global
- [ ] Inspector : Transform en degrés, composants, Add Component
- [ ] Undo/redo transactionnel, sauvegarde, indicateur de modification
- [ ] Import d'assets (GLB, PNG/JPEG, audio)
- [ ] Suppression de `crates/engine-editor` et de `bevy_egui`
- [ ] Gate : créer et rouvrir une scène sans perte

## M3 — Gameplay

- [ ] Composants génériques, contrôleur troisième personne, caméra de suivi
- [ ] Scripting TypeScript sur QuickJS, SDK `engine.d.ts`
- [ ] Play/Pause/Stop dans un monde isolé, 20 cycles sans fuite
- [ ] Matériaux Standard et Toon, audio, animation, UI runtime
- [ ] Gate : scène jouable, monde d'édition intact après Stop

## M4 — Island graybox

- [ ] Boucle complète jouable, sans API privée propre au jeu
- [ ] Gate : parcours du début à la fin

## M5 — Polish

- [ ] Rendu stylisé, assets, accessibilité, performance, diagnostics
- [ ] Gate : benchmarks reproductibles et tests UX

## M6 — Distribution

- [ ] Studio.app, export `.app` autonome, documentation
- [ ] Signature et notarisation si les accès Apple sont disponibles
- [ ] Gate : lancement sur un autre Mac compatible

## Campagne Windows (hors MVP)

- [ ] Smoke test du player sur une machine Windows x64 réelle
