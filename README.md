# D2O Engine

Moteur 3D natif pour développeurs indépendants, écrit en Rust sur Bevy. Cibles : Windows x64 et macOS ARM64. Les jeux vitrines du MVP sont trois mini-jeux, INFERNO, STARHOP et ZOMBLAST (noms de travail), construits depuis les templates.

Développé par Deedoo Labs. L'éditeur s'appelle D2O Studio : une application macOS native en SwiftUI et AppKit, dans laquelle le moteur Rust dessine avec Metal.

État : édition de scène, mode Play et export en place sur macOS ARM64. Le template First Person est jouable au clavier et à la souris. Comportements natifs : Health, Character Motor, Player Input, First Person Camera (`docs/behaviors/`). Voir `docs/STATUS.md` pour ce qui est réellement vérifié.

## Documents

- `docs/NATIVE_BEHAVIORS.md` : comportements natifs assemblés dans l'inspecteur
- `docs/STUDIO_NATIVE_TEMPLATES.md` : templates natifs et jeux vitrines du MVP (prévaut sur ces sujets)
- `docs/STUDIO_MAC_FIRST_UI_UX.md` : référence pour l'éditeur, l'UI/UX et les plateformes
- `docs/CAHIER_DES_CHARGES.md` : référence pour le moteur
- `docs/PLAN.md` : tâches par jalon
- `docs/STATUS.md` : vérifications exécutées, mesures, limites
- `docs/adr/` : décisions techniques

## Prérequis

- macOS 14 ou plus récent, Apple Silicon
- Xcode (compilateur Swift et outils en ligne de commande)
- rustup (la toolchain épinglée dans `rust-toolchain.toml` s'installe toute seule)

## D2O Studio

```bash
scripts/build-studio.sh
```

```bash
open "dist/D2O Studio.app"
```

```bash
"dist/D2O Studio.app/Contents/MacOS/D2OStudio" --project examples/basic-scene
```

Auto-test : l'application pilote ses fenêtres (viewport, panneaux, menus, palette, création de projet), écrit un rapport et quitte avec un code d'erreur si un contrôle échoue.

```bash
"dist/D2O Studio.app/Contents/MacOS/D2OStudio" --project examples/basic-scene --self-test "$PWD/artifacts/studio-selftest.json"
```

## Runtime seul

```bash
cargo run -p player
```

```bash
cargo run -p player -- --smoke-frames 240 --screenshot artifacts/player.png
```

## Tests

```bash
cargo test --workspace
```

```bash
scripts/build-studio.sh test
```

## Organisation

```text
crates/
  engine-core/         format de scène, commandes, historique, catalogue de composants
  engine-scripting/    VM JavaScript (QuickJS)
  engine-runtime/      boucle fixe, physique, chargement de scène, comportements natifs
  engine-editor-api/   session d'éditeur : document, sélection, picking, gizmos, monde de jeu (Play)
  engine-ffi/          ABI C pour Studio (include/d2o_engine.h)
  player/              runtime sans éditeur
studio/macos/          D2O Studio (SwiftUI, AppKit)
  StudioKit/           design system, commandes, projets, modèle de scène (testable)
  EngineBridge/        wrapper Swift de l'ABI C
examples/basic-scene/  scène d'exemple
templates/             templates de la fenêtre New Project (voir templates/README.md)
scripts/               build de Studio, mesure mémoire
tools/                 génération d'assets de test
```
