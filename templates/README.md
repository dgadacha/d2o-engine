# Templates

Each folder is one template of the New Project window.

```text
<id>/
  template.json    what the window shows, and what the template needs
  preview.png      optional picture of the real scene
  project/         the project copied to create a new one (absent while "comingSoon")
    project.json
    scenes/
    assets/
    LICENSES/
```

`template.json`:

| Field | Meaning |
| --- | --- |
| `schemaVersion` | format of this file, 1 today |
| `id` | stable identifier, equal to the folder name |
| `name`, `description`, `category` | shown on the card |
| `version` | version of the template, recorded in the projects made from it |
| `availability` | `available`, or `comingSoon` for a card that cannot be chosen |
| `order` | position in the window |
| `symbol` | SF Symbol shown when there is no preview |
| `preview` | picture, relative to the template folder |
| `requires.sceneSchemaVersion` | newest scene format the template uses |
| `startScene` | scene opened first, relative to `project/`; equal to `mainScene` of its `project.json` |
| `licenses` | name, file relative to `project/`, and what it covers |

Paths are relative and stay inside the template. A template is data: the engine has no code that knows a template by name. Studio validates every template at launch and leaves out the ones that fail, with the reason in its log.

Scenes are stored exactly as Save writes them (`cargo test -p engine-core shipped`).

## Scènes des templates de gameplay

`tools/gen_templates.py` écrit les scènes de First Person (et des suivants) : ce sont des données, faites des composants génériques du moteur, avec des identifiants dérivés des noms pour que le script redonne les mêmes fichiers. Les valeurs par défaut d'un composant, celles du preset Modern par exemple, sont demandées au moteur (`cargo run -p engine-core --example catalog`) et jamais recopiées dans le script. Après l'avoir lancé, remettre les scènes en forme canonique avec `D2O_REWRITE_SCENES=1 cargo test -p engine-core shipped`.

L'aperçu d'un template est une image de sa vraie scène : `cargo run -p player -- --project templates/<id>/project --smoke-frames 120 --screenshot <fichier>`, réduite à 640 × 360.
