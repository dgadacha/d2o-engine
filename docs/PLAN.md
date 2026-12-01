# Plan d'implémentation — Hydro Engine et Hydro Studio

Références, de la plus prioritaire à la moins prioritaire : la stratégie ci-dessous, `docs/NATIVE_BEHAVIORS.md` (comportements natifs), `docs/STUDIO_NATIVE_TEMPLATES.md` (templates et jeux vitrines), `docs/STUDIO_MAC_FIRST_UI_UX.md` (éditeur, UI/UX, plateformes), `docs/CAHIER_DES_CHARGES.md` (moteur ; son jeu « Project Island » est hors périmètre). Décisions dans `docs/adr/`, vérifications exécutées dans `docs/STATUS.md`.

Règles de conduite :

- macOS ARM64 d'abord (ADR 0003). Windows est compilé et testé par la CI, sans bloquer ;
- un jalon se termine sur un résultat réel, reproductible, avec tests verts ;
- une case n'est cochée que si la vérification figure dans `docs/STATUS.md` ;
- pas d'écran factice, pas d'API vide ;
- un jeu se construit dans Hydro Studio. Une limite de Studio ne se contourne jamais en modifiant à la main les fichiers du jeu : elle devient un besoin, puis une amélioration générique proposée et acceptée avant d'être faite ;
- toute fonctionnalité est générique, modulaire, réutilisable et indépendante des templates. Aucun code propre à un jeu de démonstration dans le moteur, aucun nom de template dans son code ;
- chaque template profite de ce que les précédents ont apporté ;
- la qualité, la stabilité, l'ergonomie et les performances passent avant le nombre de fonctionnalités.

## Stratégie depuis le 2026-12-01 : un template à la fois

Les templates ne se développent plus en parallèle. Chacun est validé par la création d'un vrai jeu dans Hydro Studio avant de passer au suivant. Aucun travail sur le template suivant ne commence sans la validation explicite du précédent.

Ordre :

1. **Empty 3D** : la fondation commune du moteur et de l'éditeur.
2. **First Person** : INFERNO, un petit FPS inspiré de DOOM (1993).
3. **Third Person** : STARHOP.
4. **Top Down** : ZOMBLAST.
5. **Platformer et Isometric** : plus tard.

Priorités tant que First Person n'est pas validé : la stabilité du moteur ; la qualité et l'ergonomie de Studio ; les fonctionnalités communes ; le First Person Controller et ses presets ; les comportements natifs nécessaires à un FPS complet ; la sauvegarde, le mode Play et l'export autonome ; les performances.

### Méthode, pour chaque template

1. Développer le template et les fonctionnalités natives nécessaires.
2. Les tester dans Hydro Studio.
3. Créer un vrai jeu avec ce template. L'utilisateur le construit lui-même dans Studio, guidé étape par étape, avec les seules fonctionnalités réellement disponibles.
4. Relever les limites, les bugs et les problèmes d'ergonomie rencontrés.
5. Améliorer le moteur et l'éditeur en conséquence, par des fonctions génériques, chacune après accord.
6. Reprendre la création du jeu.
7. Tester les performances, la stabilité, la sauvegarde et l'export autonome.
8. Documenter les fonctionnalités : la fiche côté utilisateur (`docs/behaviors/`) et le manuel pour apprendre à utiliser Hydro (`docs/wiki/`), dans le même commit que le code.
9. Attendre la validation de l'utilisateur avant le template suivant.

### Étape 0 — Recentrage (2026-12-01)

- [x] Third Person et Top Down repassés en « Coming Soon » : visibles, non sélectionnables. Leurs projets, aperçus, comportements et générateur (`tools/gen_templates.py`) restent dans le dépôt.
- [x] Auto-test de Studio : les 13 contrôles de Third Person et Top Down sont coupés par un interrupteur (`setAsideTemplateChecks` dans `studio/macos/App/SelfTest.swift`). Le contrôle de l'arme, générique, passe de Top Down à Empty 3D. La liste des templates disponibles est vérifiée exactement, dans l'auto-test et dans les tests Swift.
- [x] Tests du moteur conservés en entier, y compris ceux de Third Person Camera, Top Down Camera et Aim Controller : ce code reste compilé et embarqué dans les jeux exportés. Le test de format des scènes livrées garde les scènes Third Person et Top Down, pour qu'elles restent lisibles.
- [x] Suite active passée : format, clippy, 215 tests Rust, 85 tests Swift, build release, auto-test 134 sur 134. Résultats dans `docs/STATUS.md`.

