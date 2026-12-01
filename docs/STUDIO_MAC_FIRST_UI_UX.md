# D2O Studio — Mac-first UI/UX & architecture native

> Spécification normative pour Claude Code — complément à `MVP_Moteur_3D_Project_Island.md`.
> Vision : si Apple avait conçu un moteur de jeu indépendant.

## 1. Priorité et périmètre

Ce document prévaut sur le cahier des charges initial pour le nom, l'éditeur, l'intégration native, la roadmap des plateformes et les critères UI/UX. Les exigences gameplay de Project Island et les systèmes génériques du moteur restent applicables.

- Marque : D2O Engine ; éditeur : D2O Studio ; runtime : D2O Runtime ; studio : Deedoo Labs.
- Slogan : Designed for Mac. Built for games.
- MVP : éditeur et export de jeux macOS ARM64, Apple Silicon natif. Windows est une cible future du runtime, puis de l'éditeur, pas un critère bloquant du MVP Mac.
- 3D stylisée uniquement ; interfaces de jeu 2D incluses. Pas de moteur 2D complet au MVP.
- Interface anglaise au lancement, chaînes localisables, fonctionnement hors ligne, aucun compte obligatoire.
- Aucune WebView, aucun Electron, aucun egui pour l'interface finale de Studio. Un prototype technique temporaire n'est pas un produit livré.
- Ne pas copier les logos ou ressources propriétaires d'Apple. Utiliser les API système et les conventions macOS.

## 2. Philosophie produit

D2O doit évoquer Final Cut Pro pour l'organisation de l'espace, Xcode pour l'inspecteur, Logic Pro pour la densité professionnelle et Freeform pour la manipulation directe. Ces références sont des principes, pas des interfaces à reproduire pixel par pixel.

1. Clarity : hiérarchie lisible, libellés explicites, état visible.
2. Simplicity : les tâches courantes ne nécessitent ni terminal ni configuration technique.
3. Focus : le viewport est le contenu principal, le chrome s'efface.
4. Performance : pas d'animation bloquante, pas de travail lourd sur le thread UI.
5. Consistency : mêmes conventions de sélection, validation, menus et raccourcis partout.
6. Progressive disclosure : propriétés essentielles visibles ; options avancées repliées.
7. Trust : toute opération destructive est annulable ou confirmée ; aucun changement silencieux.

Objectif UX : depuis un projet vide, créer un sol, un personnage contrôlable et une caméra, lancer puis sauvegarder une scène en moins de dix minutes après installation. Tester avec des utilisateurs qui ne connaissent pas D2O.

## 3. Architecture native

```text
D2O Studio.app
  SwiftUI — navigation, inspecteur, bibliothèque, réglages
  AppKit — NSWindow, menus, drag/drop, focus, viewport NSView
  EngineBridge — Swift wrappers + C ABI
      Rust engine-editor-api — commandes, snapshots, événements
      Rust engine-runtime — Bevy ECS, assets, physique, audio, scripts
      Bevy renderer / wgpu — Metal sur Mac
```

Le moteur ne dépend jamais de Swift, d'AppKit ou de SwiftUI. Le runtime exporté utilise sa propre fenêtre native via la couche plateforme Rust et ne contient pas Studio. Réutiliser Bevy pour le rendu au MVP ; ne pas développer un renderer Metal maison.

### 3.1 Organisation du repository

```text
D2O/
  Cargo.toml
  crates/
    engine-core/
    engine-runtime/
    engine-editor-api/
    engine-ffi/
    engine-platform/
    engine-scripting/
  studio/macos/
    D2OStudio.xcodeproj/
    App/
    DesignSystem/
    Workspace/
    Viewport/
    Inspector/
    SceneNavigator/
    AssetBrowser/
    EngineBridge/
    Tests/
  examples/project-island/
  benchmarks/
  scripts/
  docs/
```

Adapter les crates existantes plutôt que dupliquer leurs responsabilités. Épingler versions Rust, Bevy, wgpu transitif, Rapier, bindings QuickJS et version Xcode de référence. Documenter la version minimale macOS après validation des API et dépendances (macOS 14+ est une hypothèse initiale, non une promesse).

### 3.2 Contrat FFI

