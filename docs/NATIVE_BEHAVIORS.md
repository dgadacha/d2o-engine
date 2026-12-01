> Note du 2026-12-01 : les identifiants publics des comportements s'écrivent désormais `hydro.*` (Hydro est le nom public du moteur) ; les exemples `d2o.*` ci-dessous datent d'avant. Les anciens identifiants restent lus.
>
> Note du 2026-12-01 : seuls les comportements dont un FPS complet a besoin sont développés, au fil de la création d'INFERNO (voir la stratégie dans `docs/PLAN.md`). Ceux qui ne servent qu'aux templates mis de côté sont suspendus.

# D2O Studio --- Native Behaviors

## 1. Vision et périmètre

Spécification proposée pour Claude Code. D2O est un moteur Rust/Bevy, avec un éditeur macOS SwiftUI/AppKit et une API de gameplay TypeScript. Auditer le dépôt avant de choisir les versions, les interfaces FFI et les intégrations physiques. Les noms d'API ci-dessous sont des propositions, pas des API existantes.

Objectif : créer un personnage, un ennemi, une porte, un pickup ou une plateforme mobile en assemblant des comportements dans l'inspecteur. Aucun code obligatoire pour les cas standards. Les comportements sont gratuits, MIT, utilisables hors ligne et disponibles dans le runtime exporté. Les kits commerciaux peuvent assembler ces briques sans réserver des capacités du moteur aux clients payants.

MVP : Empty 3D, FPS, TPS et Top Down. Platformer et Isometric restent Coming Soon. Les trois jeux vitrines sont INFERNO (DOOM-like), STARHOP (Mario 64-like) et ZOMBLAST (horde zombie). Aucun système spécifique à ces jeux dans le cœur du moteur.

## 2. Modèle conceptuel

-   GameObject : identité stable UUID, nom, hiérarchie, état actif et transform.
-   Component : données ou capacité fondamentale (Transform, Collider, Mesh Renderer, Audio Source).
-   Native Behavior : composant de gameplay configurable, exécuté par des systèmes Rust génériques.
-   Script Behavior : comportement personnalisé TypeScript, soumis aux mêmes conventions de cycle de vie et de références.
-   Prefab : assemblage réutilisable d'objets, composants et comportements, avec overrides explicites.

Ne pas créer une classe Rust par type d'ennemi ni une hiérarchie Player/Zombie/Boss. Utiliser la composition ECS. Un objet peut avoir Health sans être un personnage. Un projectile peut endommager un objet destructible ou un ennemi sans connaître son type.

## 3. Expérience dans Studio

Sélectionner un objet → Add Component → rechercher un comportement → ajouter → configurer → Play. Menu avec catégories Movement, Camera, Combat, AI, Interaction, World, Audio, Rendering, UI. Recherche par nom et synonymes, description courte, dépendances, favoris et récemment utilisés.

Chaque carte d'inspecteur affiche nom, activation, propriétés, unités, valeurs par défaut, aide contextuelle, menu Reset/Copy/Paste/Remove. Les références vers objets et prefabs acceptent drag-and-drop et un sélecteur filtré. Les champs numériques acceptent saisie directe et glissement, avec validation. Les événements disposent d'un éditeur de liaisons simple.

Les dépendances manquantes sont signalées avant Play : proposer d'ajouter les composants requis avec confirmation et Undo unique. Ne jamais écraser une configuration existante. Désactiver un comportement doit arrêter ses effets et nettoyer ses abonnements. Les erreurs apparaissent dans l'inspecteur et la console avec le nom de l'objet et une action corrective. Multi-sélection : afficher propriétés communes et valeurs mixtes. Toutes les modifications d'édition passent par le système de commandes Undo/Redo.

Exemple Zombie : Character Motor, Health, Follow Target, Contact Damage, Animator (facultatif), Death Action. Créer un prefab depuis cet objet, puis l'assigner à un Spawner. Aucun script requis pour une poursuite directe en arène ouverte.

## 4. Catalogue et paramètres

Les valeurs suivantes sont des defaults proposés, à ajuster lors du dogfooding. Distances en mètres, temps en secondes, angles affichés en degrés, vitesses en m/s. Les entrées utilisent des actions remappables et non des touches codées en dur.

