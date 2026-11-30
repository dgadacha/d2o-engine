# ADR 0006 — Mode Play, comportements natifs et export

Date : 2026-11-30. Statut : accepté. Premier incrément (B1) du plan de `docs/NATIVE_BEHAVIORS.md`.

## Play : un monde séparé dans le même processus

Play crée une seconde application Bevy à partir d'une copie de la scène telle qu'elle est, sauvée ou non, avec la simulation et les comportements. Le viewport lui est remis : le monde d'édition lâche la surface, le monde de jeu la prend. Stop détruit le monde de jeu et rend le viewport.

- Le monde d'édition n'est jamais touché par le jeu. Stop n'a donc rien à restaurer.
- Pendant le jeu, seul le monde affiché avance ; le monde d'édition est au repos.
- Les commandes d'édition, annuler et rétablir sont refusés avec un message tant que le jeu tourne.
- Play est refusé, sans rien changer, si la scène n'a pas de caméra active.
- Pause fige le temps virtuel du jeu ; l'image continue d'être dessinée. La reprise ne rejoue pas le temps passé en pause.

C'était un essai, avec un repli prévu (fermer la session d'édition pendant Play). L'essai a réussi : 20 cycles Play/Stop avec le viewport sans erreur, mémoire stable d'un cycle à l'autre, Play en 250 à 310 ms. Coût : le monde de jeu ajoute de l'ordre de 100 à 200 Mo pendant qu'il tourne, puisque deux mondes et deux périphériques graphiques coexistent. Le repli n'est pas implémenté.

## Comportements : des composants comme les autres

- Un comportement est un composant de la table `components` de l'objet. Pas de liste `behaviors` séparée : le format, les commandes, l'inspecteur et la sauvegarde existants servent tels quels. Conséquence : un seul exemplaire d'un comportement par objet.
- **Activation.** La clé réservée `enabled` dans les données d'un composant. `false` : le comportement garde ses réglages et n'existe pas dans le jeu. Absente : activé.
- **Registre.** Le catalogue de `engine-core` porte maintenant, pour chaque composant : identifiant stable (`d2o.health`), version, s'il est un comportement, synonymes de recherche, valeurs de jeu affichables, événements et actions avec leurs paramètres. C'est la seule source ; Studio le reçoit en JSON (catalogue version 2).
- **Données et état séparés.** `HealthData` (sérialisable, dans `engine-core`) décrit le réglage. `Health` (composant ECS, dans `engine-runtime/src/behaviors`) porte l'état du jeu : vie courante, invulnérabilité restante, mort. Rien de cet état n'est écrit dans la scène.
- **Personne ne modifie la vie directement.** Les autres comportements envoient `DamageRequest`, `HealRequest` ou `ReviveRequest`. Un seul système les applique, au pas fixe, dans l'ordre reçu, et annonce ce qui s'est réellement passé : `DamageApplied`, `Healed`, `Died`. `Died` part une fois par vie.
- **Valeurs en direct.** `d2o_play_values_json` rend, par objet, la position et l'état des comportements. Studio le lit quatre fois par seconde pendant Play et l'inspecteur affiche la vie courante.

Les événements et actions de Health sont déclarés dans le registre mais rien ne permet encore de les relier dans Studio : c'est l'objet de B3.

## Export

`Export Game…` assemble une application autonome :

```text
Game.app/Contents/
  Info.plist
  MacOS/<nom>            le runtime (binaire player)
  Resources/project/     project.json, scènes, assets, licences
```

- Le runtime est le binaire `player`, embarqué dans Studio (`Contents/Resources/Runtime/player`). Lancé sans argument, il joue le projet rangé à côté de lui. Aucun code de Studio ni de l'éditeur dans le jeu.
- L'export lit les fichiers du projet : Studio propose de sauver d'abord.
- L'application est assemblée à côté de la destination puis déplacée. Une destination existante n'est remplacée que si c'est un jeu exporté par Studio.
- Signature ad hoc : le jeu tourne sur ce Mac. Pas de Developer ID, pas de notarisation.
- Seul un Studio construit en release embarque le runtime ; un build debug dit qu'il ne peut pas exporter.

## ABI version 4

`d2o_play_start`, `d2o_play_stop`, `d2o_play_set_paused`, `d2o_play_values_json`, et l'état de lecture dans `D2OEditorState`.

## Conséquences

- `D2O Studio.app` passe de 76 à 134 Mio : le runtime en pèse 53. La cible de 100 Mo est dépassée.
- Un jeu exporté vide pèse 53 Mio, pour une cible « ambitieuse » de 30 Mo.

## Mise à jour du 2026-11-30 — entrées de jeu et premier contrôleur (B2a)

- **Un seul chemin d'entrée.** Les comportements lisent les ressources d'entrée de Bevy. Dans un jeu exporté la fenêtre les remplit ; dans Studio, l'ABI (version 5) y écrit les mêmes messages clavier et souris ; les tests font pareil.
- **Touches par position.** Studio envoie le code de touche physique de macOS. W A S D et Z Q S D sont les mêmes codes. Maj et Contrôle arrivent par les changements de modificateurs, pas par des événements de touche ; les répétitions ne sont pas envoyées.
- **Capture du pointeur.** Un comportement la demande (la caméra à la première personne), l'hôte l'accorde. Dans Studio : un clic dans le viewport pendant Play. Rendue par Échap, Stop, Pause, perte du focus, changement d'application, fermeture, erreur du moteur. Tant qu'elle n'est pas accordée, la souris ne tourne pas la vue.
- **Intention, pas déplacement.** Player Input écrit une intention (direction, sprint, saut). Character Motor est le seul à déplacer l'objet, par le contrôleur de personnage de Rapier, au pas fixe. Une IA écrira la même intention.
- **Image et pas fixe.** L'intention est lue avant les pas de simulation de l'image ; un saut reste valable 0,15 s pour ne pas se perdre entre deux pas ; entre deux pas l'objet est dessiné à une position intermédiaire, remise à la position exacte avant chaque pas. Vérifié de 20 à 240 images par seconde : même hauteur de saut, même vitesse, même position finale.
- **Le moteur garde la vitesse demandée contre un obstacle.** La réduire à la vitesse atteinte empêchait de franchir le bord d'une marche. La vitesse affichée est celle réellement atteinte.
- **Références d'objets.** Nouveau type de propriété dans le catalogue. Une référence interne à un groupe dupliqué suit la copie. Une cible supprimée ne rend pas la scène invalide : l'inspecteur la montre manquante et Play est refusé avec un message.
- **Conflits.** Le catalogue déclare les composants qui ne cohabitent pas (Character Motor et Rigid Body) ; l'ajout est refusé avec la marche à suivre.
- **Pas de poussée vers le bas au sol.** Le maintien au sol dans les pentes et les marches est laissé au contrôleur (`snap_to_ground`). Une poussée supplémentaire lui faisait perdre un pas de déplacement de temps en temps.
