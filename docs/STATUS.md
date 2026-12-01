# État des vérifications

Ce fichier ne liste que ce qui a été réellement exécuté. Ce qui n'a pas pu l'être est dit comme tel.

Machine : MacBook Pro Apple M3 Pro, macOS 26.6.2, écran intégré Retina 120 Hz, backend Metal. Outils : rustc 1.100.1, Xcode 26.2, Swift 6.2.3. Date : 2026-11-30.

## Commandes

Depuis la racine du dépôt :

| But | Commande |
| --- | --- |
| Construire D2O Studio (debug) | `scripts/build-studio.sh` |
| Construire D2O Studio (release) | `scripts/build-studio.sh release` |
| Lancer Studio | `open "dist/Hydro Studio.app"` |
| Ouvrir Studio sur l'exemple | `"dist/Hydro Studio.app/Contents/MacOS/HydroStudio" --project examples/basic-scene` |
| Auto-test de Studio | `"dist/Hydro Studio.app/Contents/MacOS/HydroStudio" --project examples/basic-scene --self-test "$PWD/artifacts/studio-selftest.json"` |
| Tests Swift | `scripts/build-studio.sh test` |
| Tests Rust | `cargo test --workspace` |
| Mémoire de Studio par catégorie | `scripts/measure-memory.sh [projet]` |
| Runtime seul | `cargo run -p player` |
| Test de fumée du runtime | `cargo run -p player -- --smoke-frames 240 --screenshot artifacts/player.png` |

## Exécuté sur macOS ARM64