### P0 --- Fondations et contrôleurs

  -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Composant               Propriétés principales                                                                              Contrat
  ----------------------- --------------------------------------------------------------------------------------------------- ---------------------------------------------------------------------------------
  Character Motor         speed=5, acceleration=25, gravity=9.81, jumpSpeed=5, stepHeight=0.25, slopeLimit=45°                Déplacement via contrôleur physique, grounded, collision, saut; capsule requise

  Player Input            move, look, jump, sprint, fire, interact                                                            Convertit actions en intentions; aucune lecture clavier dans le moteur physique

  First Person Camera     sensitivity=1, eyeHeight=1.65, FOV=75°, pitchLimit=85°                                              Rotation souris, capture/libération du curseur, pas de roulis

  Third Person Camera     target, distance=4, height=1.5, damping=12, collisionRadius=0.2                                     Orbite, obstruction caméra, recentrage optionnel

  Top Down Camera         target, height=12, tilt=55°, orthographic=false, damping=10                                         Suivi et projection écran-sol pour visée

  Aim Controller          mode=CameraForward/CursorGround/MoveDirection, turnSpeed=720°/s                                     Produit direction de visée; ignore curseur au-dessus de l'UI

  Health                  max=100, initial=100, invulnerability=0                                                             Clamp, damage/heal, événement de mort unique

  Weapon                  mode=Hitscan/Projectile, damage=25, rate=4/s, range=50, magazine=12, reload=1.2, projectilePrefab   Cooldown, munitions, rechargement, filtre de collision, événements

  Projectile              speed=20, lifetime=3, damage=10, collisionMask                                                      Impact unique par défaut, destruction ou retour au pool

  Follow Target           target, speed=3, stopDistance=0.8, detectionRadius=30                                               Poursuite directe, intention de déplacement, cible absente gérée

  Contact Damage          damage=10, interval=1, targetMask                                                                   Cooldown par cible, pas de dégâts chaque frame

  Collectible             kind, amount=1, consume=true, targetMask                                                            Déclenchement unique, attribution et événement

  Interactable            prompt, range=2, mode=Press/Trigger                                                                 Validation de portée et d'action, événement d'interaction

  Spawner                 prefab, interval=1, maxAlive=30, totalLimit, spawnPoints, seed                                      Limites strictes, arrêt, compte des entités vivantes

  Death Action            mode=Disable/Destroy/Respawn, delay=0                                                               Réaction à la mort, nettoyage et notification

  Score                   initial=0                                                                                           Ajouter, réinitialiser, notifier; entier borné

  Timer                   duration=60, mode=Countdown/Elapsed, autoStart                                                      Start/Stop/Reset, événement terminé unique

  Checkpoint              spawnTransform, targetMask                                                                          Mémorise point de respawn

  Kill Zone               targetMask                                                                                          Mort ou respawn selon configuration

  Moving Platform         points, speed=2, loop=PingPong, wait=0                                                              Mouvement physique cinématique et transport du personnage
  -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

Fondations nécessaires : Transform, Collider, Rigidbody, Trigger, Mesh Renderer, Camera, Light, Audio Source, Animator, UI Text et Button. Réutiliser les implémentations existantes. Animator et audio simples sont requis pour les démos soignées, mais les prototypes doivent fonctionner sans assets animés ni sons.

### P1 --- Enrichissement générique

Door (angle/distance, duration, locked), Loot On Death (prefab, chance, seed), Wave Director (liste de vagues, délais, limites), Patrol (waypoints, speed), NavMesh Agent (destination, radius, repathInterval), Inventory (slots, stack limits), Auto Fire (target filter, radius), Billboard, Lifetime, Object Pool, Camera Shake, Audio On Event, Particle On Event, HUD Binding, Scene Transition.

Pour ZOMBLAST, promouvoir Wave Director en P0 si les trois vagues ne peuvent pas être configurées avec Spawner, Timer et événements. Pour INFERNO, promouvoir Door si une porte est nécessaire. Pour STARHOP, ne promouvoir que les fonctions réellement requises. Pas de navigation complexe, arbre de comportement, inventaire RPG ou visual scripting généraliste au MVP.

## 5. Composition et événements

Un petit système de liaisons événement → action suffit pour le MVP. Il ne s'agit pas d'un langage visuel complet. Exemple : Collectible.OnCollected → Score.Add(1); Health.OnDied → DeathAction.Execute; Timer.OnFinished → Spawner.Stop; Score.OnChanged → HUD.Refresh; Interactable.OnInteract → Door.Toggle.

Chaque liaison stocke UUID source, identifiant stable d'événement, UUID cible, identifiant d'action, paramètres typés. Vérifier la compatibilité des types à l'édition et au chargement. Autoriser plusieurs abonnés. Les actions disponibles sont déclarées par le registre, pas par réflexion arbitraire sur Rust. Les références supprimées restent visibles comme invalides. Utiliser une file d'événements bornée, détecter cycles et cascades excessives, journaliser sans bloquer le moteur. Les événements de gameplay ne doivent pas modifier directement les collections ECS en cours d'itération.

