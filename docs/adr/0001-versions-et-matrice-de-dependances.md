# ADR 0001 — Versions et matrice de dépendances

Date : 2026-11-30. Statut : accepté.

## Contexte

Le cahier des charges impose Rust stable, Bevy complet, egui, Rapier3D et QuickJS, avec des versions épinglées après vérification de la matrice de compatibilité. Il interdit d'avoir winit ou glam en versions concurrentes.

## Décision

| Élément | Version épinglée | Rôle |
| --- | --- | --- |
| Rust | 1.100.1 (`rust-toolchain.toml`) | toolchain, avec rustfmt et clippy |
| bevy | =0.20.1 | ECS, rendu, assets, fenêtre |
| bevy_egui | =0.43.1 (egui 0.36) | interface de l'éditeur |
| bevy_rapier3d | =0.37.0 (rapier3d 0.36.1) | physique |
| rquickjs | =0.15.0 | VM JavaScript (QuickJS) |

`Cargo.lock` est commité. La MSRV du workspace est 1.97.1, celle de Bevy 0.20.1.

Bevy est compilé sans ses features par défaut. La liste retenue est `default_app`, `std`, `bevy_winit`, `multi_threaded`, `3d_bevy_render` et `scene`. Elle écarte la 2D, la manette, l'audio et les backends web tant qu'un jalon n'en a pas besoin. Chaque ajout se fait dans le `Cargo.toml` racine.

Ajout du 2026-12-01, pour l'interface de jeu (UI Text, Crosshair) : `bevy_ui`, `bevy_ui_render`, `bevy_text` et `default_font` (FiraMono, 18 Ko, licence SIL OFL 1.1, ASCII seulement). Le groupe `ui` n'est pas pris : il ajoute le picking, les widgets et la plateforme par défaut. Le monde d'édition de Studio coupe ces plugins (`WorldKind::Editing` dans `engine-editor-api`) : l'interface de jeu n'existe qu'en Play et dans le jeu exporté. `bevy_ui` tire `bevy_sprite` et `bevy_ui_render` tire `bevy_sprite_render`, coupés eux aussi dans le monde d'édition.

egui n'est jamais ajouté en dépendance directe : on passe par le ré-export `bevy_egui::egui`. La dernière version d'egui (0.37) n'est pas celle que bevy_egui attend (0.36).

## Vérifications faites

- Contraintes lues sur crates.io : bevy_egui 0.43.1 demande les crates `bevy_*` en `^0.20.0`, bevy_rapier3d 0.37.0 demande `bevy ^0.20`.
- Résolution réelle du graphe (`cargo tree -d`) : une seule version compilée de winit (0.30.13), glam, nalgebra (0.35.0), egui (0.36.2) et wgpu (30.0.2). Les doublons restants sont transitifs et sans impact sur nos API (bitflags, hashbrown, objc2, syn).
- rquickjs-sys 0.15.0 embarque des bindings pré-générés pour `aarch64-apple-darwin` et `x86_64-pc-windows-msvc`. La feature `bindgen` et libclang ne sont donc pas nécessaires. Un compilateur C reste requis pour compiler QuickJS (clang sur macOS, MSVC sur Windows).
- La VM JS est testée sur macOS ARM64 : interruption d'une boucle infinie, limite mémoire, exceptions.

## Alternative écartée

Bevy 0.19.1 avec bevy_egui 0.42.0 et bevy_rapier3d 0.36.0. Cette combinaison se résout aussi, mais bevy_rapier3d 0.36.0 épingle une préversion de Rapier (`rapier3d =0.35.0-glamx0.2`, `parry3d 0.30.2-glamx0.2-b`). On préfère une physique en version stable. Cette ligne reste la solution de repli si Bevy 0.20 pose un blocage sur Windows.

## Conséquences

- `transform-gizmo-bevy` 0.11.0 ne vise que Bevy 0.19. Aucun gizmo de transformation tiers n'est disponible pour Bevy 0.20 à cette date. Le gizmo du jalon M1 sera écrit dans `engine-editor` avec `bevy_gizmos` et le picking de Bevy, sauf si une version compatible sort d'ici là.
- Bevy 0.20 renomme plusieurs API par rapport aux versions précédentes (`WorldAssetRoot` pour instancier une scène glTF, `MessageWriter<AppExit>`, `shadow_maps_enabled`). Les API sont lues dans les sources de la version épinglée (`~/.cargo/registry/src`), jamais supposées.
- `Runtime` de rquickjs n'est pas `Send` sans la feature `parallel`. La VM vit sur le thread principal, en ressource `NonSend`. C'est cohérent avec l'exécution séquentielle des callbacks demandée par le cahier des charges.
- La limite mémoire de QuickJS est sans effet avec les features `rust-alloc` ou `allocator` de rquickjs. Ces features ne doivent pas être activées.
- Le transpileur TypeScript (swc ou oxc) n'est pas choisi. Il le sera au jalon M2, avec son propre ADR.
