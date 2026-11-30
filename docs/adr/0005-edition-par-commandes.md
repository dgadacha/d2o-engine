# ADR 0005 — Édition par commandes sur un document de scène

Date : 2026-11-30. Statut : accepté.

## Contexte

M2 rend la scène éditable depuis Studio. Le document Studio demande que Rust soit la source de vérité, que toute mutation passe par une commande validée, un historique transactionnel et une sauvegarde atomique.

## Décision

- **Le document de scène est la vérité, pas le monde ECS.** La session d'éditeur possède un `SceneEditor` (`engine-core`) : la scène telle qu'elle sera écrite sur disque, son historique et son état « modifié ». Les entités n'en sont qu'un affichage.
- **Toute modification est une commande** (`engine-core/src/commands.rs`). Un groupe de commandes s'applique sur une copie, la copie est validée en entier, puis elle remplace le document. Un échec ne laisse rien à moitié fait, et la validation existante refuse les cycles et les valeurs invalides sans code en plus.
- **Une commande ne porte que ce qui change.** Changer la position en X envoie `["position", "0"]` et un nombre. L'inspecteur affiche des valeurs arrondies et des angles calculés depuis un quaternion : renvoyer un Transform entier abîmerait les valeurs non touchées. La rotation se modifie angle par angle par la propriété `rotationDegrees`, que le moteur applique au quaternion en pleine précision.
- **Les nombres gardent leur écriture.** `serde_json::to_value` élargit un `f32` en `f64` : `0.1` deviendrait `0.10000000149011612` dans le fichier. `components::to_value` passe par le texte.
- **Annuler garde des copies de la scène**, pas des commandes inverses : 200 étapes au plus, budget de mémoire borné. Simple et sans cas particulier ; à revoir si les scènes deviennent grandes.
- **Après chaque changement, le monde est reconstruit depuis le document** (`respawn_scene`), et Studio relit toute la scène. Mesuré : 0,6 ms à 9 objets, 60 ms à 1000. Les deltas attendront une mesure qui les exige.
- **Le viewport d'édition ne simule plus.** La session d'éditeur n'ajoute pas `SimulationPlugin` : un corps dynamique reste où le document le place. Sans cela le monde s'écartait du document dès la première seconde et le picking comme les gizmos visaient des objets ailleurs que dans le fichier. La physique reviendra dans le mode Play, sur un monde séparé. Cette décision remplace le point « la physique tourne dans le viewport d'édition » de l'ADR 0004.
- **Un glisser de gizmo ne touche que les entités** ; le document reçoit une seule commande au relâchement. Échap remet les entités en place.
- **Picking fait maison**, par rayon contre la boîte englobante de chaque maillage. `bevy_picking` n'est pas dans le graphe ; l'ajouter aurait changé les features de Bevy pour un besoin que quarante lignes couvrent. Limite : la boîte, pas les triangles.
- **Le catalogue des composants vient du moteur** (`engine-core/src/catalog.rs`, `d2o_catalog_json`) : nom, catégorie, description, valeurs par défaut, dépendances, et la façon d'éditer chaque propriété. L'inspecteur et Add Component en sont construits. Un nouveau composant du moteur apparaît dans Studio sans code Swift.
- **ABI version 3.** `d2o_scene_execute` (un groupe de commandes, une étape), `d2o_scene_undo`, `d2o_scene_redo`, `d2o_scene_save`, sélection, outils, `d2o_editor_state`. Cette dernière est lue après chaque image : quelques compteurs, qui disent à Studio quoi relire. Le résultat d'une commande porte la révision et Studio relit aussitôt, sans attendre un timer.
- **Raccourcis.** ⌘Z dans un champ de texte annule le texte, pas la scène. Q, W, E, R, F et Suppr sont traités par le viewport quand il a le clavier, jamais comme raccourcis de menu.

## Conséquences

- L'ancien éditeur egui (`crates/engine-editor`) et `bevy_egui` sont supprimés.
- Le mode Play devra créer son propre monde depuis un instantané du document : le monde d'édition n'a plus de simulation à mettre en pause.
- `engine-core` dépend de `glam`, à la même version que Bevy, pour garder la place d'un objet dans le monde quand il change de parent.
