# ADR 0004 — D2O Studio natif en SwiftUI/AppKit

Date : 2026-11-30. Statut : accepté. Remplace l'éditeur egui prévu par le cahier des charges initial.

## Contexte

`docs/STUDIO_MAC_FIRST_UI_UX.md` prévaut désormais pour l'éditeur, l'intégration native, les plateformes et l'UI/UX. Il demande un éditeur SwiftUI/AppKit, un moteur Rust qui ne dépend jamais de Swift, un rendu Bevy sur Metal, et un spike du viewport avant tout travail d'interface.

## Décision

```text
D2O Studio.app (studio/macos, Swift)
  SwiftUI            fenêtre, panneaux
  AppKit             MetalViewportView : NSView dont le calque est un CAMetalLayer
  EngineBridge       EngineSession, wrapper Swift de l'ABI C
      engine-ffi         ABI C, tout le code unsafe du pont
      engine-editor-api  session d'éditeur, caméra, entrées du viewport
      engine-runtime     boucle fixe, physique, scènes
      Bevy / wgpu        Metal
```

### Intégration du viewport : voie directe, sans winit

- Swift possède la vue et son `CAMetalLayer`. Rust reçoit le pointeur de la `NSView` et crée une entité `Window` avec un `RawHandleWrapper`. wgpu utilise le calque racine de la vue tel quel, sans sous-calque.
- `bevy_winit` n'est pas dans le graphe de `engine-ffi`. Il n'y a qu'une boucle d'événements, celle d'AppKit.
- Studio appelle `d2o_session_tick` depuis le `CADisplayLink` de la vue, sur le thread principal. Le lien suit l'écran de la vue et s'arrête quand elle n'est pas visible.
- Sans winit, personne n'annonce les fenêtres à Bevy. La session écrit elle-même `WindowCreated`, `WindowResized` et `WindowScaleFactorChanged`, sinon les caméras ne connaissent pas leur cible.
- Détacher supprime l'entité fenêtre puis exécute deux ticks : le monde de rendu libère la surface avant que Swift ne libère la vue.
- Aucun readback GPU vers CPU par image. La capture d'écran n'existe que sur demande, pour les tests.

### Rendu en parallèle conservé

Le `PipelinedRenderingPlugin` de Bevy reste actif. Mesuré en release sur M3 Pro, viewport de 2346 × 1550 px à 120 Hz, coût de `tick` sur le thread principal :

| Mode | médiane | p95 |
| --- | --- | --- |
| rendu dans le tick (plugin désactivé) | 3,3 ms | 5,9 ms |
| rendu sur le thread de Bevy (retenu) | 0,8 à 0,9 ms | 1,1 à 4,1 ms selon les passes |

Limite : `tick` attend le retour de l'image précédente du thread de rendu avant d'extraire la suivante. Ces chiffres viennent d'une scène de 8 objets. Sur une scène dont le rendu dépasse l'intervalle d'affichage, le thread principal attendra. À mesurer sur `benchmarks/cubes-1000` avant de considérer la question du thread UI comme réglée.

La création de surface reste sur le thread principal : Bevy y envoie ce système de lui-même sur macOS.

### Contrat FFI