Contrats : DamageRequest contient cible, source optionnelle, quantité, catégorie; DamageApplied contient quantité effective; Died émis une seule fois par vie; Collected une seule fois par activation; Spawned et Despawned permettent de compter les ennemis. Définir explicitement l'ordre des événements et le comportement en cas de destruction de la cible.

## 6. Architecture Rust / Bevy

Organiser par domaines (movement, camera, combat, interaction, spawning, world, events), selon la structure réelle du dépôt. Séparer données sérialisables, état runtime transitoire, systèmes ECS et schéma d'inspecteur. Utiliser les plugins et schedules Bevy existants. Éviter un callback individuel par entité si une query ECS suffit.

Pipeline conceptuel : input → intentions joueur/IA → simulation physique à pas fixe → contacts → résolution gameplay → événements différés → animation/caméra/UI. Vérifier l'ordre exact avec l'intégration physique actuelle. Interpoler le rendu si nécessaire. Un seul propriétaire du déplacement physique : Character Motor reçoit des intentions; Follow Target et Player Input ne modifient pas directement Transform. Arbitrer explicitement les sources concurrentes ou les interdire. Les caméras suivent après simulation.

Registre de comportements : identifiant stable (ex. d2o.health), version de schéma, catégorie, description, propriétés typées, defaults, bornes, dépendances, incompatibilités, événements et actions, fonction d'instanciation et migration. Source unique côté Rust pour éviter la divergence Swift/Rust. Les systèmes utilisent des types ECS natifs, pas des dictionnaires dynamiques dans les boucles critiques.

Bridge FFI : exposer des snapshots de métadonnées et commandes typées (list/add/remove/set property/bind event), avec résultats structurés. Ne pas partager de pointeurs ECS non sûrs avec Swift. Définir ownership des buffers, libération, thread principal UI, file de commandes et synchronisation. Grouper les mises à jour; ne pas interroger chaque propriété à chaque frame.

## 7. Sérialisation et Play/Stop

Exemple de format conceptuel, à adapter au format existant :

``` json
{
  "id": "uuid-zombie",
  "name": "Zombie",
  "behaviors": [
    {"type": "d2o.health", "version": 1, "enabled": true, "properties": {"max": 100, "initial": 100}},
    {"type": "d2o.follow_target", "version": 1, "enabled": true, "properties": {"target": "uuid-player", "speed": 3}}
  ]
}
```

Ne pas sérialiser les handles ECS, pointeurs, cooldowns temporaires ou abonnements runtime dans la scène. Résoudre UUID et références d'assets au chargement, y compris les remappages lors de duplication et instanciation de prefab. Préserver les données inconnues et signaler les composants indisponibles; migrations versionnées et testées. Écriture atomique et récupération après crash.

Play instancie un monde runtime isolé à partir de la scène d'édition. Stop détruit ce monde, restaure la scène sans changements de gameplay, libère audio, input, timers, scripts et ressources temporaires. Les modifications runtime ne sont persistées que via une action explicite ultérieure. Exporter le même runtime et les mêmes comportements sans dépendance à Studio.

## 8. TypeScript et extensibilité

Exposer les comportements natifs via une API typée générée depuis le registre ou une source de schéma commune. Exemple illustratif :

``` typescript
const health = entity.get(Health);
health?.damage(10);
```

Prévoir lecture/écriture validée, ajout/retrait différé, événements, références stables, erreurs compréhensibles, désabonnement automatique à la destruction. Les scripts ne contournent pas les règles de collision ou de Health. Les scripts personnalisés peuvent exposer leurs propriétés dans l'inspecteur. Le runtime JS choisi doit être validé par benchmark et audit; ne pas supposer QuickJS déjà intégré. Éviter un appel FFI/JS par ennemi et par frame pour les opérations de masse. Les scripts de projet sont du code potentiellement non fiable : documenter permissions et limiter accès système par défaut.

## 9. Validation par les trois jeux vitrines

### INFERNO --- FPS

Créer First Person → salle avec colliders → Weapon hitscan → prefab ennemi avec Health, Follow Target, Contact Damage, Death Action → Spawner ou ennemis placés → pickups de soins/munitions → trigger de sortie. HUD santé/munitions, victoire/défaite, Restart. Une petite map, assets originaux. Tester obstacles, rechargement, dégâts et export. Aucun moteur de rendu rétro spécifique nécessaire.

