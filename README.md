# D2O Engine

Moteur 3D natif pour développeurs indépendants, écrit en Rust sur Bevy. Cibles : Windows x64 et macOS ARM64. Le jeu de référence est Project Island.

État : jalon M0 (spike technique). Voir `docs/STATUS.md` pour ce qui est réellement vérifié.

## Documents

- `docs/CAHIER_DES_CHARGES.md` : la référence du projet
- `docs/PLAN.md` : tâches par jalon
- `docs/STATUS.md` : vérifications exécutées, limites et blocages
- `docs/adr/` : décisions techniques

## Prérequis

- rustup (la toolchain épinglée dans `rust-toolchain.toml` s'installe toute seule)
- un compilateur C : Xcode Command Line Tools sur macOS, MSVC Build Tools sur Windows

## Lancer

Depuis la racine du dépôt :

```bash
cargo run -p engine-editor
```

```bash
cargo run -p player
```

Les deux ouvrent le projet `examples/m0-spike`. L'option `--project <dossier>` en choisit un autre.

## Vérifier

```bash
cargo test --workspace
```

Test de fumée avec fenêtre : la scène tourne 240 images, se contrôle elle-même, enregistre une capture puis quitte avec un code d'erreur si un contrôle échoue.

```bash
cargo run -p player -- --smoke-frames 240 --screenshot artifacts/player.png
```

## Organisation

```text
crates/
  engine-scripting/   VM JavaScript (QuickJS), budget de temps et limite mémoire
  engine-runtime/     boucle fixe, physique, hôte de scripts
  engine-editor/      éditeur (egui)
  player/             runtime sans éditeur
examples/m0-spike/    projet du spike M0
tools/                scripts de génération d'assets de test
```