### Phase 1 — Empty 3D, la fondation

Empty 3D n'a pas de jeu associé. Critère de validation : depuis Empty 3D, l'utilisateur construit une salle éclairée (sol, murs, un modèle `.glb`, une caméra), fait Play, sauvegarde, rouvre le projet, exporte le jeu et le lance.

Limites déjà relevées dans le code, à confirmer pendant cette construction : une seule sorte de lumière (directionnelle), sans réglage de la lumière ambiante ; pas d'aimantation à la grille ; pas de copier-coller ; une couleur par primitive, sans texture ; seul l'import `.glb`.

- [x] Construction de la salle, guidée pas à pas (2026-12-01)
- [x] Améliorations génériques retenues, une à une : aucune gêne signalée par l'utilisateur. Corrigé à sa demande : le champ Color d'un Mesh Renderer est grisé pour un modèle, avec son explication, par une règle générique du catalogue (`present`, catalogue version 7). Constats gardés dans le kanban : renommage par le menu seulement ; aucun réglage d'ambiance ni de ciel ; aucune lampe
- [x] Sauvegarde, réouverture et export autonome vérifiés à la main, jeu exporté lancé depuis le Finder ; suite active verte (étape 0)
- [x] Documentation : `docs/STATUS.md`
- [x] Validation par l'utilisateur (2026-12-01). Empty 3D est validé ; la phase 2 commence.

### Phase 2 — First Person et INFERNO

Déjà là : First Person Controller avec le preset Modern (Tactical, Arena, Realistic et Retro en « Coming Soon » depuis le 2026-12-01), Weapon à tir instantané, Health, Death Action, Follow Target, Contact Damage, Collectible, Interactable, Kill Zone, Checkpoint, Score, Timer, liaisons événement → action, duplication avec remappage des références, export autonome.

Périmètre d'INFERNO : une carte de trois ou quatre salles, une arme à tir instantané, 10 à 20 ennemis au corps à corps placés à la main, des soins, une porte, une sortie, la santé et les munitions à l'écran, la victoire, la défaite et Restart. Assets originaux.

Bloquants d'une partie complète, à développer avant la création, chacun après accord :

- [x] Interface de jeu minimale : santé et munitions à l'écran, réticule, message de fin. Codée le 2026-12-01 (P2a) : UI Text, qui montre un texte ou une valeur du jeu, et Crosshair (`docs/behaviors/ui-text.md`, `docs/behaviors/crosshair.md`). Essayée par l'utilisateur le même jour. Limites : police ASCII sans accents, pas encore de notice de licence de la police (OFL) dans les jeux exportés.
- [x] Fin de partie et redémarrage : aucune action ne relance la scène. Fait le 2026-12-01 (P2b) : Game Flow, actions End Game et Restart (`docs/behaviors/game-flow.md`), essayé par l'utilisateur.

À confirmer pendant la création : le son (`bevy_audio` n'est pas compilé) ; une réserve de munitions et leur ramassage ; une action pour activer ou désactiver un objet (une porte passe aujourd'hui par Death Action) ; une arme visible, placée en enfant de la caméra ; une attaque à distance pour les ennemis ; le coût de 20 à 30 ennemis, à mesurer.

- [ ] Bloquants développés et testés dans Studio
- [ ] Création d'INFERNO, guidée, avec ses améliorations génériques
- [ ] Performances, stabilité, sauvegarde, export autonome
- [ ] Documentation
- [ ] Validation du template First Person par l'utilisateur

### Suspendu