### STARHOP --- TPS

Créer Third Person → terrain simple → plateformes statiques et mobiles → pièces Collectible → Score → Checkpoint → Kill Zone → objectif final conditionné au nombre de pièces. Pour la condition, prévoir une action générique de seuil de score ou un petit script TypeScript documenté. Tester caméra obstruée, transport sur plateforme, respawn et victoire. Pas de reproduction des assets Nintendo.

### ZOMBLAST --- Top Down

Créer Top Down → Aim Controller vers curseur → Weapon → prefab zombie → Spawner → trois vagues via Wave Director ou liaisons simples → Score et HUD → victoire/défaite et Restart. Commencer en arène ouverte, sans NavMesh. Tester plusieurs zombies au contact, limites de spawn, nettoyage et performances. Aucun système spécial zombie dans le moteur.

Les templates restent des bases neutres : contrôleur, caméra, scène de test et input. Les démos sont des projets séparés entièrement modifiables. Empty 3D ne contient aucun comportement de gameplay.

## 10. Tests et performances

Tests unitaires : clamp Health, mort unique, cooldown, reload, timer, score, migration, validation des propriétés. Tests ECS : poursuite sans cible, collisions filtrées, projectile détruit une seule fois, spawn plafonné, plateforme et respawn, activation/désactivation. Tests intégration : round-trip scène/prefab, duplication et remappage, Undo/Redo, Play/Stop répété, export autonome, liaisons invalides, suppression de cible, cycle d'événements. Tests UI : ajout d'un comportement, dépendance manquante, drag/drop, multi-sélection, édition clavier et accessibilité.

Benchmark sur Mac M3 Pro : build release, résolution et réglages documentés, 100/500/1000 ennemis simples, mesurer CPU/GPU, p50/p95/p99 frame time, mémoire et coût simulation. Séparer rendu, physique et IA. Cible exploratoire : 60 FPS à 1080p avec 500 ennemis simples, à confirmer; aucune promesse avant mesure. Utiliser queries groupées, culling, pooling si justifié, fréquence IA adaptée, éviter allocations par frame. Ne pas sacrifier la correction des collisions pour un chiffre marketing.

Critères UX proposés : ajouter Health en moins de 10 s, créer un ennemi fonctionnel en moins de 2 min, configurer une horde en moins de 5 min après création du prefab, Play en moins de 1 s sur petite scène. Tester avec des utilisateurs externes, sans assistance.

## 11. Roadmap d'implémentation

1.  Audit : inventaire des composants, physique, input, sérialisation, inspector, FFI, scripts, runtime/export. Identifier ce qui est réutilisable. Présenter plan et risques avant modification.
2.  Registre et inspecteur : implémenter une tranche verticale Health, validation, Undo/Redo, persistance, Play/Stop et export.
3.  Contrôleurs et caméras : valider les quatre templates, dont Empty 3D sans gameplay.
4.  Combat et interactions : Health, Weapon, Projectile, Contact Damage, Collectible, Interactable, événements.
5.  IA et spawn : Follow Target, Spawner, Death Action, score et timer. Valider une arène de test.
6.  Monde et UI : checkpoints, kill zones, moving platforms, bindings HUD, restart; promouvoir seulement les P1 nécessaires.
7.  Dogfooding : guider l'utilisateur dans les trois démos, une manipulation à la fois. Chaque blocage devient un ticket générique, pas un contournement.
8.  Stabilisation : tests, benchmarks, documentation de chaque comportement, exemples, export et retours utilisateurs.

## 12. Definition of Done

Un comportement est terminé seulement si son schéma est documenté, il est configurable dans Studio, sérialisable, compatible Undo/Redo et Play/Stop, testé en runtime exporté, doté de defaults cohérents, de diagnostics utiles et d'une API script documentée lorsque le scripting est disponible. Aucun bouton factice, aucun système caché réservé aux démos. Les performances sont mesurées et les limites documentées.

## 13. Instructions finales pour Claude Code

Lire ce document et les spécifications Native Templates v3. En cas de conflit, signaler le conflit avant de modifier le dépôt. Ne pas réimplémenter les fonctionnalités existantes. Présenter une matrice existant/manquant/incomplet et un plan par incréments testables. Demander validation avant l'implémentation. Pendant les sessions de création des jeux, agir comme formateur : l'utilisateur manipule Studio; ne pas éditer les scènes à sa place; demander autorisation avant chaque amélioration du moteur. Prioriser les parcours réels plutôt que la quantité de composants.
