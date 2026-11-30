# ADR 0002 — Découpage initial des crates

Date : 2026-11-30. Statut : accepté.

## Contexte

Le cahier des charges décrit huit crates et demande de ne pas créer de crates vides pour satisfaire l'arborescence. Il exige un runtime indépendant de l'éditeur.

## Décision

Le jalon M0 crée quatre crates, chacune avec du code réel :

| Crate | Contenu | Dépend de |
| --- | --- | --- |
| `engine-scripting` | VM QuickJS, budget de temps, limite mémoire. Aucune dépendance à Bevy. | rquickjs |
| `engine-runtime` | boucle fixe 60 Hz, Rapier, hôte de scripts, ligne de commande, scène du spike | bevy, bevy_rapier3d, engine-scripting |
| `engine-editor` | binaire de l'éditeur (egui) | bevy, bevy_egui, engine-runtime |
| `player` | binaire du runtime sans éditeur | bevy, engine-runtime |

Les autres crates sont créées quand leur premier code arrive :

- `engine-core` au début de M1 (IDs, schémas de scène, commandes, événements) ;
- `engine-assets` à M1/M2 (catalogue, import, cache) ;
- `engine-export` à M1 (export runtime minimal) ;
- `engine-render` à M2 (matériau toon).

## Règles

- Aucune crate ne dépend de `engine-editor`.
- `player` ne doit avoir ni `bevy_egui` ni `egui` dans son graphe. La CI le vérifie avec `cargo tree -p player`.
- Rapier est ajouté une seule fois, par `SimulationPlugin`.
- Le module `engine_runtime::spike` est temporaire. Il contient la scène codée en dur du spike M0 et disparaît à M1, quand les scènes sont lues depuis le projet.

## Mise à jour du 2026-11-30

- `engine-core` existe : schéma de scène, composants typés, validation, écriture atomique, fichier projet.
- Le module `spike` est supprimé. Le runtime charge la scène principale du projet.
- Deux crates ajoutées pour Studio (ADR 0004) : `engine-editor-api` (session d'éditeur, sans unsafe hors du handle de vue) et `engine-ffi` (ABI C).
- `bevy_winit` n'est plus une feature commune : seuls `player` et `engine-editor` l'activent.
- `engine-editor` (egui) est gelé et sera supprimé à la fin de M2.
- `engine-platform`, cité par le document Studio, n'est pas créée : elle n'aurait aucun code aujourd'hui.