- Templates Third Person, Top Down, Platformer et Isometric.
- Presets Tactical, Arena, Realistic et Retro du First Person Controller : visibles en « Coming Soon », non sélectionnables, valeurs et tests du moteur conservés. Seul Modern est développé et pleinement supporté.
- Third Person Camera, Top Down Camera et Aim Controller : toujours dans Add Component et testés, sans nouveau développement.
- B5b (prefabs, Spawner, projectiles) et B7 (API TypeScript) : repris seulement si la création d'un jeu en montre le besoin.
- Moving Platform.
- Optimisation de la horde : d'abord mesurer au nombre réel d'ennemis d'INFERNO.
- Campagne Windows.

### Réactiver un template mis de côté

1. `"availability": "available"` dans son `template.json`.
2. Pour Third Person et Top Down, `setAsideTemplateChecks = true` dans `studio/macos/App/SelfTest.swift`.
3. Les listes attendues dans `testShippedTemplatesAreAllValid` (`studio/macos/Tests/StudioKitTests/StudioKitTests.swift`) et dans le contrôle des templates embarqués de l'auto-test.

## Socle moteur déjà en place

- [x] Workspace, toolchain épinglée, matrice de dépendances (ADR 0001)
- [x] VM JavaScript avec budget de temps et limite mémoire
- [x] Boucle fixe 60 Hz, rattrapage limité, Rapier une fois par tick
- [x] `engine-core` : scène JSON versionnée, UUID, validation, composants inconnus préservés, écriture atomique
- [x] Chargement de la scène principale dans le runtime, hiérarchie, désactivation héritée
- [x] `player` sans dépendance à l'éditeur, test de fumée intégré

## M0 — Spike natif

- [x] `engine-ffi` : ABI C versionnée, en-tête testé, aucun panic ne traverse
- [x] `engine-editor-api` : session pilotée par l'hôte, sans winit
- [x] Viewport `NSView` + `CAMetalLayer` dans une fenêtre SwiftUI, scène éclairée et animée
- [x] Resize ponctuel et continu, Retina
- [x] Entrées souris via AppKit : orbite, zoom
- [x] Minimisation, plein écran
- [x] 20 cycles détacher/attacher, fermeture et réouverture de projet, sans fuite
- [x] Coût par image sur le thread principal mesuré
- [x] ADR 0004
- [ ] Vérifications manuelles : rendu à l'écran, trackpad, second écran (liste dans STATUS)
- [ ] Play/Stop répété (dépend de M3)
- [ ] Empreinte mémoire ramenée vers le budget, ou budget révisé

## M1 — Shell Studio