- ABI C stable et versionnée, handles opaques, types de largeur fixe, identifiants d'objets stables ; jamais de pointeur ECS exposé à Swift.
- Générer un header C via cbindgen ou maintenir un header testé. Encapsuler toute manipulation unsafe dans engine-ffi.
- Définir explicitement propriété et durée de vie des buffers, encodage UTF-8, fonctions de libération et codes d'erreur. Aucun panic Rust ne traverse l'ABI.
- Commandes structurées et groupées ; snapshots initiaux puis deltas versionnés ; pas de lecture de chaque composant à chaque frame SwiftUI.
- Les commandes d'édition sont appliquées à une frontière sûre du monde ECS. Les notifications UI sont livrées sur le MainActor. Ne pas appeler SwiftUI depuis un thread de rendu.
- Exemples de contrats à implémenter et tester : create/destroy session, attach/detach viewport, resize, submit commands, poll events, read snapshot, play/pause/stop, save/load.
- Le protocole de commandes inclut transaction ID, scene revision, object UUID et résultat explicite. Ignorer ou réconcilier les réponses obsolètes.
- Les opérations longues retournent un job ID avec progression, annulation si possible et diagnostic.

### 3.3 Spike viewport obligatoire avant le reste

Tester un NSView hébergeant une surface Metal compatible wgpu, via une intégration Bevy supportée par la version choisie. CAMetalLayer et raw-window-handle sont des pistes, pas une garantie d'intégration directe. Le thread principal possède AppKit ; respecter les contraintes de création de surface, durée de vie des handles, resize et boucle événementielle. Ne pas démarrer deux boucles winit/AppKit concurrentes.

Valider : cube éclairé, animation, redimensionnement continu, Retina et changement d'écran, input souris/trackpad, focus, minimisation, plein écran, fermeture/réouverture, Play/Stop répété, absence de fuite. Aucun readback GPU→CPU par frame. Si l'intégration directe échoue, tester un rendu hors écran partagé côté GPU ou une adaptation de la couche fenêtre ; mesurer la latence et documenter le compromis avant de poursuivre. Ne pas annoncer une intégration réussie sans test réel.

## 4. Design system

### 4.1 Couleurs

Préférer les couleurs sémantiques système pour les contrôles natifs, le contraste et les modes clair/sombre. Les valeurs ci-dessous sont des références pour les surfaces personnalisées, non des remplacements forcés de toutes les couleurs AppKit.

