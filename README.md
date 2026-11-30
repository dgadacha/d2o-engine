# D2O Engine

Moteur 3D natif pour développeurs indépendants, écrit en Rust sur Bevy. Cibles : Windows x64 et macOS ARM64. Le jeu de référence est Project Island.

Développé par Deedoo Labs. L'éditeur s'appelle D2O Studio : une application macOS native en SwiftUI et AppKit, dans laquelle le moteur Rust dessine avec Metal.

État : shell de Studio (M1) en place sur macOS ARM64 : Welcome, workspace à panneaux, menus, palette de commandes. Voir `docs/STATUS.md` pour ce qui est réellement vérifié.

## Documents

- `docs/STUDIO_MAC_FIRST_UI_UX.md` : référence pour l'éditeur, l'UI/UX et les plateformes
- `docs/CAHIER_DES_CHARGES.md` : référence pour le moteur et Project Island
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
  engine-core/         format de scène, validation, écriture atomique
  engine-scripting/    VM JavaScript (QuickJS)
  engine-runtime/      boucle fixe, physique, chargement de scène
  engine-editor-api/   session d'éditeur pilotée par l'hôte
  engine-ffi/          ABI C pour Studio (include/d2o_engine.h)
  player/              runtime sans éditeur
  engine-editor/       ancien éditeur egui, gelé (ADR 0004)
studio/macos/          D2O Studio (SwiftUI, AppKit)
  StudioKit/           design system, commandes, projets, modèle de scène (testable)
  EngineBridge/        wrapper Swift de l'ABI C
examples/basic-scene/  scène d'exemple
templates/empty-3d/    modèle de projet vide
scripts/               build de Studio, mesure mémoire
tools/                 génération d'assets de test
```