| Vérification | Résultat |
| --- | --- |
| `cargo fmt --all --check` | OK |
| `cargo clippy --workspace --all-targets --locked -- -D warnings` | OK, aucun avertissement |
| `cargo test --workspace --locked` | 215 tests, 215 réussis (2026-12-01, après le recentrage) |
| Tests Swift (`scripts/build-studio.sh test`) | 85 tests, 85 réussis (2026-12-01, après le recentrage) |
| CI du commit `1d674eb` (B5a) | macOS ARM64 et Windows x64 : succès |
| Auto-test de Studio, release, `examples/basic-scene` | 134 contrôles sur 134 (2026-12-01, après le recentrage : les 13 contrôles de Third Person et Top Down sont coupés). Passe de référence juste avant, même code moins le recentrage : 145 sur 147, les deux échecs avec Studio hors du premier plan au départ (fenêtre masquée, palette non ouverte). Les passes faites pendant que le Mac est utilisé échouent ainsi, ce que le test relève lui-même. |
| Auto-test de Studio, release, `benchmarks/cubes-1000` | 60 sur 61 : la palette ne s'est pas ouverte, Studio n'étant plus l'application active (voir les limites). Les contrôles d'édition propres à l'exemple y sont sautés. |
| `git status` sur `examples/`, `benchmarks/`, `templates/` après les passes | propre : l'auto-test n'édite que des copies temporaires |
| Scènes livrées dans la forme exacte de Save (test `shipped_scenes_are_stored_as_save_writes_them`) | OK après réécriture : ouvrir puis sauver ne réordonne plus rien |
| Test de fumée du player sur `examples/basic-scene` et sur `templates/empty-3d/project` | 4 contrôles sur 4 chacun |
| Phase 1, salle construite à la main par l'utilisateur depuis Empty 3D (2026-12-01) | Réussie. Fenêtre New Project : seules Empty 3D et First Person sélectionnables, les quatre autres en Coming Soon. Sol et quatre murs en cubes (saisie dans l'inspecteur, ⌘D, Rename), caméra et soleil réglés, gemme `.glb` importée puis ajoutée à la scène, Play et Stop, sauvegarde, fermeture et réouverture identiques, export puis lancement de `Salle.app` par double-clic dans le Finder : aucun avertissement de macOS, même image, ⌘Q quitte. L'utilisateur n'a signalé aucune gêne. |
| Color grisé pour un modèle (2026-12-01) | Règle de catalogue `enabledBy` avec `present` (catalogue version 7). Tests : 216 Rust, 86 Swift, dont la règle seule et le vrai catalogue du moteur. Vérifié à l'écran par l'utilisateur : Color grisé sur la gemme avec son explication, actif sur un mur. CI de `a6d1d63` verte (macOS et Windows). Auto-test de référence sur `a6d1d63`, deux passes : 131 puis 133 sur 134. Échecs tous avec Studio hors du premier plan (fenêtre masquée : image du viewport noire ; touches relâchées à la perte du focus pendant le sprint et l'accroupi), le Mac étant utilisé pendant les passes. |
| Retours de l'essai de P2b (2026-12-01, non commité) | Corrigés : un texte montré par le même événement qu'End Game restait caché à 120 Hz (End Game passe au pas fixe, test qui reproduisait le cas) ; un champ tapé sans Entrée était perdu au Play ou au Save (Play et Save valident d'abord le champ en cours). Essayé à nouveau par l'utilisateur, tout fonctionne. Ajouts demandés : liaisons d'un événement réordonnées (flèches au survol, clic droit, un Undo) ; titres des blocs dépliables cliquables ; Group (⌘G, menu Object et clic droit) qui range la sélection sous un objet vide sans rien déplacer, renommé aussitôt dans la liste ; une icône par rôle dans la liste (personnage, texte, viseur, Game Flow, santé, zones…, dossier pour un objet vide qui a des enfants). Tests : 229 Rust, 91 Swift. Auto-test : 138 sur 138. |
| Fin de partie et redémarrage, P2b (2026-12-01, non commité) | Game Flow (catalogue version 10) : End Game coupe la boucle fixe et la souris, l'image et l'interface continuent ; Restart recrée la scène depuis le document pendant Update, avant que Rapier oublie les anciens corps en PostUpdate. Tests : 228 Rust (dont 4 sur Game Flow : gel avec images qui continuent, redémarrage avec mêmes identifiants et autant de colliders qu'au départ, seconde demande ignorée et délai tenu par la Pause, porteur détruit), 87 Swift. Auto-test : 138 sur 138 ; la mort du mannequin fige la partie par une liaison, puis Restart (2 s) le rend vivant, « HP 100 » affiché. Play à 247 ms. |
| Interface de jeu, P2a (2026-12-01, non commité) | UI Text et Crosshair (catalogue version 9), features Bevy `bevy_ui`, `bevy_ui_render`, `bevy_text`, `default_font`, coupées dans le monde d'édition. Tests : 224 Rust (dont 6 sur l'interface : valeur suivie, Show et Hide, valeur absente, objet inactif, nœuds supprimés avec l'objet), 87 Swift (champs Text et Value, valeurs proposées). Player sur une copie du template First Person : texte et viseur dessinés, nets sur Retina. Auto-test : 136 sur 136, dont « a UI Text shows the health of the dummy as it changes » (HP 75 après un tir) ; capture du moteur dans Studio (`artifacts/studio-combat-game.png`) : texte en bas à gauche à 24 pt, viseur au centre exact du viewport. Première passe à 130 sur 136 avec la fenêtre masquée (Play à 1055 ms) : A/B le même jour, Mac au repos, avec et sans l'interface dans le monde de jeu : Play 326 contre 248 ms, mémoire avant les cycles 723 contre 705 Mio, écart du même ordre que le bruit entre deux passes. Sans les plugins de sprites, Play plante : `bevy_ui` en a besoin. Essayé par l'utilisateur dans Studio le même jour (projet Test FPS : Crosshair, UI Text « AMMO {value} » sur Weapon › Ammo en bas à gauche) : tout fonctionne. |
| Presets réduits à Modern (2026-12-01) | Option de choix `comingSoon` (catalogue version 8), refus par le moteur. Tests : 218 Rust, 86 Swift. Auto-test : 129 sur 135, les trois contrôles des presets réussis (Arena refusé avec sa raison, Custom, retour à Modern avec Undo) ; les six échecs avec la fenêtre invisible dès le lancement (écran verrouillé ou fenêtre couverte). Menu vérifié à l'écran par l'utilisateur : quatre presets grisés « Coming Soon », Modern sélectionnable. |

Tests Rust par crate : `engine-core` 48 (format de scène, commandes, historique, catalogue, écriture atomique, activation des comportements), `engine-runtime` 43 (Health ; le personnage dans un vrai monde physique : marche, sprint, diagonale, saut, marches, pentes, murs, capteurs, cadence d'affichage de 20 à 240 Hz ; caméra à la première personne), `engine-scripting` 7, `engine-editor-api` 12 (caméra, géométrie du picking et des gizmos), `engine-ffi` 6.

Tests Swift du pont, contre la vraie bibliothèque Rust : catalogue, édition puis annulation et rétablissement, transaction refusée sans effet, sauvegarde puis réouverture identique, nombres écrits sans bruit (`0.1` reste `0.1`), sélection et outils, 50 éditions puis 50 annulations sans objet en trop.

### Ce que couvre l'auto-test de Studio

L'application pilote ses vraies fenêtres par les mêmes commandes que l'utilisateur, puis quitte avec un code d'erreur si un contrôle échoue. Il utilise ses propres réglages (`com.deedoolabs.d2o.studio.selftest`) et ne touche pas aux récents de l'utilisateur.

Viewport (M0) : calque Metal, géométrie après chaque resize, resize continu, souris et molette, image présentée, 20 cycles détacher/attacher, minimisation, plein écran, coût par image.

Shell (M1) :

1. Studio est l'application active ;
2. le navigateur liste les objets que le moteur annonce, à la même révision de scène ;
3. sélectionner un objet alimente l'inspecteur ; la fenêtre porte le nom du projet et de la scène ;
4. à 1024 × 640, chaque panneau garde sa taille minimale, sans chevauchement, et le viewport reste au moins à 320 × 240 ;
5. chaque panneau se masque et revient à sa taille par sa commande, dont le titre passe de « Hide » à « Show » ;
6. masquer des panneaux ne recrée jamais la surface du viewport ;
7. chaque commande du registre a un élément de menu et inversement ; aucun raccourci en double ; l'activation du menu suit la commande ;
8. la palette trouve et exécute une commande, sélectionne un objet de la scène, n'affiche rien pour une recherche absurde ;
9. apparence sombre, claire, système ;
10. Tab sort du viewport (filtre, liste des objets) et y revient ;
11. fermer le projet affiche Welcome avec le projet en tête des récents ; la mise en page (panneau masqué, largeur) est restaurée à la réouverture ;
12. New Project ouvre sa feuille, Settings ouvre sa fenêtre ;
13. un dossier sans `project.json` est refusé avec un message, le projet ouvert reste ouvert ;
14. un projet est créé depuis le template embarqué et s'ouvre ; recréer au même endroit est refusé ;
15. un récent dont le dossier a disparu reste listé, marqué indisponible ;
16. un projet dont la scène est refusée par le moteur, ouvert alors qu'un autre est ouvert : message, retour à Welcome, jamais zéro fenêtre ;
17. fermer la fenêtre du projet comme l'utilisateur (`performClose`) ferme le projet et affiche Welcome ;
18. créer un projet avec la feuille New Project ouverte ferme la feuille et Welcome.

Édition (M2), dans une copie temporaire du projet :

19. un edit (commande, reconstruction du monde, nouvel instantané) prend moins de 100 ms ; annuler chaque étape rend la scène non modifiée ;
20. New Cube crée et sélectionne l'objet ; la fenêtre marque la scène modifiée et le menu affiche « Undo New Cube » ;
21. renommer, changer un seul axe de position et un seul angle de rotation, sans toucher aux autres valeurs ;
22. une valeur invalide est refusée avec sa raison, la scène ne change pas ;
23. Add Component ajoute aussi ce dont le composant a besoin ; retirer un composant nécessaire est refusé ;
24. dupliquer, supprimer, annuler, rétablir ;
25. changer de parent, refus d'un cycle, Move to Root, Move Up ;
26. un edit sur deux objets sélectionnés forme une seule étape d'annulation ;
27. un clic dans le viewport sélectionne l'objet sous le pointeur ; un clic dans le vide désélectionne ;
28. glisser une poignée de déplacement bouge l'objet sur cet axe seul, en une étape ; Échap abandonne le glisser ; la caméra ne tourne pas pendant ce temps ;
29. Q, W, E, R changent d'outil dans le viewport et restent du texte dans un champ ; ⌘Z y annule le texte ;
30. un modèle `.glb` est copié dans le projet et placé dans la scène ; un autre format est refusé avec une explication ;
31. Save écrit le fichier et retire la marque de modification ;
32. fermer avec des modifications pose la question ; Cancel garde tout, Don't Save jette le changement, Save sauve avant de fermer ;
33. **gate de M2** : la scène rouverte est exactement celle qui a été sauvée, avec la hiérarchie, le modèle GLB et un composant inconnu de Studio ;
34. les templates embarqués sont tous valides ; exactement Empty 3D et First Person sont disponibles, les quatre autres annoncés sans être sélectionnables ; le projet créé garde la trace de son template et ne contient pas de `template.json` ;
35. **Play** : le jeu démarre en moins d'une seconde dans le même viewport ; la fenêtre l'indique, les commandes d'édition sont coupées ;
36. le jeu simule (un corps tombe) et fait vivre Health avec la valeur réglée dans l'éditeur, non sauvée ; la scène éditée ne bouge pas ;
37. l'image du jeu vient de la caméra de la scène ; un edit tenté pendant le jeu est refusé avec sa raison ;
38. Pause fige la simulation et continue de dessiner ; Resume reprend ; Stop rend le viewport et la scène est identique, historique compris ;
39. Play sans caméra active est refusé avec quoi faire ; 20 cycles Play/Stop sans erreur, mémoire stable ; fermer le projet pendant le jeu arrête le jeu ;
40. **Export** : `Export Game` sauve la scène, construit une application ; déplacée ailleurs et lancée, elle charge la scène, simule, et porte Health avec la valeur réglée ;
41. **First Person** : un projet créé depuis le template s'ouvre avec son joueur sélectionné ; en Play le jeu prend le clavier et demande le pointeur ;
42. par de vrais événements envoyés au viewport, sur le First Person Controller en preset Modern : W avance à 5 m/s, Maj sprinte à 7,5 m/s, C accroupit à 2 m/s et le relâcher relève, Espace saute de 0,74 m (0,76 attendu, lu toutes les 20 ms) et le joueur retombe ;
43. un clic capture le pointeur et la souris tourne la vue (un quart de tour, puis W part dans la nouvelle direction) ; Échap rend le pointeur et relâche les touches ; Stop le rend aussi ;
44. choisir un preset annoncé « Coming Soon » (Arena) est refusé sans rien changer ; revenir à Modern écrit ses valeurs et garde la caméra, un seul Undo rend les anciennes ; une valeur changée à la main passe le preset sur Custom ; cette vitesse est celle du jeu au Play suivant ; Play est refusé si la caméra du contrôleur a été supprimée.

Dernière passe : 134 contrôles sur 134, build release, 2026-12-01. Cette liste numérotée date de B2a ; les contrôles ajoutés depuis sont décrits avec chaque lot dans les limites ci-dessous.

Images produites dans `artifacts/` et regardées : viewport (scène éclairée avec ombres), viewport avec grille, contour de sélection et poignées de déplacement, workspace en sombre et en clair, inspecteur éditable et onglet Assets, Welcome avec l'icône, feuille New Project, Settings, palette.

## Mesures (release)

| Mesure | Valeur | Cible |
| --- | --- | --- |
| Coût de `tick` sur le thread principal, médiane | 0,9 ms (8 objets), 0,9 à 1,1 ms (1000 cubes) | — |
| Coût de `tick`, p95 | 1,4 à 1,9 ms | moitié d'une image : 4,2 ms |
| Coût de `tick` à la dernière passe (B2a) | médiane 2,5 ms, p95 2,9 ms : plus haut que les 0,9 ms habituels, non expliqué, à remesurer Mac au repos | — |
| Coût de `tick`, pire des 240 dernières images | 1,6 à 6,0 ms | 8,33 ms à 120 Hz |
| Cadence | 114 à 122 ticks/s sur un écran 120 Hz | — |
| Un edit de bout en bout, 9 objets | médiane 0,6 ms, pire 1,8 ms | < 100 ms |
| Un edit de bout en bout, 1002 objets | médiane 60 à 64 ms, pire 73 à 79 ms | < 100 ms |
| Ouverture d'un projet (création de la session) | 38 à 52 ms | — |
| Créer un projet depuis Empty 3D et l'ouvrir | 420 ms | < 10 s |
| Première image après l'attache du viewport | 118 à 135 ms | — |
| Play : du clic à la première image du jeu | 200 à 310 ms ; 254 à 326 ms avec l'interface de jeu (P2a), environ 80 ms de plus | < 1 s |
| Export d'un jeu | 240 à 260 ms | — |
| Jeu exporté (scène d'exemple) | 53 Mio ; 62 Mio avec l'interface de jeu (P2a) | runtime vide < 30 Mo |
| `D2O Studio.app` | 134 Mio, dont 53 de runtime ; `Hydro Studio.app` 159 Mo avec l'interface de jeu (P2a), binaire 100,5 Mo au lieu de 85,3, player 65,6 Mo au lieu de 56,4 | < 100 Mo |
| Empreinte mémoire au repos, Studio ouvert sur l'exemple | 348 Mo | < 300 Mo |

**Un edit sur 1000 objets est proche de la limite.** Après chaque commande, le monde est reconstruit en entier depuis le document et Studio relit toute la scène. C'est simple et sûr ; à 1000 objets cela coûte 60 ms. Il faudra ne reconstruire que ce qui a changé avant de viser des scènes plus grandes.

**Thread principal.** Le viewport est en présentation sans synchronisation verticale (`PresentMode::AutoNoVsync`) : la cadence est celle du display link qui appelle `tick`. Avant ce réglage, le p95 était autour de 7 ms.

**Mémoire sur 60 cycles Play/Stop** (auto-test, release) : 787 Mio avant, 815 après 20 cycles, 778 après 40, 805 après 60. Un plateau avec un bruit d'environ 20 Mio, pas une pente : pas de fuite du monde de jeu. Le seuil de 5 % du contrôle est proche de ce bruit et a échoué une fois (754,6 → 796,9).

**Mémoire.** Au repos, Studio ouvert sur l'exemple : 348 Mo à la fin de B1, comme après M1 (343 à 349). Pendant Play, l'auto-test relève un pic de 110 à 200 Mio au-dessus de l'éditeur seul : deux mondes coexistent.

**Deux régimes de mémoire, cause inconnue.** Pendant M2, la même mesure a donné 535 à 595 Mo, et le build de M1 reconstruit donnait alors 523 à 621 Mo : M2 n'était pas en cause. J'avais supposé que deux écrans externes en étaient la raison. C'est contredit : les 348 Mo de la fin de B1 ont été mesurés avec ces deux écrans toujours branchés. Il existe donc deux régimes, autour de 350 et de 550 Mo, et je ne sais pas ce qui fait passer de l'un à l'autre.

Essais de M1 sur la mémoire, écran intégré seul : ombres de l'éditeur à 1024 au lieu de 2048, de 395 à 337 Mo (reproductible, retenu). Les essais sur le MSAA et l'échelle de rendu ne sont pas concluants : je n'ai pas vérifié que ces réglages étaient appliqués, et deux résultats se contredisent. Environ 195 Mo de mémoire graphique restent d'origine non identifiée.

## Non exécuté

- **Clics réels dans l'interface.** L'auto-test passe par les commandes et les modèles. Personne n'a cliqué sur un bouton de la barre d'outils, un élément de menu, une ligne des récents ou le bouton Create. Les raccourcis clavier ne sont pas frappés : seule leur présence et leur unicité dans les menus sont vérifiées.
- **VoiceOver, Full Keyboard Access, Increase Contrast, Reduce Motion** : libellés et réglages écrits, aucun essai.
- **Trackpad** (pincement, défilement à deux doigts) : code présent, aucun événement réel.
- **Second écran** et changement d'écran.
- **Déplacement des séparateurs à la souris** : les positions sont posées par le test, pas glissées.
- **Barre d'outils** : sur les images des fenêtres, ses boutons apparaissent comme des pastilles blanches (le matériau du système n'est pas rendu hors écran). Leurs icônes et leur position n'ont pas été vues.
- **Déchirement de l'image** : la présentation sans synchronisation verticale n'est validée que par des chiffres.
- **Aspect du viewport à côté des panneaux** : les images des fenêtres ne contiennent pas le rendu Metal ; il est vérifié à part.
- **Play/Stop** : n'existe pas encore (M3).
- **Windows** : aucune exécution locale. La CI y compile et y teste le code Rust, dans un job allégé et non bloquant depuis le 2026-11-30 (ADR 0003) : un échec Windows ne met plus `main` au rouge, il faut donc regarder ce job de temps en temps.
- **CI de M2** : rien de M2 n'a encore tourné en CI, ni le correctif de l'échec de M1.
- **Glisser-déposer** dans le navigateur (changer de parent) et depuis le Finder vers Assets : le code existe, seules les commandes qu'il déclenche sont testées.
- **Renommage en ligne** dans le navigateur, sélecteur de couleur, popover Add Component, menus contextuels : écrits, jamais manipulés.
- **Poignées de rotation et d'échelle** : la géométrie est testée et elles partagent le code du déplacement, mais seul le déplacement a été glissé de bout en bout.
- **Mémoire de M2 avec l'écran intégré seul.**
- **Clic réel sur une ligne du navigateur.** Les lignes sont aussi des sources de glisser-déposer ; je n'ai pas vérifié qu'un simple clic sélectionne toujours.
- **Image qui suit un edit.** Le monde est recréé : je n'ai pas regardé si un modèle GLB disparaît une image le temps d'être rechargé, ni si les poignées sautent.
- **Mémoire de l'historique** après de nombreux edits sur une grande scène : bornée par calcul (128 Mo estimés), pas mesurée.

### À vérifier à la main

0. Lancer `scripts/measure-memory.sh` à plusieurs moments de la journée et noter ce qui diffère quand la mesure passe de 350 à 550 Mo.
1. `open "dist/Hydro Studio.app"` : Welcome apparaît avec l'icône. Créer un projet avec New Project…, puis le rouvrir depuis les récents par double-clic.
2. Regarder la barre d'outils : trois boutons aux icônes lisibles. Cliquer chacun, puis chaque élément des menus File et View.
3. ⌘K, taper quelques lettres, flèches haut et bas, Entrée, Échap.
4. ⌘0, ⌥⌘0, ⇧⌘Y, ⇧⌘N, ⌘O, ⇧⌘W, ⌘,.
5. Glisser les séparateurs jusqu'à leurs butées ; réduire la fenêtre au minimum.
6. Glisser dans le viewport, clic droit glissé, molette, pincement. Regarder s'il y a du déchirement pendant l'orbite, le resize et en plein écran.
7. VoiceOver sur le navigateur et l'inspecteur ; Full Keyboard Access avec Tab.
8. Apparence claire et sombre depuis Settings.
9. Déplacer la fenêtre sur un autre écran.
10. Édition : glisser un objet sur un autre dans le navigateur, renommer avec Rename, changer une couleur, Add Component, menu contextuel.
11. Outils : W, E, R puis glisser chaque poignée ; Échap pendant un glisser ; F pour cadrer ; cliquer un objet, puis le vide.
12. Déposer un `.glb` du Finder sur l'onglet Assets, puis double-cliquer dessus.
13. Play (⌘R), Pause, Resume, Stop (⌘.) ; ajouter Health à un objet, le décocher, le recocher ; regarder la valeur « Current » pendant Play.
14. ~~File > Export Game…, puis double-cliquer sur l'application exportée.~~ Fait par l'utilisateur le 2026-12-01 (phase 1) : lancée depuis le Finder sans avertissement, ⌘Q quitte.
15. Laisser le Mac au repos pendant une passe complète de l'auto-test.
16. Fait par l'utilisateur le 2026-12-01 (essai guidé, preset Modern) : déplacement, sens vertical de la souris, rampe, marche, muret, porte, tunnel accroupi ; arme en Aim Camera sur une caisse avec Health et Death Action (dégâts, disparition, tir continu, R, caisse rendue au Stop) : tout fonctionne. Reste de la liste d'origine : **First Person** : créer un projet First Person, ⌘R, cliquer dans le viewport pour capturer la souris. Vérifier : le sens vertical de la souris (seul l'horizontal est testé), la fluidité à 120 Hz, ZQSD sur un clavier français, la rampe, la marche, le muret à sauter, la porte, le tunnel bas à passer accroupi (C), puis les quatre autres presets depuis l'inspecteur. Échap doit rendre le curseur.
17. Exporter ce projet et le lancer par double-clic : capture de la souris au clic, Échap, puis ⌘Q pour quitter.

## Anomalies et limites connues

- **Mémoire au-dessus du budget**, et mesure de M2 à refaire sans écran externe. Voir les mesures.
- **Un edit sur 1000 objets coûte 60 à 80 ms** : reconstruction complète du monde et relecture complète de la scène.
- **L'auto-test exige que Studio reste l'application active.** Sinon la palette et la capture échouent : c'est ce qui a fait échouer un contrôle de palette sur une passe à 1000 cubes.
- **Le viewport d'édition ne simule plus rien** (ADR 0005) : un corps dynamique reste où le document le place. La simulation tourne en mode Play.
- **Picking par boîte englobante**, pas par triangle : un clic près d'une sphère, dans sa boîte, la sélectionne. Les caméras, lumières et objets vides ne se sélectionnent que dans le navigateur.
- **Gizmos** : poignées par axe seulement. Pas de plan, pas d'échelle uniforme, pas d'aimantation, pas de vue orthographique, pas de mode vol.
- **Changer de parent garde la place dans le monde**, sauf sous un parent à échelle non uniforme et tourné, où le cisaillement est perdu.
- **Historique** : 200 étapes au plus, chacune gardant une copie de la scène, dans un budget estimé de 128 Mo. Une scène de 1000 objets garde donc une quarantaine d'étapes.
- **Champs numériques** : saisie au clavier seulement, pas de glisser pour ajuster, pas de reset par propriété (le reset est par composant).
- **Assets** : seuls les modèles `.glb` s'importent et servent. Images et sons sont listés s'ils sont dans le dossier, rien ne les utilise. Pas de miniatures, pas d'identifiant d'asset : une scène désigne un modèle par son chemin, donc renommer le fichier casse la référence.
- **Matériaux** : une couleur par objet. Pas de textures ni de matériau partagé.
- **Console** : absente. Le panneau du bas a Assets et Diagnostics.
- **Pas de sauvegarde automatique de récupération** ni de restauration après crash.
- **Play sur une grande scène** : non mesuré. Les contrôles de Play ne tournent que sur l'exemple.
- **Health** : la documentation du comportement est dans `docs/behaviors/health.md`. Les versions de composants sont déclarées, aucun code de migration n'existe encore.
- **Entrées** : clavier et souris seulement. La table des touches n'est pas modifiable dans Studio. Pas de manette. Le chemin des entrées par l'ABI n'est couvert que par l'auto-test local, pas par la CI.
- **Personnage** : pas de plateformes mobiles. L'accroupi existe dans le First Person Controller seulement.
- **First Person Controller** (`docs/behaviors/first-person-controller.md`) : cinq presets et Custom. Testé dans le moteur par 27 tests (vitesses de chaque preset, sauts, coyote time, buffer, bunny hop, élan d'Arena, accroupi sous un plafond bas, Kill Zone, marches, pentes, 30 à 144 images par seconde, effets caméra). Dans Studio, l'auto-test ne joue que le preset Modern. Les effets caméra (balancement, inclinaison, creux d'atterrissage, FOV en sprint) et la sensation des cinq presets n'ont jamais été regardés en jouant. L'inspecteur a été regardé sur une capture : menu Preset, Camera, section Movement ouverte, quatre sections repliées ; les libellés longs y sont tronqués (« Backward Mult… ») et le nom entier n'apparaît qu'en infobulle. Stamina, slide, dégâts de chute et prefabs n'existent pas. L'aperçu du template First Person date d'avant le tunnel bas.
- **Saccade du personnage, corrigée.** Deux passes d'auto-test avaient lu des vitesses anormales (3,10 m/s en sprint, 0,81 m/s en marche). Cause trouvée : au sol, le moteur poussait légèrement vers le bas à chaque pas, et le contrôleur physique perdait alors un pas entier de déplacement, deux à quatre fois en cinq secondes. La poussée est supprimée ; un test vérifie cinq secondes de marche sans aucun pas perdu, à quatre cadences d'affichage. Le saut lu à 0,76 m dans une passe debug n'est pas expliqué par ce défaut et n'a pas été reproduit.
- **Comportements** : Health, First Person Controller, Character Motor, Player Input, First Person Camera, Third Person Camera, Top Down Camera, Aim Controller, Score, Collectible, Timer, Death Action, Interactable, Weapon, Contact Damage, Kill Zone, Checkpoint. Fiches dans `docs/behaviors/`.
- **B5a : Follow Target** (2026-12-01). Moteur : 9 tests dans un vrai monde physique (vitesse et arrêt, rayon de détection, cible nommée, joueur le plus proche, cible morte puis rendue à la vie, cible disparue, vitesse plafonnée par le moteur, cadence d'affichage, valeur en direct). Mesures de horde en release (`--example horde`) : voir la fiche ; 100 poursuivants serrés coûtent 9 à 11 ms par pas. Pas de contrôle de l'auto-test de Studio pour ce comportement.
- **CI rouge sur `db0a65a`.** Le test Rust de l'accent ouvrait une vraie session d'éditeur, et sur la CI la boucle d'événements de macOS ne peut pas naître hors du fil principal (panique dans winit, macOS et Windows). Réécrit au niveau des outils de l'éditeur ; correctif local.
- **Hydro et palette native** (2026-12-01). Nom public Hydro (app, exécutable, identifiant, menus, accueil, logos), identifiants publics `hydro.*` avec lecture des anciens `d2o.*`, reprise des réglages de D2O Studio, jeux exportés au nouvel identifiant avec l'ancien marqueur reconnu. Interface aux couleurs sémantiques de macOS, accent choisi dans macOS, contour de sélection du viewport à cet accent (ABI 6). Tests : 205 Rust, 85 Swift, dont le contraste des tokens résolus en clair, sombre et contraste accru. Auto-test : 147 sur 147 sur l'écran intégré, après une passe à 144 sur 147 où des événements clavier et souris s'étaient perdus (le détail de ces trois contrôles ne dit pas l'état de la fenêtre). Captures avant et après regardées, y compris en contraste accru forcé dans l'app. Non vérifié : un accent système autre que le bleu par défaut, les réglages d'accessibilité réels du Mac, l'app lancée normalement (la reprise des réglages ne joue pas pendant l'auto-test). Écarts relevés sur les captures : l'accueil n'a plus deux fonds distincts, et le contour de sélection est presque du même bleu que l'axe Z. Les passes sur un écran externe à 60 Hz font échouer les contrôles de cadence : même résultat avec l'ancien B4, dû à l'écran.
- **B4 : Weapon, Contact Damage** (2026-12-01). Moteur : 11 tests dans un vrai monde physique (4 coups par seconde à 30, 60, 120 et 144 images par seconde, catégorie et source des dégâts, chargeur vidé puis rechargé seul, R, portée, mur, couches, Health d'un parent, tourelle tirée par une liaison, clic qui prend le pointeur sans tirer, visée par la caméra qui suit la vue, Contact Damage à l'entrée puis une fois par seconde aux quatre cadences, couche épargnée, valeurs en direct). Auto-test de Studio : 3 contrôles de vrais clics, dans un projet Top Down jusqu'au 2026-12-01, puis dans un projet Empty 3D où l'auto-test construit le joueur (un coup, 100 → 75 et 11 munitions, pointeur libre ; bouton maintenu jusqu'à la mort du mannequin ; scène intacte après Stop). Deux passes en release : 139 puis 143 sur 143 ; la première avec Studio hors du premier plan (« Studio active: false »), ce qui fait échouer les contrôles au clavier. Un défaut trouvé par un test ajouté ensuite : un clic appuyé et relâché dans la même image ne tirait pas ; l'appui est maintenant gardé jusqu'au pas suivant, testé aux quatre cadences. L'auto-test clique aussi en First Person avec une arme en Aim Camera (le clic de capture ne tire pas, le suivant oui). L'arme n'a pas été essayée à la main. Dans le jeu exporté, le tir n'est pas contrôlé.
- **Saut de First Person lu à 0,43 et 0,44 m** (deux passes sur cinq). Cause trouvée par le calcul, pas observée : depuis l'ajout de l'étape d'accroupi, W reste enfoncé environ 2,6 s dans l'auto-test et le joueur s'arrête vers z = −2,25, sous le linteau de la porte (bas à 2,2 m). La tête n'a alors que 0,4 m pour monter. L'auto-test fait maintenant reculer le joueur dans la pièce avant de sauter, et le détail du contrôle donne la position : 0,76 m à z = 0,56 à la passe suivante.
- **B3b : Death Action, Interactable, couches** (2026-11-30). Moteur : 10 tests dans un vrai monde physique (personnage tué par une zone et rendu à la vie à son départ, désactivation après son délai, destruction après les liaisons de son dernier événement, Execute sans mort, touche E une fois par appui à 30, 60, 120 et 144 images par seconde, la chose la plus proche seulement, volume traversé compté à chaque entrée, six combinaisons de couche et de filtre, checkpoint d'une autre couche ignoré). Swift : un lien remplacé en place par le vrai moteur, avec son Undo. Auto-test de Studio, trois passes en release : 138, 139, puis 138 sur 139. Premier échec : le saut de First Person lu à 0,43 m au lieu de 0,76, non reproduit aux deux passes suivantes (0,72 et 0,75) et non expliqué ; les tests du moteur sur ce saut passent. Second échec : le contrôle de mémoire à 5 % décrit plus haut comme bruité (757,1 → 796,7 Mio). Rien de ce lot n'est joué par l'auto-test ni n'a été essayé à la main dans Studio : ni la touche E, ni Death Action, ni le menu de remplacement d'un lien.
- **Liaisons, Score, Collectible, Timer** (2026-11-30). Moteur : 8 tests du format (ajout, retrait, undo, cible supprimée puis rétablie, duplication, boucle signalée, identifiants inconnus conservés) et 11 tests dans un vrai monde physique (une action exécutée exactement une fois par événement à 30, 60, 120 et 144 images par seconde, plusieurs liaisons dans l'ordre, chaîne de liaisons, boucle qui tourne sans grossir, 300 actions demandées dont 44 abandonnées et comptées, cible absente ignorée). Un test compare le catalogue et le jeu dans les deux sens. Swift : une liaison créée par le vrai moteur, modifiée, cassée, rétablie. Auto-test de Studio : 139 contrôles sur 139 en release, passe complète, dont une liaison Timer → Score jouée dans Studio. L'inspecteur a été regardé sur deux captures (liaison valide, liaison dont la cible est supprimée). Le menu d'ajout d'une liaison a été essayé à la main par l'utilisateur le 2026-11-30 (Third Person, Collectible sur la caisse, On Collected vers Score ▸ Add du sol, valeur lue pendant Play) : il fonctionne. Dans le jeu autonome les liaisons ne sont pas contrôlées, seul le chargement des scènes l'est.
- **Third Person et Top Down** (2026-11-30, mis de côté le 2026-12-01 : leurs 13 contrôles de l'auto-test sont coupés par `setAsideTemplateChecks`, les tests du moteur restent actifs). Une passe complète de l'auto-test a réussi ensuite (139 sur 139), avec leurs 12 contrôles. Moteur : 9 tests dans un vrai monde physique (caméra à 4 m derrière la cible, orbite à la souris et limites, mur derrière qui rapproche la caméra sans jamais la traverser, suivi d'en haut, vue orthographique, visée par le déplacement et par la caméra) et 5 tests unitaires. Le jeu autonome charge les deux scènes. Auto-test de Studio : trois passes, 129, 129 puis 128 sur 135, toutes avec Studio hors du premier plan dès le premier contrôle (« window visible: false »), ce qui fait échouer les contrôles au clavier. Les 12 contrôles des deux templates ont réussi dans au moins une des trois passes, dont la visée au pointeur (droite -90°, haut 0°, gauche 90°) et l'orbite à la souris ; aucune passe entièrement verte n'a été obtenue avec ces templates. La visée au pointeur n'est testée que dans Studio, pas dans le moteur seul. Pendant son auto-contrôle (`--smoke-frames`), le jeu autonome ne prend plus la souris.
- **Kill Zone et Checkpoint** sont testés dans le moteur (réapparition au départ, au checkpoint, mode Kill avec Health, zone désactivée). Ils ne sont pas joués dans Studio par l'auto-test : l'arène de First Person est fermée, on n'y tombe pas.
- **Health** se relie par les liaisons : une Kill Zone ou un Collectible peut lui infliger des dégâts ou le soigner. Une Weapon ou un volume Contact Damage aussi.
- **Un seul exemplaire d'un comportement par objet.**
- **Export** : signature ad hoc, valable sur ce Mac seulement. Pas de Developer ID, pas de notarisation, pas d'icône ni de réglages de fenêtre pour le jeu.
- **Taille** : Studio pèse 134 Mio et un jeu exporté 53 Mio, au-dessus des cibles.
- **Capture noire quand la fenêtre est masquée.** Si Studio passe en arrière-plan pendant l'auto-test, macOS ne présente plus d'image et les captures du viewport sont noires. Vérifié sur sept captures : toutes les noires ont été prises fenêtre masquée et Studio inactif, toutes les bonnes fenêtre visible. Ce n'est pas une régression du rendu, mais l'auto-test ne se valide que sur un Mac laissé au repos.
- **Textes non localisables** : chaînes en dur, en anglais.
- **Templates** : depuis le 2026-12-01, seuls Empty 3D et First Person sont disponibles. Third Person et Top Down sont repassés en « Coming Soon » avec Platformer et Isometric ; leurs projets et leurs aperçus restent embarqués, sans être proposés. Les trois templates de gameplay ont leur aperçu, rendu depuis leur scène par le jeu autonome ; Empty 3D n'en a pas et montre une icône. La fenêtre New Project présente les six cartes en grille, puis demande le nom et l'emplacement ; les flèches et le double-clic y sont écrits mais jamais manipulés à la main.
- **Pas de fichier LICENSE à la racine du dépôt**, alors que `Cargo.toml` déclare MIT. Chaque template embarque sa licence.
- **Une fenêtre entièrement masquée n'est pas dessinée**, et une capture demandée à ce moment-là est noire.
- La VM de scripts n'est reliée à aucun objet. Elle n'est pas un bac à sable de sécurité.
- Les modèles manquants n'ont pas encore de placeholder magenta.

## Prochaine tâche

Empty 3D validé par l'utilisateur le 2026-12-01. Phase 2 (`docs/PLAN.md`) : interface de jeu (P2a) faite et essayée par l'utilisateur ; fin de partie et redémarrage (P2b) faits et essayés par l'utilisateur ; puis INFERNO.