- [x] Empreinte mémoire mesurée par catégorie et réduite (ombres de l'éditeur à 1024) : 395 → 345 Mo ; essais MSAA et échelle de rendu non concluants
- [ ] Empreinte sous 300 Mo, ou budget révisé : 195 Mo de mémoire graphique d'origine non identifiée
- [x] Ouverture de projet mesurée : 40 à 50 ms, pas de thread nécessaire ; première image 120 à 135 ms
- [x] Thread principal : présentation sans attente de l'écran, p95 de `tick` de 7 ms à moins de 2 ms
- [x] Instantané de scène du moteur vers Studio (ABI version 2, révision de scène)
- [x] Fenêtre Welcome : New, Open, récents ; template Empty 3D embarqué
- [x] Workspace : navigateur, viewport, inspecteur, panneau du bas, redimensionnables et masquables, état restauré par projet
- [x] Toolbar et menus natifs sur un registre de commandes unique
- [x] Design system : tokens, PanelHeader, PropertyRow, Vector3Value, ComponentSection, EmptyState, StatusIndicator, DiagnosticRow, SearchField
- [ ] Composants d'édition (NumericField, Vector3Field, AssetPicker, AssetThumbnail) : avec M2
- [x] Thèmes clair et sombre, préférences
- [x] Palette de commandes ⌘K (Actions, Objects)
- [x] Mode de langage Swift 6
- [x] Icône de l'application
- [x] Gate, partie automatique : Tab entre viewport et panneaux, 1024 × 640 sans chevauchement ni contenu coupé
- [ ] Passe complète de l'auto-test à 59 sur 59, écran déverrouillé
- [ ] Gate, partie manuelle : clics, raccourcis frappés, VoiceOver, Full Keyboard Access (liste dans STATUS)

## M2 — Édition

- [x] Commandes de scène dans `engine-core` : créer, supprimer, dupliquer, renommer, activer, changer de parent, propriété, composant
- [x] Historique transactionnel borné, état « modifié » exact après annulation
- [x] ABI version 3 : commandes groupées, annuler, rétablir, sauver, sélection, outils, catalogue de composants
- [x] Le viewport d'édition ne simule plus (ADR 0005)
- [x] Scene Navigator : sélection multiple, création, renommage, duplication, suppression, changement de parent sans cycle, ordre
- [x] Picking et contour de sélection
- [x] Gizmos de déplacement, rotation, échelle par axe, repère local ou monde ; un glisser = une étape
- [x] Inspector construit depuis le catalogue du moteur : Transform en degrés, composants, Add Component avec dépendances, reset et retrait
- [x] Sauvegarde, indicateur de modification, question à la fermeture
- [x] Import de modèles `.glb` et placement dans la scène
- [x] Suppression de `crates/engine-editor` et de `bevy_egui`
- [x] Gate, partie automatique : créer, éditer, sauver, fermer, rouvrir sans perte
- [ ] Gate, partie manuelle : glisser-déposer, renommage en ligne, poignées de rotation et d'échelle (liste dans STATUS)
- [ ] Deltas : ne reconstruire que ce qui change (60 ms par edit à 1000 objets aujourd'hui)
- [ ] Import d'images et d'audio, identifiants d'assets : avec les systèmes qui s'en servent

## Templates et mode Play — plan validé le 2026-11-30, T1 fait

Historique. Pour la suite, la stratégie du 2026-12-01 en tête de ce fichier fait foi.

Source : `docs/STUDIO_NATIVE_TEMPLATES.md` (version 3). Quatre templates au MVP : Empty 3D, First Person, Third Person, Top Down. Platformer et Isometric visibles, désactivés, « Coming Soon ». Trois jeux vitrines construits ensuite par l'utilisateur, guidé pas à pas : INFERNO, STARHOP, ZOMBLAST.

### Audit de l'existant

| Besoin | État |
| --- | --- |
| Format de scène, UUID, hiérarchie, validation, écriture atomique | Existe, testé |
| Composants : Transform, MeshRenderer (primitives, GLB, couleur), Camera, DirectionalLight, Collider (boîte, sphère, capsule, capteur), RigidBody | Existent |
| Inspecteur, unités, limites, annuler/rétablir | Existe ; il se construit depuis le catalogue du moteur, un nouveau composant y apparaît sans code Swift |
| Création de projet depuis un template embarqué, sans écrasement, copie indépendante | Existe (`ProjectCreator`), testé ; pas de manifeste, pas d'aperçu, pas de version |
| Template Empty 3D | Existe, mais avec un sol. La version 3 demande une caméra, une lumière et rien d'autre : le sol est à retirer |
| Fenêtre New Project | Feuille simple (nom, dossier, liste). Pas de grille de cartes |
| Simulation à pas fixe 60 Hz, Rapier | Existe dans le runtime et le `player` ; coupée dans l'éditeur |
| `player` : binaire autonome qui joue un projet | Existe, sans dépendance à l'éditeur |
| Play / Pause / Stop dans Studio | **Manque** |
| Entrées de jeu : clavier, souris relative, capture du pointeur, manette, table d'actions | **Manque**. L'ABI ne transmet que le pointeur et la molette |
| Contrôleur de personnage | **Manque**. Rapier fournit un contrôleur cinématique (sol, pentes, marches) à envelopper |
| Caméras de jeu : première personne, troisième personne avec évitement, vue de dessus | **Manquent** |
| Spawn Point, Kill Zone, réapparition, événements de capteur | **Manquent** |
| Export `.app` autonome | **Manque**. Le `player` existe ; il faut l'assembler avec les données du projet |
| Scripts TypeScript reliés aux objets | **Manque**. La VM QuickJS existe avec ses limites de temps et de mémoire, rien ne la relie aux objets ; pas de transpilation TypeScript, pas de SDK |
| HUD, audio, particules, textures, lumières ponctuelles, prefabs, environnement | **Manquent**. Nécessaires aux jeux vitrines, pas aux templates |

Incompatibilité à lever : le document propose `project.d2o` et `Main.scene` ; le dépôt utilise `project.json` et `scenes/Main.scene.json`, déjà lus, validés et testés partout. Proposition : garder les noms actuels et ajouter seulement `template.json` et `preview.png` à côté du projet.

### Décisions à valider

1. **Play dans un monde séparé, dans le même processus — à vérifier par un essai.** Play créerait une seconde application Bevy depuis un instantané du document, avec la simulation, et dessinerait dans le même viewport ; Stop la détruirait et rendrait le viewport à l'éditeur. La scène d'édition ne pourrait pas être modifiée par le jeu. Ce qui est déjà validé : détacher et rattacher le viewport d'une session (120 cycles), et des sessions ouvertes l'une après l'autre. Ce qui ne l'est pas : deux applications Bevy vivantes en même temps (deux périphériques graphiques, deux threads de rendu, mémoire en plus). T3 commence donc par cet essai, avec ses critères : 20 cycles Play/Stop sans erreur ni fuite, Play en moins d'une seconde, mémoire mesurée pendant Play. Repli si l'essai échoue : fermer la session d'édition pendant Play et la recréer au Stop depuis le document, que Studio garde (40 ms mesurés à l'ouverture).
2. **Les contrôleurs et caméras sont des composants génériques du moteur, en Rust**, décrits dans le catalogue : ils apparaissent dans l'inspecteur comme les autres. Un template n'est qu'une scène qui les compose. Aucun nom de template dans le moteur.
3. **Les templates n'ont pas besoin de scripts.** Les jeux vitrines, oui (arme, ennemis, vagues, HUD). Le scripting TypeScript est donc un chantier séparé, à faire après les quatre templates et avant INFERNO, avec un essai préalable de la transpilation.
4. **Manette : reportée**, sauf avis contraire. Le document la demande « si backend disponible » ; il n'y en a pas, et l'ajouter touche l'ABI et Swift (framework GameController).
5. **Clavier AZERTY et QWERTY par position physique des touches** : WASD sur un clavier américain correspond à ZQSD sur un clavier français, sans réglage.

### Étapes

Chaque étape se termine par ses tests, l'auto-test de Studio et une mise à jour de STATUS. Une étape n'est commencée qu'une fois la précédente validée.

- [x] **T1 — Format de template et service de création.** `template.json` validé au lancement (identifiant, versions, aperçu, scène de départ, licences, chemins relatifs), templates fautifs écartés avec leur raison, cartes « Coming Soon » déclarées sans projet, Empty 3D réduit à une caméra et une lumière, origine du template inscrite dans le projet créé, vérification du projet avant de le livrer. First Person, Third Person et Top Down sont déclarés « Coming Soon » tant qu'ils n'existent pas.
- [ ] **T2 — Fenêtre New Project.** Grille de cartes à la manière de Xcode, quatre actives et deux désactivées, puis nom et emplacement, retour possible. Après création : scène ouverte, niveau cadré, joueur sélectionné. Une carte montre l'aperçu réel de son template dès que celui-ci existe ; d'ici là, une icône. Fichiers : `Welcome/`. Tests : auto-test, VoiceOver et clavier à la main.
- [ ] **T3 — Play / Pause / Stop.** Monde séparé, boutons et menu Run, ⌘R et ⌘., indicateur de lecture, 20 cycles sans fuite ni mutation de la scène. Fichiers : `engine-editor-api`, `engine-ffi` (ABI 4), `Workspace/`, `Viewport/`. Valide Empty 3D : Play montre la vue de la caméra.
- [ ] **T4 — Entrées de jeu.** Clavier et souris relative par l'ABI, capture du pointeur pendant Play seulement, libérée par Échap et Stop, touches relâchées à la perte du focus. Table d'actions (Move, Look, Jump, Sprint, Crouch, Interact) éditable. Fichiers : `engine-runtime/input`, `engine-core` (composant), `Viewport/`.
- [ ] **T5 — Contrôleur de personnage et First Person.** Contrôleur cinématique sur Rapier (sol, gravité, pentes, obstacles, saut, sprint, accroupi si la place le permet), caméra première personne, Spawn Point, Kill Zone. Template First Person avec son arène et son aperçu rendu depuis la scène. Tests : logique de mouvement à pas fixe, collisions, saut à la hauteur réglée.
- [ ] **T6 — Third Person.** Caméra orbitale avec suivi et évitement des murs, déplacement relatif à la caméra, rotation vers la direction. Template avec sol 30 × 30 m, rampe, plateforme, réapparition, et son aperçu.
- [ ] **T7 — Top Down.** Caméra inclinée ou orthographique avec suivi doux, déplacement sur le plan, orientation vers le curseur par rayon et plan. Template et aperçu.
- [ ] **T8 — Export `.app`.** Assemblage du `player` et des données du projet, lancement hors du dépôt. Mesures : création, Play, images par seconde, mémoire.
- [ ] **T9 — Validation des quatre templates par l'utilisateur.**
- [ ] **T10 — Scripting TypeScript**, essai puis intégration, et capacités génériques manquantes aux jeux (HUD, audio, raycast, événements), chacune après accord.
- [ ] **T11 — INFERNO, STARHOP, ZOMBLAST**, construits par l'utilisateur dans Studio, guidé étape par étape. Puis Sample Games sur l'écran d'accueil.

## Comportements natifs — plan validé le 2026-11-30, B1 fait

Source : `docs/NATIVE_BEHAVIORS.md`. Il remplace les étapes T2 à T11 ci-dessus : les contrôleurs et caméras des templates sont les premiers comportements natifs.

### Existant, incomplet, manquant

| Sujet | État | Détail |
| --- | --- | --- |
| Objet : UUID stable, nom, hiérarchie, actif, Transform | Existe | |
| Collider, capteur (Trigger), Rigid Body, Mesh Renderer, Camera | Existent | |
| Light | Incomplet | Directionnelle seulement |
| Registre des comportements, source unique côté Rust | Existe en partie | `engine-core/src/catalog.rs` : nom, catégorie, description, valeurs par défaut, bornes, dépendances, type de chaque propriété. Il manque : identifiant stable versionné, activation par composant, événements et actions déclarés, synonymes de recherche, incompatibilités, migrations, propriété de type « référence d'objet » |
| Inspecteur généré depuis le registre | Existe | Unités, bornes, aide, valeurs mixtes en multi-sélection, Reset et Remove par composant |
| Inspecteur : Copy/Paste, glisser sur les nombres, favoris et récents, champ de référence avec glisser-déposer | Manque | |
| Add Component : recherche, catégories, description, dépendances | Existe | Les dépendances sont ajoutées d'office, sans confirmation |
| Commandes, Undo/Redo, sauvegarde atomique, données inconnues préservées | Existe | |
| Duplication avec remappage des références internes | Manque | Aujourd'hui les données sont copiées telles quelles ; sans conséquence tant qu'aucun composant ne référence un objet |
| Simulation à pas fixe 60 Hz, Rapier | Existe | Dans le runtime et le `player` |
| Play / Stop dans un monde isolé | Manque | |
| Entrées : actions remappables, clavier, souris relative, capture | Manque | |
| Les vingt comportements P0 | Manquent | |
| Liaisons événement → action | Manque | |
| Prefabs avec overrides | Manque | Requis par Spawner et par Weapon en mode projectile |
| Masques de collision | Manque | Requis par Weapon, Projectile, Contact Damage, Collectible, Kill Zone |
| Audio Source, Animator, Button | Manquent | UI Text et Crosshair existent depuis le 2026-12-01 |
| Export `.app` | Manque | Le `player` autonome existe |
| API TypeScript | Manque | Une VM QuickJS existe, avec limites de temps et de mémoire testées ; rien ne la relie aux objets. À valider par mesure avant de la retenir |
| Console et diagnostics avant Play | Manque | |

### Conflits tranchés le 2026-11-30 (propositions acceptées)

1. **Format de scène.** Le document propose une liste `behaviors` avec `type`, `version`, `enabled`, `properties`. Le dépôt stocke une table `components`, nom → données, lue et testée partout, et l'inspecteur comme les commandes s'appuient dessus. Proposition : un comportement est un composant comme un autre, dans la même table ; on y ajoute une clé réservée `enabled` et la version vient du registre, avec migration à l'ouverture. Conséquence : **un seul exemplaire d'un comportement par objet**. Deux Timers sur un objet demanderaient deux objets enfants. Si tu veux plusieurs exemplaires, il faut passer à la liste, et réécrire le format et les commandes.
2. **Valeurs par défaut.** Les deux documents ne donnent pas les mêmes chiffres (champ de vision de la vue subjective 70° ou 75°, vitesse 4 et 7 m/s ou 5 m/s, hauteur de saut ou vitesse de saut). Proposition : les valeurs par défaut des composants suivent le document des comportements ; chaque template règle les siennes selon le document des templates.
3. **Ordre.** Le document des comportements demande une tranche verticale Health, avec Play/Stop et export, avant les contrôleurs. Le plan des templates mettait l'export en T8. Proposition : suivre l'ordre des comportements.
4. **Spawn Point.** Le document des templates le cite, celui des comportements non (Checkpoint, Kill Zone, Death Action en mode Respawn). Proposition : pas de composant de plus ; le point d'apparition initial est un Checkpoint marqué comme point de départ.

### Incréments

Chacun se termine par des tests, l'auto-test de Studio, une vérification dans le runtime exporté dès qu'il existe, et ta validation.

- [x] **B1 — Play / Stop, registre étendu, tranche Health** (ADR 0006, fait le 2026-11-30). Essai de deux mondes dans le même processus, avec repli prévu. Registre : identifiant stable, version, `enabled`, événements et actions déclarés. Health de bout en bout : inspecteur, Undo, sauvegarde, Play, Stop qui rend la scène intacte. Export `.app` minimal pour vérifier le même comportement hors de Studio.
- [x] **B2a — Entrées, Character Motor, Player Input, First Person Camera, template First Person** (2026-11-30). Clavier par position physique et souris relative par l'ABI (version 5), capture du pointeur rendue par Échap, Stop, Pause et perte du focus. Références d'objets dans le catalogue, l'inspecteur et la duplication ; conflits entre composants ; Play refusé si une référence est rompue. À valider par l'utilisateur en y jouant.
- [x] **B2b, première partie** (2026-11-30) : Kill Zone et Checkpoint (réapparition après une chute), fenêtre New Project en deux étapes avec la grille de cartes, les aperçus et les cartes « Coming Soon ».
- [x] **First Person Controller et presets** (2026-11-30, `docs/FPS_CONTROLLER_PRESETS.md`). Un composant unique avec cinq presets et Custom, sur le moteur de personnage existant : modèles Standard et Arena, accroupi, multiplicateurs latéral et arrière, coyote time, jump buffer, bunny hop, effets caméra. Catalogue version 5 : sections, infobulles, champs grisés, valeurs calculées, presets. Le template First Person l'utilise, en Modern. Restent à faire : stamina, slide, dégâts de chute, prefabs.
- [x] **B2b, suite** (2026-11-30) : Third Person Camera (orbite, évitement des murs), Top Down Camera (perspective ou orthographique), Aim Controller (déplacement, caméra, pointeur au sol), templates Third Person et Top Down avec leurs aperçus. La position du pointeur arrive au jeu par l'entrée existante, sans changement d'ABI. À faire valider par l'utilisateur en y jouant.
- [x] **B3a — Liaisons, Score, Collectible, Timer** (2026-11-30, `docs/behaviors/links.md`). Liaisons événement → action stockées sur l'objet source, commandes d'ajout et de retrait, diagnostic non bloquant (cible supprimée, action inconnue, boucle), exécution différée d'un pas avec file bornée à 256 actions par image, éditeur dans l'inspecteur. Catalogue version 6.
- [x] **B3b** (2026-11-30) : Death Action (Disable, Destroy, Respawn), Interactable (touche E ou entrée dans un volume), couche du Collider et filtre « Affects » sur Kill Zone, Checkpoint et Collectible, remplacement d'un lien en place.
- [ ] **Reste de B3.** Filtrage physique des collisions par couche (qui heurte qui), paramètres repris de l'événement, texte d'invite de l'Interactable (avec l'interface de jeu, B6).
- [ ] ~~B3 — Événements et monde.~~ Découpé en B3a et B3b. Liaisons événement → action (identifiants stables, types vérifiés, file bornée, cycles détectés, références supprimées visibles comme invalides), éditeur de liaisons dans l'inspecteur. Masques de collision. Score, Timer, Collectible, Interactable, Checkpoint, Kill Zone, Death Action.
- [x] **B4 — Combat** (2026-12-01). Weapon en tir instantané (visée par l'objet ou par la caméra, cadence, chargeur, rechargement, filtre Affects), Contact Damage (un coup par intervalle et par cible), catégorie et source des dégâts, ordre des événements documenté dans la fiche Health. Le clic de souris arrive au jeu pendant Play, sans changement d'ABI.
- [x] **Hydro** (2026-12-01, `docs/HYDRO_REBRANDING.md`). Hydro devient le nom public, D2O reste le nom de code et celui du dépôt. Nom de l'app, exécutable, identifiant de l'app, identifiants des composants (`hydro.*`), jeux exportés, docs et logos passent à Hydro ; l'orange devient le bleu glacier. Migrations : préférences de D2O Studio reprises une fois, anciens jeux exportés reconnus, anciens identifiants `d2o.*` encore lus. Règle pour la suite : le SDK TypeScript (B7) sera `@hydro/sdk`, avec le namespace `hydro` ; une extension de fichier Hydro viendra avec un vrai format de package.
- [x] **Palette native de Hydro Studio** (2026-12-01, `docs/HYDRO_STUDIO_COLOR_PALETTE.md`). Couleurs sémantiques de macOS centralisées dans `Tokens.swift`, accent choisi dans macOS (aucun accent propre à l'app), sélection native, couleurs d'état système, contour de sélection du viewport à l'accent (ABI 6). Le texte secondaire est assombri en thème clair pour tenir le contraste AA. Essayé puis retiré : le navigateur en barre latérale native, invérifiable par les captures de l'auto-test et qui décalait la mesure des panneaux.
- [x] **B5a — Follow Target et mesures** (2026-12-01). Poursuite en ligne droite par le Character Motor, cible nommée ou joueur le plus proche, cible morte ou disparue ignorée. Mesures à 100, 500 et 1000 poursuivants dans `docs/behaviors/follow-target.md` : 9, 41 et 87 ms par pas, coût de la horde serrée.
B5b, B6, B7 et B8 ci-dessous sont remplacés par la stratégie du 2026-12-01 : ce qui en est nécessaire à INFERNO est repris dans la phase 2, le reste est suspendu.

- [ ] **B5b — Prefabs, Spawner, projectiles.** Prefabs avec overrides et remappage des références, Spawner, Projectile et Weapon en mode projectile. Format de fichier à décider (nom public Hydro).
- [ ] **B6 — Monde et interface de jeu.** Moving Platform avec transport du personnage, UI Text et Button, liaison au HUD, Audio Source, action de redémarrage de scène. Animator si le pipeline d'import le permet, sinon reporté et dit.
- [ ] **B7 — API TypeScript.** Mesure et audit de la VM, API typée générée depuis le registre, scripts reliés aux objets, propriétés exposées dans l'inspecteur.
- [ ] **B8 — Les trois jeux.** INFERNO, STARHOP, ZOMBLAST, construits par toi dans Studio, une manipulation à la fois. Chaque blocage devient une amélioration générique, après ton accord. Les comportements P1 ne sont promus que si un jeu l'exige (Wave Director, Door).

Risques : deux mondes Bevy dans un processus (jamais essayé) ; contrôleur de personnage et plateformes mobiles (délicat avec tout moteur physique) ; prefabs (touchent le format, les commandes et l'inspecteur) ; scripting (aucune transpilation TypeScript aujourd'hui) ; mémoire, déjà au-dessus du budget avant Play.

## Campagne Windows (hors MVP)

- [ ] Smoke test du player sur une machine Windows x64 réelle