> Depuis le 2026-12-01, la référence des couleurs est [`HYDRO_STUDIO_COLOR_PALETTE.md`](HYDRO_STUDIO_COLOR_PALETTE.md). Studio utilise les couleurs sémantiques de macOS (fond de fenêtre, étiquettes, séparateurs, accent choisi par l'utilisateur), centralisées dans `studio/macos/StudioKit/DesignSystem/Tokens.swift`. Le tableau de valeurs fixes qui figurait ici (fond #1C1C1E, accent #FF6633…) n'est plus utilisé.

Accent : celui que l'utilisateur a choisi dans macOS, bleu par défaut ; l'application n'en déclare pas d'autre (il a remplacé l'orange #FF6633 puis, brièvement, le bleu glacier). Réservé à la sélection, au focus, aux outils actifs et aux actions principales. Le bleu glacier et les autres couleurs de la marque Hydro restent au logo et aux supports. Erreurs, succès et avertissements utilisent couleurs sémantiques + icône + texte. Ne pas utiliser la couleur seule. Vérifier contraste des textes, notamment sur les lignes sélectionnées : utiliser la couleur de sélection de macOS, plus foncée que l'accent, plutôt que l'accent lui-même.

### 4.2 Typographie et icônes

SF Pro via polices système, jamais de fichiers de police redistribués. SF Mono système pour logs et code. Taille en points : corps 13, secondaire 11–12, titres de panneau 12 semibold, titre de section 13–14, accueil 24–28. Chiffres tabulaires pour coordonnées et métriques. SF Symbols via API système sur macOS, avec labels accessibles ; prévoir une abstraction d'icônes pour Windows. Icônes 16–20 pt, pas d'emoji dans l'interface professionnelle.

### 4.3 Géométrie et mouvement

Grille 4/8/12/16/24 pt. Contrôles compacts 24–28 pt, lignes de navigation 24–28 pt, toolbar 44–52 pt selon API native. Rayon personnalisé 6–8 pt pour contrôles, 10–12 pt pour popovers ; ne pas transformer tous les panneaux en cartes flottantes. Séparateurs fins, ombres réservées aux surfaces superposées. Animations 120–200 ms, respect de Reduce Motion et Reduce Transparency. Pas de flou sur chaque panneau, ni d'effets de verre coûteux dans le viewport.

### 4.4 Composants réutilisables

Créer des composants SwiftUI testables : PropertyRow, NumericField, Vector3Field, AssetPicker, ComponentSection, SearchField, EmptyState, StatusIndicator, ToolbarAction, InspectorHeader, AssetThumbnail, DiagnosticRow. Employer les contrôles natifs quand ils répondent au besoin. Chaque composant couvre normal, hover, focus, selected, disabled, invalid, mixed values et loading selon pertinence. Pas de bouton décoratif sans action.

## 5. Workspace principal

```text
┌────────────────── Toolbar native / titre du projet ───────────────────┐
│ Scene navigator │               Viewport               │ Inspector    │
│                 │                                      │              │
│                 │                                      │              │
│                 ├──────────────────────────────────────┤              │
│                 │ Assets / Console                     │              │
└─────────────────┴──────────────────────────────────────┴──────────────┘
```

Fenêtre de référence 1440×900 points, minimum initial 1024×640. Navigateur 220 pt (min 170), inspecteur 300 pt (min 250), tiroir inférieur 200 pt (min 120). Panneaux redimensionnables et masquables, état restauré par projet. Utiliser split views natives ou équivalent AppKit si nécessaire. En petite fenêtre, permettre de masquer les panneaux ; ne pas écraser le viewport. Pas de layout fixe en pixels.

Toolbar : titre projet/scène, état de sauvegarde, contrôles Play/Pause/Stop, outils de visibilité des panneaux, export. Menus natifs File, Edit, View, Object, Scene, Run, Window, Help. Les actions partagent le même registre de commandes et les mêmes conditions d'activation.

## 6. Accueil et cycle de projet

Fenêtre Welcome : logo D2O sobre, New Project, Open Project, liste récente avec nom, chemin et date. Templates MVP : Empty 3D, Third Person, Project Island (copie indépendante du modèle). Création : nom, dossier via dialogue natif, template, validation des chemins, progression réelle. Pas de téléchargement obligatoire. Si le dossier existe, ne jamais écraser silencieusement.

Open : vérifier manifeste et version, proposer migration avec sauvegarde, afficher erreur exploitable si projet corrompu. Recent projects ne doit pas échouer si un disque externe est absent. Prévoir fermeture avec changements non sauvegardés, autosave de récupération et restauration après crash. L'autosave ne remplace pas silencieusement le fichier canonique.

## 7. Scene Navigator

Arbre hiérarchique avec icônes selon composants, sélection simple/multiple, recherche, groupes repliables, visibilité et verrouillage éditorial. Double-clic renomme ou centre selon cible explicite ; Return renomme, Delete supprime via commande annulable. Drag/drop réordonne et reparent ; empêcher les cycles, conserver le transform monde par défaut. Menu contextuel : Create Child, Rename, Duplicate, Delete, Focus, Create Prefab. L'ajout propose Empty, primitives, Camera, Light et prefab. Sélection synchronisée avec viewport et inspecteur. Virtualiser les longues listes et ne pas reconstruire tout l'arbre à chaque tick.

## 8. Viewport 3D

Surface Metal native, outils flottants discrets : Select, Move, Rotate, Scale, Local/World, Snap, Perspective/Orthographic, affichage grille et gizmos. Gizmos avec axes X rouge, Y vert, Z bleu, labels et zones de hit-test confortables. Picking via raycast ou méthode GPU validée. Un drag de gizmo = une transaction undo, pas une entrée par frame. Escape annule le drag. Support de sélection multiple, focus sur bounds, snapping configurable.

Navigation : orbit autour du pivot, pan, zoom, fly mode souris + WASD. Trackpad : pinch zoom, scroll/pan selon préférence, gestes non conflictuels avec système. Ne pas capturer le clavier hors viewport. Proposer réglage sensibilité et inversion. Rendu adapté au backingScaleFactor ; ne pas supposer 1 point = 1 pixel. Résolution de rendu réglable indépendamment de la netteté de l'UI. Overlay optionnel FPS, frame time CPU/GPU, triangles et draw calls mesurés, pas de chiffres fictifs.

## 9. Inspector

En-tête : nom, type, état actif, UUID accessible dans Advanced. Sections repliables Transform, Mesh Renderer, Material, Collider, Rigid Body, Character Controller, Camera, Light, Script, Audio selon composants présents. Transform affiche position, rotation en degrés et échelle ; stockage interne quaternion si approprié. Champs numériques éditables au clavier, drag pour ajuster, validation finie, unités explicites, reset par propriété. Pas de clamp arbitraire des coordonnées. Les champs mixtes en sélection multiple sont identifiés et édités en lot.

Add Component ouvre un popover recherchable, catégories Rendering, Physics, Gameplay, Audio, Scripting. Décrire le composant et ses dépendances ; ajouter automatiquement les dépendances sûres ou demander confirmation. Empêcher les combinaisons invalides. Menu de section : Reset, Copy, Paste, Remove. Les propriétés publiques compatibles des scripts apparaissent automatiquement via métadonnées versionnées. Les erreurs de script n'effacent pas les valeurs existantes.

## 10. Assets et Console

Assets : arborescence de dossiers, grille/liste, recherche, filtres, tri, taille des miniatures. Import via Finder ou dialogue système : GLB/glTF, PNG/JPEG, formats audio retenus, TS. Copier dans le projet selon politique explicite, gérer conflits et dépendances, préserver UUID lors du déplacement. Miniatures générées asynchrones, cache borné, placeholder en attente. Espace prévisualise l'asset sélectionné ; utiliser Quick Look pour formats supportés, preview D2O pour modèles et matériaux. Drag d'un modèle vers viewport crée une instance ; drag matériau vers objet applique une commande annulable.

Console : niveaux Info/Warning/Error, filtres, recherche, compteur, Clear, Copy, détails repliables, lien vers script/objet si disponible. Regrouper répétitions, limiter le buffer et ne jamais bloquer le moteur à cause des logs. Distinguer diagnostics import, script, runtime et export.

## 11. Play Mode et export

Play crée un monde runtime distinct à partir d'un snapshot de la scène éditée. Pause fige la simulation mais permet l'inspection ; Stop détruit le monde de test et restaure la scène d'édition intacte. Les changements runtime sont perdus par défaut ; pas d'Apply Changes au MVP. Indicateur Play visible, raccourcis cohérents, gestion focus/capture souris, Escape libère le pointeur. En cas d'erreur script, diagnostic sans corruption de scène.

Export : sheet native avec nom, dossier, configuration Debug/Release, scènes incluses, résolution et paramètres fenêtre. MVP macOS ARM64 .app autonome, puis DMG pour distribution si nécessaire. Compiler/assembler uniquement runtime et assets nécessaires. Afficher progression et erreurs réelles, bouton Reveal in Finder après succès. Tester le jeu exporté hors Studio et hors dossier source. La signature Developer ID et notarisation exigent les certificats et accès Apple appropriés ; ne pas simuler leur succès. Windows ultérieur : runtime x64 testé sur machine Windows réelle, sans dépendance AppKit.

## 12. Command Palette et raccourcis

Palette ⌘K inspirée de Spotlight : recherche fuzzy, catégories Actions/Objects/Assets, résultats clavier, raccourcis affichés, état vide, Escape ferme. Indexer en arrière-plan, limiter résultats, respecter permissions et contexte. Une commande destructive n'est jamais exécutée sans le même garde-fou que le menu correspondant.

| Action | Raccourci |
|---|---|
| Save | ⌘S |
| Undo / Redo | ⌘Z / ⌘⇧Z |
| Duplicate | ⌘D |
| Play | ⌘R |
| Stop | ⌘. |
| Palette | ⌘K |
| Focus selection | F (viewport) |
| Move / Rotate / Scale | W / E / R (viewport hors fly mode) |
| Preview asset | Space (Assets) |
| Cancel interaction | Esc |

Ne pas intercepter les raccourcis d'édition de texte. Respecter menu système, navigation Tab, VoiceOver, Full Keyboard Access. Les gestes et raccourcis sont documentés et remappables ultérieurement.

## 13. État, commandes et persistance

Rust est source de vérité des données de scène ; Swift maintient un modèle de présentation. Séparer sélection, layout, préférences et historique des données de jeu. Toutes les mutations passent par des commandes validées : CreateObject, DeleteObject, Reparent, SetProperty, AddComponent, RemoveComponent, AssignAsset. Historique transactionnel, redo invalidé après nouvelle modification, budget mémoire borné. Sauvegarde atomique (fichier temporaire puis remplacement), migrations de schéma testées, UUID stables. Les préférences Studio utilisent stockage natif ; le format projet reste portable, chemins relatifs et séparateurs normalisés. Tester chemins Unicode, espaces, casse et fichiers manquants.

## 14. Performance et énergie

Objectifs initiaux à mesurer sur MacBook Pro M3 Pro, build Release, version OS et résolution documentées. Ne pas promettre ces résultats avant benchmark.

| Indicateur | Cible initiale |
|---|---|
| Démarrage à froid éditeur | < 2 s hors première compilation shaders |
| RAM scène vide | < 300 Mo, à réévaluer selon Bevy |
| Taille Studio | < 100 Mo hors templates/assets |
| Runtime vide | < 30 Mo hors assets, cible ambitieuse |
| Project Island | 60 FPS stables à 1080p, 120 FPS objectif stretch |
| Play Mode | < 1 s sur scène de référence chaude |
| Interaction UI | réponse visuelle < 100 ms pour commandes simples |

Mesurer p50/p95/p99 frame time, mémoire résidente, temps CPU/GPU, énergie et temps de chargement. Instruments (Time Profiler, Allocations, Metal System Trace), signposts Swift, tracing Rust. Utiliser instancing/culling Bevy, éviter copies de textures, batch FFI, cache miniatures borné. Rendu à la demande en édition inactive si possible, cadence réduite quand fenêtre masquée ; Play respecte limite FPS configurable. Ne pas ajouter de complexité (renderer maison, streaming, occlusion avancée) sans profilage démontrant le besoin. Tester Retina natif et échelle de rendu réduite séparément.

## 15. Accessibilité et robustesse

VoiceOver : noms, valeurs, actions et état des contrôles ; alternative clavier aux opérations de scène courantes. Focus visible, contrastes vérifiés, modes Light/Dark/System, Increase Contrast, Reduce Motion. Aucun état critique indiqué seulement par couleur. Tests à différentes tailles de fenêtre, écran externe, trackpad et souris. Gérer fichiers absents, import invalide, scripts en erreur, GPU indisponible et export interrompu. Les erreurs indiquent cause et prochaine action. Pas de crash volontaire pour une entrée utilisateur invalide.

## 16. Project Island comme vitrine UX

Le jeu du cahier des charges initial reste la démo officielle : île stylisée, exploration TPS, combat, sanctuaires et temple. Commencer par une graybox jouable avant le polish. Le template doit s'ouvrir dans Studio comme n'importe quel projet, sans logique spéciale du moteur. Tous les objets, matériaux, scripts et scènes sont éditables. Fournir assets originaux ou licences compatibles documentées.

Parcours de démonstration : ouvrir Project Island, sélectionner Player, modifier Move Speed, lancer, arrêter, ajouter un collectible depuis Assets, changer un matériau, sauvegarder, exporter .app et lancer hors Studio. Le jeu doit démontrer la facilité de création autant que le rendu. Préparer un enregistrement réel de ce parcours, pas une maquette présentée comme un logiciel fonctionnel.

## 17. Roadmap et critères de sortie

- M0 — Spike natif : SwiftUI/AppKit + Rust FFI + viewport Bevy/Metal, cube, resize, input, fermeture propre. Gate : tests sur Apple Silicon réels.
- M1 — Shell Studio : accueil, menus, panneaux, thèmes, préférences, design system, palette de commandes. Gate : navigation clavier et resize sans clipping.
- M2 — Édition : hiérarchie, picking, gizmos, inspecteur, undo/redo, sauvegarde et import. Gate : créer et rouvrir une scène sans perte.
- M3 — Gameplay : composants génériques, Rapier, scripting TS/QuickJS validé, Play/Pause/Stop. Gate : scène jouable et monde d'édition intact après Stop.
- M4 — Island graybox : boucle complète jouable, aucune API privée spécifique au jeu. Gate : parcours du début à la fin.
- M5 — Polish : rendu stylisé, assets, accessibilité, performance, diagnostics. Gate : benchmarks reproductibles et tests UX.
- M6 — Distribution : Studio.app, export jeu autonome, documentation, signature/notarisation si accès disponible. Gate : lancement sur un autre Mac compatible.

Hors MVP : Windows Studio, export Windows non validé, 2D gameplay, multijoueur, marketplace, IA, scripting visuel, éditeur de meshes, renderer propriétaire. Garder les interfaces portables sans implémenter prématurément les plateformes futures.

## 18. Instructions impératives à Claude Code

Lire les deux documents et inspecter le repository avant modification. Produire un ADR pour la transition egui → SwiftUI/AppKit et Mac-first. Ne pas supprimer les systèmes fonctionnels existants sans plan de migration. Commencer par M0, vérifier la compatibilité exacte des dépendances, compiler et tester. Chaque jalon doit livrer un résultat réel et reproductible. Ne pas créer des écrans factices ni des API vides pour prétendre à une fonctionnalité. Documenter les blocages, les compromis, les commandes de build et les mesures. Ne pas déclarer Windows compatible sans test Windows. Ne pas déclarer un rendu ou une interface native validés sans exécution macOS réelle. Priorité absolue : simplicité, fluidité, fiabilité et séparation Studio/runtime.