Écrit dans `crates/engine-ffi/include/d2o_engine.h`, tenu à la main et vérifié par un test Rust (fonctions exportées, codes d'état, version, taille des structures). `cbindgen` n'est pas utilisé : l'en-tête fait une centaine de lignes et le test suffit à ce stade.

- Thread principal uniquement, vérifié à chaque appel (`D2O_WRONG_THREAD`).
- Codes d'état et message lisible ; aucun panic ne traverse l'ABI. Après un panic la session n'accepte plus que sa destruction.
- Handle opaque, types de largeur fixe, chaînes UTF-8 copiées.
- `D2O_ABI_VERSION` vérifiée par Swift à l'ouverture.

Le protocole de commandes, de snapshots et de deltas de la section 3.2 n'existe pas encore. Il arrive avec l'édition (M2), quand il y a des commandes à transporter.

## Écarts assumés par rapport au document

- **Paquet SwiftPM au lieu de `D2OStudio.xcodeproj`.** `studio/macos/Package.swift` se construit avec `scripts/build-studio.sh`, qui assemble aussi le `.app`. Un projet Xcode écrit à la main est fragile et `xcodegen` n'est pas installé. Le paquet s'ouvre dans Xcode. À revoir si la signature, les ressources ou les entitlements l'exigent (M6 au plus tard).
- **Mode de langage Swift 5** avec les outils Swift 6.2, pour ne pas mêler la concurrence stricte au spike. À relever en M1.
- **Outils de référence** : Xcode 26.2, Swift 6.2.3, rustc 1.100.1.
- **macOS 14 minimum**, à cause de `NSView.displayLink(target:selector:)`. C'est l'hypothèse du document, maintenant fondée sur une API utilisée.
- **La physique tourne dans le viewport d'édition.** Elle sert d'animation au spike. Le mode édition sans simulation arrive avec Play/Stop (M3).

## Migration de l'éditeur egui

`crates/engine-editor` (egui) reste dans le dépôt comme outil de comparaison tant que Studio n'affiche pas la hiérarchie de la scène. Il n'est plus développé. Il est supprimé, avec `bevy_egui`, à la fin de M2 quand Studio sait créer et rouvrir une scène. `player` reste le runtime exporté : il garde winit et sa propre fenêtre.

## Risques ouverts

- Empreinte mémoire de 680 à 830 Mio avec un viewport Retina, pour un budget de 300 Mo. Voir `docs/STATUS.md`.
- L'ouverture d'un projet est synchrone sur le thread principal.
- Une fenêtre masquée par d'autres n'est pas dessinée (comportement de wgpu). C'est voulu pour l'énergie, mais une capture demandée à ce moment-là est noire.

## Mise à jour du 2026-11-30 — shell de M1

- **Cycle de vie AppKit.** L'application démarre par `NSApplication` et un délégué (`App/main.swift`), sans scène SwiftUI. AppKit possède les fenêtres, la barre de menus, la barre d'outils et les split views ; SwiftUI dessine le contenu des panneaux. Raison : les menus sont construits depuis le registre de commandes, ce que le cycle de vie SwiftUI réécrirait, et les `NSSplitViewController` donnent des tailles lisibles et restaurables par projet.
- **Viewport stable.** Masquer un panneau replie un élément de split view. La vue Metal vit autant que la fenêtre du projet ; l'auto-test vérifie qu'aucune surface n'est recréée.
- **Registre de commandes unique** (`StudioKit/Commands`). Menus, barre d'outils, palette et raccourcis exécutent la même commande, avec la même condition d'activation. N'y figure que ce qui fonctionne.
- **`StudioKit`**, cible testable sans fenêtre ni moteur : design system, commandes, projets, récents, mise en page, modèle de scène.
- **ABI version 2.** `d2o_scene_snapshot_json` rend le document de scène du moteur (mêmes formes que les fichiers) et `D2OStats.scene_revision` dit quand le relire. Studio le lit à l'ouverture, puis seulement si la révision change. C'est le « snapshot initial » de la section 3.2 ; les commandes et les deltas restent pour M2.
- **Présentation sans synchronisation verticale** (`PresentMode::AutoNoVsync`). Le display link de la vue cadence déjà les images. Avec la synchronisation, `tick` attendait le thread de rendu qui attendait l'écran.
- **Ombres de l'éditeur à 1024** au lieu de 2048, pour la mémoire. Le player garde la valeur par défaut.
- **Mode de langage Swift 6** : l'écart noté plus haut est levé.
- **Réglages de Studio dans les `UserDefaults`** (récents, mise en page par projet, apparence). Le dossier du projet ne contient aucun état d'éditeur.
- **Nombres avec un point décimal** quelle que soit la région du Mac, comme dans les fichiers de scène.
- Les risques « ouverture synchrone » et « 680 à 830 Mio » sont remplacés par les mesures de `docs/STATUS.md` : ouverture en 40 à 50 ms, empreinte de 343 à 349 Mo.
