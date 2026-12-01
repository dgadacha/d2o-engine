<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/brand/hydro-engine-on-dark.png">
    <img src="docs/assets/brand/hydro-engine-on-light.png" width="440" alt="Hydro Engine">
  </picture>
</p>

<p align="center">
  <strong>Create without friction.</strong><br>
  Un moteur 3D et son éditeur natif macOS, Hydro Studio, par Deedoo Labs.
</p>

<p align="center">
  <a href="https://github.com/dgadacha/d2o-engine/actions/workflows/ci.yml"><img src="https://github.com/dgadacha/d2o-engine/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B%20·%20Apple%20Silicon-1C1C1E?labelColor=1C1C1E" alt="macOS 14 ou plus récent, Apple Silicon">
  <img src="https://img.shields.io/badge/licence-MIT-38BDF8?labelColor=1C1C1E" alt="Licence MIT">
</p>

---

**From idea to playable in seconds.** Créer un projet, appuyer sur Play, contrôler un personnage : sans écrire une ligne de code.

Hydro Studio est une application macOS écrite en SwiftUI et AppKit. Le moteur, Hydro Engine, est écrit en Rust sur Bevy et dessine avec Metal dans le viewport de l'éditeur. Les jeux s'assemblent à partir de comportements génériques, réglés dans l'inspecteur.

<p align="center">
  <img src="docs/assets/first-person.png" width="640" alt="Le template First Person, vu par le joueur">
  <br>
  <sub>Le template First Person, tel que le joueur le voit en appuyant sur Play.</sub>
</p>

## État

Le projet est en cours de développement. Ce tableau dit ce qui fonctionne aujourd'hui ; le détail de ce qui est réellement vérifié est dans [`docs/STATUS.md`](docs/STATUS.md).

| | |
| --- | --- |
| **Éditeur** | Scène, hiérarchie, inspecteur, gizmos, annuler et rétablir, sauvegarde, import de modèles `.glb` |
| **Play** | Play, Pause et Stop dans le viewport ; la scène éditée n'est jamais touchée par le jeu |
| **Export** | Application macOS autonome, signée pour ce Mac |
| **Templates** | Empty 3D et First Person |
| **En cours** | INFERNO, un petit FPS construit entièrement dans Hydro Studio, pour valider le template First Person |

## Démarrer

Il faut macOS 14 ou plus récent sur Apple Silicon, Xcode et [rustup](https://rustup.rs). La version de Rust épinglée s'installe toute seule.

```bash
scripts/build-studio.sh release
```

```bash
open "dist/Hydro Studio.app"
```

Puis **New Project…**, template **First Person**, et **⌘R**. Un clic dans le viewport capture la souris ; Échap la rend.

Pour apprendre à construire un jeu : [le manuel](docs/wiki/Home.md), et son [tutoriel d'un petit FPS](docs/wiki/tutoriels/premier-fps.md).

| Action | Touches |
| --- | --- |
| Se déplacer | W A S D ou les flèches (Z Q S D sur un clavier français) |
| Sauter | Espace |
| Sprinter | Maj |
| Arrêter le jeu | ⌘. |

## Templates

Un template est un projet ordinaire : il n'y a aucun code du moteur qui connaisse un template par son nom.

Les templates se développent un à la fois. Chacun est validé par un vrai jeu construit dans Hydro Studio avant de passer au suivant : d'abord First Person, avec INFERNO. La stratégie est dans [`docs/PLAN.md`](docs/PLAN.md).

| Template | État | Contenu |
| --- | --- | --- |
| Empty 3D | Disponible | Une caméra et une lumière |
| First Person | Disponible | Un joueur en vue subjective dans une arène de test |
| Third Person | Coming Soon | Un personnage suivi par une caméra orbitale, mis de côté |
| Top Down | Coming Soon | Un personnage vu de dessus, qui vise le pointeur, mis de côté |
| Platformer | Coming Soon | |
| Isometric | Coming Soon | |

Le format est décrit dans [`templates/README.md`](templates/README.md).

## Comportements natifs

Des composants de gameplay génériques, ajoutés par **Add Component** et réglés dans l'inspecteur. Chacun a sa fiche.

| Comportement | Rôle |
| --- | --- |
| [Health](docs/behaviors/health.md) | Points de vie, dégâts, soins, mort annoncée une fois |
| [First Person Controller](docs/behaviors/first-person-controller.md) | Un personnage en vue subjective complet, réglé par le preset Modern ; Tactical, Arena, Realistic et Retro à venir |
| [Character Motor](docs/behaviors/character-motor.md) | Déplacement d'un personnage : sol, pentes, marches, murs, saut |
| [Player Input](docs/behaviors/player-input.md) | Clavier du joueur vers le Character Motor |
| [First Person Camera](docs/behaviors/first-person-camera.md) | Caméra aux yeux d'une cible, tournée à la souris |
| [Third Person Camera](docs/behaviors/third-person-camera.md) | Caméra en orbite derrière une cible, qui évite les murs |
| [Top Down Camera](docs/behaviors/top-down-camera.md) | Caméra au-dessus d'une cible, sous un angle fixe |
| [Aim Controller](docs/behaviors/aim-controller.md) | Tourne l'objet vers son déplacement, la caméra ou le pointeur |
| [Score](docs/behaviors/score.md) | Un nombre entier qui compte : points, pièces |
| [Collectible](docs/behaviors/collectible.md) | Objet ramassé une fois par un personnage qui le touche |
| [Timer](docs/behaviors/timer.md) | Compte le temps de jeu et annonce sa fin une fois |
| [Follow Target](docs/behaviors/follow-target.md) | Fait marcher un personnage vers une cible ou vers le joueur le plus proche |
| [Weapon](docs/behaviors/weapon.md) | Tir instantané en ligne droite, cadence, chargeur, rechargement |
| [Contact Damage](docs/behaviors/contact-damage.md) | Volume qui blesse ce qui y reste : pics, lave |
| [Death Action](docs/behaviors/death-action.md) | Ce qui arrive à un objet à sa mort : désactivé, détruit ou réapparu |
| [Interactable](docs/behaviors/interactable.md) | Un objet que le joueur utilise avec E, ou en y entrant |
| [Kill Zone](docs/behaviors/kill-zone.md) | Volume qui renvoie un personnage à son point de réapparition, ou le tue |
| [Checkpoint](docs/behaviors/checkpoint.md) | Point de réapparition, pris en y entrant |
| [Game Flow](docs/behaviors/game-flow.md) | Termine la partie et la relance, par des liaisons |
| [UI Text](docs/behaviors/ui-text.md) | Un texte à l'écran, qui peut montrer une valeur du jeu : santé, munitions, score |
| [Crosshair](docs/behaviors/crosshair.md) | Le viseur au centre de l'écran |

## Architecture

```text
Hydro Studio.app
  SwiftUI            panneaux : navigateur, inspecteur, assets
  AppKit             fenêtres, menus, barre d'outils, viewport Metal
  EngineBridge       wrapper Swift de l'ABI C
      engine-ffi         ABI C versionnée, aucun panic ne la traverse
      engine-editor-api  document de scène, commandes, sélection, gizmos, monde de jeu
      engine-runtime     boucle fixe 60 Hz, physique, comportements natifs
      engine-core        format de scène, commandes, catalogue des composants
      Bevy / wgpu        Metal
```

Le moteur ne dépend jamais de Swift. Un jeu exporté contient le runtime et les fichiers du projet, rien de Studio.

```text
crates/
  engine-core/         format de scène, commandes, historique, catalogue de composants
  engine-runtime/      boucle fixe, physique, chargement de scène, comportements natifs
  engine-editor-api/   session d'éditeur et monde de jeu (Play)
  engine-ffi/          ABI C pour Studio (include/d2o_engine.h)
  engine-scripting/    VM JavaScript (QuickJS), pas encore reliée aux objets
  player/              Hydro Runtime : le runtime sans éditeur, embarqué dans les jeux exportés
studio/macos/          Hydro Studio
  StudioKit/           design system, commandes, projets, modèle de scène
  EngineBridge/        wrapper Swift de l'ABI C
templates/             templates de la fenêtre New Project
examples/basic-scene/  scène d'exemple
scripts/               build de Studio, mesure mémoire
tools/                 génération des scènes de templates, des visuels de la marque et des assets de test
```

## Tests

```bash
cargo test --workspace
```

```bash
scripts/build-studio.sh test
```

Studio se teste aussi lui-même : il pilote ses vraies fenêtres, joue au template avec de vrais événements clavier et souris, exporte un jeu et le lance. Il faut laisser le Mac au repos pendant la passe.

```bash
"dist/Hydro Studio.app/Contents/MacOS/HydroStudio" --project examples/basic-scene --self-test "$PWD/artifacts/studio-selftest.json"
```

## Documents

| Document | Contenu |
| --- | --- |
| [`docs/wiki/`](docs/wiki/Home.md) | **Le manuel** : apprendre à utiliser Hydro Studio, avec un tutoriel |
| [`docs/STATUS.md`](docs/STATUS.md) | Ce qui a été vérifié, les mesures, les limites |
| [`docs/PLAN.md`](docs/PLAN.md) | Les jalons et ce qui reste à faire |
| [`docs/adr/`](docs/adr) | Les décisions techniques |
| [`docs/NATIVE_BEHAVIORS.md`](docs/NATIVE_BEHAVIORS.md) | Spécification des comportements natifs |
| [`docs/STUDIO_NATIVE_TEMPLATES.md`](docs/STUDIO_NATIVE_TEMPLATES.md) | Spécification des templates et des jeux vitrines |
| [`docs/STUDIO_MAC_FIRST_UI_UX.md`](docs/STUDIO_MAC_FIRST_UI_UX.md) | Spécification de l'éditeur, de l'interface et des plateformes |
| [`docs/CAHIER_DES_CHARGES.md`](docs/CAHIER_DES_CHARGES.md) | Cahier des charges initial du moteur |
| [`docs/HYDRO_REBRANDING.md`](docs/HYDRO_REBRANDING.md) | L'identité Hydro : noms et logo |
| [`docs/HYDRO_STUDIO_COLOR_PALETTE.md`](docs/HYDRO_STUDIO_COLOR_PALETTE.md) | Les couleurs de l'interface de Hydro Studio |
| [`docs/assets/brand/`](docs/assets/brand) | Logos, symbole et icône, refaits par `tools/gen_brand.py` |

## Licence

Le moteur, l'éditeur et les templates sont gratuits et open source, sous licence MIT.

Hydro est le nom public du projet : tout ce que voit un créateur de jeux s'appelle Hydro, jusqu'aux identifiants des composants (`hydro.health`). Son nom de code, D2O, reste celui du dépôt et du code interne (crates, modules, pont entre le moteur et Studio).

<p align="center">
  <sub>Deedoo Labs</sub>
</p>
