# Moteur 3D --- MVP v0.1 & Project Island

> Cahier des charges produit et technique à destination de Claude Code. Nom du moteur à définir. Project Island est le jeu de référence, pas un module interne du moteur.

## 1. Vision et règles impératives

Créer le moteur 3D natif le plus accessible possible pour les développeurs indépendants. Simple par défaut, extensible lorsque nécessaire. Le premier utilisateur doit pouvoir créer une scène jouable en dix minutes après installation, sans terminal ni compte. Privilégier la 3D stylisée, les petites équipes et les jeux desktop. L'interface est en anglais au MVP, documentation et exemples compréhensibles. Le moteur fonctionne hors ligne une fois installé.

-   MUST : Windows x64 et macOS ARM64 natifs, même format de projet et mêmes fonctionnalités. macOS Intel conditionné aux tests matériels; Linux ultérieur.
-   MUST : code Rust, runtime indépendant de l'éditeur, données de jeu éditables, versionnage Git facile.
-   MUST : aucun Electron, aucune dépendance à un service distant, aucune logique Project Island codée en dur dans le moteur.
-   MUST : privilégier une tranche verticale fonctionnelle à une accumulation de modules incomplets.
-   SHOULD : MIT pour le code original, sous réserve de validation des dépendances et licences d'assets.
-   Hors MVP : 2D de gameplay (UI 2D incluse), multijoueur, mobile, Web, consoles, IA générative, marketplace, éditeur de meshes, scripting visuel, open world streaming, GI temps réel, renderer maison.

## 2. Stack et décisions techniques

  ----------------------------------------------------------------------------------------------------------------------------------------------
  Sous-système            Choix MVP                                     Règle
  ----------------------- --------------------------------------------- ------------------------------------------------------------------------
  Langage                 Rust stable                                   Épingler toolchain et Cargo.lock

  Framework               Bevy complet                                  Utiliser ECS, rendu, assets, animation, UI, input et tâches existants

  GPU                     wgpu via Bevy                                 Metal macOS, DX12/Vulkan Windows; ne pas dupliquer le renderer

  Shaders                 WGSL                                          Matériaux compatibles avec la version de Bevy choisie

  Éditeur                 egui + intégration Bevy compatible            Viewport natif, pas de WebView

  Physique                Rapier3D via plugin Bevy compatible           Pas de deuxième simulation physique

  Audio                   Bevy Audio                                    Kira uniquement si un besoin démontré le justifie

  Scripts                 TypeScript compilé en JS + QuickJS embarqué   Tester le binding Rust, les limites et les builds avant généralisation

  Compilation TS          transpileur Rust ou bundler distribué         Résolution contrôlée, diagnostics TS séparés si nécessaire

  Données                 Serde, JSON, UUID                             Schémas versionnés indépendants de Bevy

  Modèles                 GLB/glTF 2.0                                  PNG/JPEG, WAV/OGG; KTX2 facultatif

  Profiling               tracing, diagnostics Bevy, Tracy facultatif   Mesurer CPU, GPU et mémoire
  ----------------------------------------------------------------------------------------------------------------------------------------------

Étape préalable : choisir une version stable de Bevy et vérifier la matrice bevy_egui / bevy_rapier3d / runtime JS. Ne pas supposer que les dernières versions sont compatibles. Épingler les versions après un spike sur les deux OS. Documenter les choix dans docs/adr/. Ne pas introduire winit, Rayon ou glam en versions concurrentes sans nécessité. Références : https://docs.rs/bevy/latest/bevy/ ; https://bevy.org/assets/ ; https://github.com/bevyengine/bevy/blob/main/Cargo.toml . Vérifier les API de la version retenue, les exemples ci-dessous sont des contrats à implémenter, non des API déjà existantes.

## 3. Architecture du dépôt

``` text
engine/
  Cargo.toml
  Cargo.lock
  rust-toolchain.toml
  crates/
    engine-core/       # IDs, schémas, composants, événements
    engine-assets/     # catalogue, import, cache
    engine-runtime/    # plugins, simulation, API gameplay
    engine-render/     # adaptateurs Bevy, matériaux stylisés
    engine-scripting/  # VM JS, bindings, compilation
    engine-editor/     # panneaux, commandes, gizmos
    engine-export/     # packaging et validation
    player/            # exécutable runtime sans éditeur
  sdk/engine.d.ts
  templates/empty-3d/
  examples/project-island/
  benchmarks/
  tests/fixtures/
  docs/adr/
  .github/workflows/
```

Dépendances dirigées : editor -\> runtime, assets, export ; player -\> runtime ; runtime -\> core, assets, render, scripting (via interfaces) ; aucun lien inverse vers editor. Éviter les cycles en plaçant les interfaces de commandes et d'événements dans core. Les modules sont des crates ou des modules internes selon la complexité réelle; ne pas créer des crates vides juste pour satisfaire l'arborescence.

### 3.1 Monde et composants

GameObject est une façade sur l'entité ECS. UUID stable sur disque, Entity Bevy uniquement en mémoire. Index UUID -\> Entity, références invalidées lors de destruction ou changement de monde. Transform local et calcul global par Bevy. Hiérarchie sans cycles, une racine par objet, ordre enfant stable. Unités : mètres, secondes, radians internes, degrés dans l'inspecteur, repère Y haut et -Z avant. Les composants sont des données, les systèmes opèrent sur des groupes d'entités. Pas d'héritage profond de GameObject.

Composants minimum : Name, Active, Transform, MeshRenderer, Camera, DirectionalLight, PointLight, Collider, RigidBody, CharacterController, Script, Animator, AudioSource, Health, Tag, PrefabInstance, UIAnchor. Désactivation héritée et testée; les objets désactivés ne simulent pas et ne rendent pas. Les composants natifs restent modifiables via registre de métadonnées typées : type, défaut, min/max, unités, sérialisation, validation, éditeur de champs.

### 3.2 Boucle et événements

Input -\> commandes gameplay -\> simulation fixe 60 Hz -\> événements de collision -\> application des commandes différées -\> interpolation/animation/caméra -\> extraction et rendu Bevy. Utiliser les schedules et l'ordre effectif du plugin Rapier sélectionné; ne jamais appeler le moteur physique deux fois. Limiter le rattrapage à 4 ticks par frame, journaliser les dépassements. Delta visuel borné, pause et pas-à-pas. Pas de promesse de déterminisme bit à bit interplateforme. Les callbacks scripts ne mutent pas directement le monde pendant une itération ECS; commandes validées aux frontières de phase.

## 4. Formats de projet et assets

``` text
MyGame/
  project.json
  scenes/Main.scene.json
  prefabs/Player.prefab.json
  assets/models/
  assets/textures/
  assets/audio/
  assets/materials/
  scripts/
  settings/input.json
  settings/render.json
  .engine/cache/     # ignoré Git
```

Exemple de scène (format proposé) :

``` json
{
  "schemaVersion": 1,
  "id": "scene-main",
  "name": "Main",
  "objects": [
    {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "name": "Player",
      "parent": null,
      "active": true,
      "components": {
        "Transform": {"position":[0,1,0],"rotation":[0,0,0,1],"scale":[1,1,1]},
        "CharacterController": {"speed":5,"jumpSpeed":6,"radius":0.35,"height":1.7}
      }
    }
  ]
}
```

IDs de ressources stables via fichiers .meta ou catalogue commité. Chemins relatifs normalisés, pas de chemins absolus ni traversée `..`. Sauvegarde atomique avec fichier temporaire et remplacement adapté à l'OS; backup de migration; refus d'écraser un format futur non reconnu. Préserver les composants inconnus lors de l'ouverture. Validation des UUID, références, types et cycles. Les fichiers générés ne polluent pas Git.

Import GLB/glTF, PNG/JPEG, WAV/OGG par glisser-déposer. Import asynchrone, miniature, message d'erreur actionnable, placeholder si asset absent. Réutiliser handles et meshes; libération lorsque plus référencés. Rechargement à chaud avec debounce, conserver le dernier asset valide. Prefab = sous-arbre réutilisable avec références stables locales, overrides simples par instance, pas de prefab imbriqué au MVP. Suppression/renommage avec diagnostic des références. Empêcher les glTF externes de sortir du dossier d'import.

## 5. Éditeur natif --- UX détaillée

``` text
+------------------------------------------------------------------+
| Project / Save        Play | Pause | Stop             Export    |
+--------------+--------------------------------+------------------+
| Scene Tree   | Viewport 3D                    | Inspector        |
| + Add object | Move Rotate Scale Local/World  | Name / Active    |
| Camera       |                                | Transform        |
| Sun          |    scène temps réel            | Mesh Renderer    |
| Player       |    grille + gizmo sélection    | Collider         |
| Ground       |                                | + Add Component  |
+--------------+--------------------------------+------------------+
| Assets / Console / Diagnostics                                   |
+------------------------------------------------------------------+
```

Écran d'accueil : New, Open, Recent, Open Project Island. Nouveau projet : nom + dossier, scène sol/caméra/lumière, pas de wizard complexe. Panneaux redimensionnables, thème sombre, mise à l'échelle HiDPI Retina, icônes cohérentes, tooltips, états vides utiles. Recherche d'objets et de composants. Palette de commandes Ctrl/Cmd+K si temps disponible.

-   Scene Tree : créer primitive/caméra/lumière/empty, sélectionner, renommer, dupliquer, supprimer, réorganiser, parentage glisser-déposer avec conservation du transform global. Interdire cycles; traiter les échelles non uniformes explicitement si décomposition impossible.
-   Viewport : caméra libre WASD/QE ou ZQSD configurable, clic droit, orbite Alt+clic, zoom molette, F focus. Picking, surbrillance, gizmo translation/rotation/échelle, local/global, snap configurable. Ne pas sélectionner à travers les panneaux. Rendu dans cible dédiée redimensionnée sans réallocation à chaque pixel de drag.
-   Inspector : édition des propriétés typées, sliders bornés, asset picker, ajout/retrait de composants avec dépendances explicites, affichage des erreurs. Pas de JSON obligatoire.
-   Assets : arborescence, recherche, import, glisser-déposer de modèles et prefabs dans scène. Console : info/warning/error, filtre et localisation script. Diagnostics : FPS, frame time, entités, draw calls si disponibles, mémoire estimée.
-   Undo/redo : commandes réversibles, historique borné, coalescer un drag en une opération; créations, suppressions, propriétés, parentage. Ctrl/Cmd+S, Z, Shift+Z, D; supprimer avec garde lorsqu'un champ texte est actif. Indicateur non sauvegardé; confirmation fermeture.

### 5.1 Play Mode

Au Play, snapshot des données d'édition vers un monde de simulation isolé; ressources GPU immuables partageables. Pas de duplication du renderer. Implémentation possible via sous-application ou reconstruction d'entités runtime à partir du snapshot avec séparation stricte des ressources. Le mode éditeur ne déclenche ni scripts ni physique gameplay. Pause stoppe simulation, Stop détruit entités runtime, VM, commandes, timers, audio et restaure exactement la scène éditée. Aucune modification runtime sauvegardée par défaut. Test automatisé de 20 cycles Play/Stop et vérification des fuites. Focus souris relâché sur Escape. Les erreurs ne ferment jamais l'éditeur.

## 6. Rendu 3D et identité visuelle

Réutiliser pipeline forward de Bevy, éclairage directionnel + ambiant, point lights limitées, ombres directionnelles avec distance et qualité réglables, anti-aliasing compatible GPU. Trois presets Low/Medium/High; résolution et échelle de rendu séparées de la résolution UI. VSync, limite FPS et rendu réduit lorsque fenêtre inactive. Couleurs sRGB pour albedo, espace linéaire pour normales/données. Transparence et alpha cutout testés; matériaux manquants visibles en magenta.

Deux matériaux MVP : Standard (base color, texture, roughness, metallic, normal) et Toon (2-4 bandes lumineuses, couleur d'ombre, rim light facultative, specular stylisé). Ombres lisibles et transitions douces; outlines facultatifs après validation du coût. Pas de pipeline différent par OS. Sky gradient et fog simple; eau stylisée opaque ou semi-transparente à normal animée, écume par masque, pas de réflexion SSR obligatoire. Herbe/arbres instanciés et vent vertex shader. Effets de particules simples : burst, lifetime, vitesse, gravité, couleur et taille, pool borné, billboards. Exemples de matériaux accessibles dans le navigateur d'assets.

## 7. Physique, contrôleurs et comportements natifs

Rapier : body static/dynamic/kinematic, colliders box/sphere/capsule, mesh statique pour décor, sensor, friction/restitution, layers/masks, raycast. Pas de mesh concave dynamique. Debug draw. CharacterController capsule avec mouvement résolu par shape cast, pente max 45°, marche 0,3 m, gravité, saut et grounded. Fixer les dimensions exactes selon convention Rapier (hauteur totale versus segment). Ne pas combiner téléportation frame par frame et simulation dynamique. Caméra third person orbitale avec pitch borné, smoothing indépendant du FPS et correction d'obstacles par sphere cast. FirstPerson en second si le planning le permet.

  ----------------------------------------------------------------------------------------
  Behavior natif          Paramètres essentiels           Test
  ----------------------- ------------------------------- --------------------------------
  ThirdPersonController   speed, sprint, jump, gravity    déplacer et sauter sur terrain

  FollowCamera            target, offset, damping         pas de traversée de mur

  Health                  max, current, invulnerability   dégâts, mort une fois

  Collectible             tag, amount, sound              ramassé une fois

  Interactable            radius, prompt, event           E uniquement à portée

  Trigger                 filter, once                    enter/exit fiables

  Rotator                 axis, speed                     animation indépendante du FPS

  AudioSource             clip, loop, volume, spatial     arrêt au Stop

  Animator                clips, state, transition        idle/run/attack

  Spawner                 prefab, interval, maxAlive      limite respectée
  ----------------------------------------------------------------------------------------

AI Chase et Door peuvent être implémentés dans les scripts de démonstration. Navigation complexe/navmesh hors MVP ; utiliser chemins simples par waypoints, steering et raycasts, avec limites explicites de comportement. Ne pas présenter un steering local comme une navigation universelle.

## 8. Scripting TypeScript

But : utilisateur écrit un fichier .ts dans son éditeur préféré, associe le script à un objet, puis Play sans compiler de Rust. SDK engine.d.ts pour autocomplétion. Le transpileur efface les types et produit des modules JS; la vérification de types nécessite une étape distincte. Résolution relative et module virtuel `engine`, pas de Node.js, npm arbitraire, réseau, FS ou process. QuickJS n'exécute pas TypeScript directement. Spike obligatoire sur compilation ARM64/x64, chargement modules, interrupt handler, limites mémoire et exceptions. Choisir une intégration compatible ou réévaluer Lua avec accord avant changement de langage.

``` ts
import { Behavior, Audio, type GameObject } from "engine";

export default class Crystal extends Behavior {
  amount = 1;
  private collected = false;

  onTriggerEnter(other: GameObject) {
    if (this.collected || !other.hasTag("Player")) return;
    this.collected = true;
    this.events.emit("crystal.collected", { amount: this.amount });
    Audio.play("audio/crystal.ogg");
    this.object.destroy();
  }
}
```

Contrat lifecycle : onStart, onUpdate(dt), onFixedUpdate(dt), onTriggerEnter/Exit, onDestroy; événements collision si configurés. onStart une fois par instance, onDestroy best effort. Propriétés exposées via manifeste explicite typé (nombre, bool, texte, vec3, asset ref, object ref), valeurs par défaut et validation; pas de réflexion TS magique. Les types d'identifiants événements sont documentés. API minimale : GameObject find/tag/get/set transform/enable/destroy, Scene instantiate/load, Input pressed/held/axis, Physics raycast, Events emit/subscribe, Audio play, UI setText/setVisible, Time, Log. Renvoyer erreur contrôlée sur handle obsolète. Pas de pointeurs Rust exposés.

Une VM par monde jouable pour MVP, une instance par script/entité, pas une VM par objet. Execution séquentielle des callbacks JS, mutation différée, pas d'appel natif non borné; prioriser opérations natives groupées. Budget initial 2 ms CPU scripts/frame en scène de démo, timeout de callback configurable et limite mémoire initiale 32 MiB à ajuster; interrupt handler testé avec boucle infinie; callbacks natifs bornés également. Interdire eval/import arbitraire si possible. Ce n'est pas une garantie d'isolation contre du code hostile; projets non fiables à ouvrir avec scripts désactivés par défaut. Catch exceptions et désactiver composant fautif. Nettoyage subscriptions au Stop.

Hot reload MVP : recompilation automatique en mode édition; en Play, rechargement par restart de scène avec message explicite. Préservation d'état à chaud ultérieure. Dernière version compilée valide conservée pour édition, mais export bloqué si sources invalides.

## 9. UI, audio, animation, input, sauvegarde

UI runtime via Bevy UI : Canvas, Panel, Text, Image, Button, ProgressBar; anchors, flex layout simple, résolution de référence 1920x1080, adaptation 16:9 et ratios usuels. Inspecteur des propriétés et aperçu; pas de clone Figma au MVP. UI intercepte clics, support clavier pour menu. Audio : musique 2D, effets 3D si backend supporte la fonction, volume master/music/sfx, atténuation distance, limite 24 voix initiale. Animation : importer clips GLB, jouer/boucler, transition idle/walk/run/attack/hit/death; root motion hors MVP, déplacement contrôlé par physique. Actions input move, look, jump, sprint, attack, interact, pause ; clavier AZERTY/QWERTY via mappings configurables, souris, manette optionnelle. Sauvegardes jeu dans répertoire application par OS, JSON versionné et atomic write; MVP Project Island peut simplement proposer checkpoints en mémoire et restart. Aucun fichier utilisateur enregistré dans le dossier installé.

## 10. Export et distribution

Player natif indépendant, scènes/assets/scripts packagés après validation des références; aucune dépendance editor dans graphe Cargo du player. Build release, features réduites et symboles séparés si approprié. Export via template player précompilé pour cible, copie des assets utilisés (ou tous les assets déclarés pour refs dynamiques), manifeste de build, scripts compilés, vérification de hash. Format runtime initial dossier simple, pas de format archive maison obligatoire. Windows .exe + dossier data dans ZIP; macOS .app avec Resources, Info.plist, architecture ARM64; signature/notarisation documentées pour distribution publique. Le MVP garantit d'abord export de la plateforme hôte. Cross-export Windows depuis Mac possible avec templates Windows produits en CI, mais tests sur Windows obligatoires; pas de promesse de cross-compilation/signature automatique. Aucun SDK exigé chez l'utilisateur pour un export à partir de templates fournis. Erreurs de packaging claires, ne pas écraser un dossier non reconnu. Test sur machine propre sans Rust, Node ni éditeur.

## 11. Optimisation et budget mesurable

Ne pas réécrire le renderer avant profilage. Réutiliser batching, frustum culling, tâches Bevy; vérifier effectivement leur activation. Cache des handles, éviter allocations par frame dans hot paths, ECS queries ciblées, instancing pour végétation, LOD manuel simple avant LOD automatique. Chargement asynchrone CPU, uploads GPU étalés si nécessaire. Pas de texture streaming ou occlusion complexe sans preuve de besoin. Profiler chaque système ajouté. Limiter les lumières ombrées, résolution des ombres, transparence et overdraw. Pas de busy loop lorsque l'éditeur est inactif.

  ----------------------------------------------------------------------------------------
  Mesure cible (non garantie)                      Budget initial
  ------------------------------------------------ ---------------------------------------
  Project Island 1080p medium                      60 FPS stables, p95 frame \<= 16,7 ms

  Objectif haut sur M3 Pro et PC milieu de gamme   120 FPS si possible, 8,33 ms

  Simulation CPU fixe                              \<= 4 ms p95

  Script CPU total                                 \<= 2 ms p95

  RAM scène vide éditeur                           \<= 300 MiB, stretch à mesurer

  RAM Island runtime                               \<= 600 MiB

  Démarrage éditeur à froid                        \<= 2 s stretch

  Play/Stop scène simple                           \<= 1 s stretch

  Taille éditeur compressé                         \<= 100 MiB stretch

  Runtime vide compressé hors assets               \<= 30 MiB stretch

  Demo complète compressée                         \<= 100 MiB objectif
  ----------------------------------------------------------------------------------------

Mesures release hors debugger, 1080p réellement rendu (pas Retina implicite), VSync off pour débit, 10 s échauffement + 60 s capture, trois répétitions, FPS médian et p95/p99 frame time, pas uniquement moyenne. Cold start séparé du warm cache. Matériel de référence : Mac M3 Pro ARM64 et PC Windows x64 GPU DX12 milieu de gamme (modèle exact à fixer); noter OS, GPU, RAM, drivers. Mesurer RSS et mémoire GPU séparément en tenant compte de la mémoire unifiée Apple. Scènes benchmark : vide, 1000 cubes mêmes matériaux, 100 bodies physiques, 100 scripts, île réelle. Rapports versionnés; avertir régression \>10% reproductible. Les budgets se valident sur matériel réel, pas via suppositions.

------------------------------------------------------------------------

# PARTIE II --- PROJECT ISLAND

## 12. Pitch et périmètre du jeu vitrine

Action-aventure 3D solo en troisième personne, 10--15 min, île mystérieuse. Explorer, récupérer trois cristaux, activer trois sanctuaires, ouvrir un temple puis vaincre le gardien. Projet intégralement éditable et exportable avec les mêmes outils que tout autre jeu. Inspiré de la lisibilité des aventures cel shading, sans copier personnages, assets ni univers protégés. DA originale, assets originaux ou sous licences compatibles documentées.

Périmètre strict : une île d'environ 250 x 250 m (surface praticable plus petite), une scène temple séparée si transition validée, un personnage, deux variantes d'ennemi à partir d'un même rig, un boss simple, trois énigmes, un PNJ, un menu, un écran victoire. Pas de craft, inventaire à cases, dialogues ramifiés, monde ouvert massif, natation, multijoueur, cycle journalier obligatoire.

## 13. Direction artistique et production d'assets

Look cel shading moderne, formes arrondies et lisibles, palettes chaudes, silhouettes nettes, textures simples, eau turquoise, végétation verte, pierre crème et cristaux cyan. Éclairage soleil fin d'après-midi, ombres bleu-violet. Pas de photoréalisme. Éviter le bruit visuel; accent couleur par zone. Caméra proche, horizon lisible. UI minimaliste avec coeurs/HP et compteur 0/3. Assets procéduraux hors runtime ou via outil de génération à seed fixe, exportés en GLB/scene/prefab éditables. Ne pas générer tout un niveau à chaque frame ni masquer une scène codée en Rust derrière un fichier vide.

  ------------------------------------------------------------------------------------------------------------
  Asset                               Quantité / budget indicatif
  ----------------------------------- ------------------------------------------------------------------------
  Personnage                          1, 5--12k triangles, rig simple

  Ennemi                              1 mesh + variante couleur, 2--5k triangles

  Boss                                1, 5--12k triangles

  Arbres                              3 variantes, 300--1500 triangles, instancing

  Rochers                             4 variantes, 100--600 triangles

  Herbe                               quelques touffes instanciées, alpha cutout

  Maisons                             2--3 modules, portes et fenêtres distinctes

  Ruines                              8 modules réutilisables

  Objets                              caisse, plaque, cristal, autel, porte, panneau

  Terrain                             mesh chunké, collisions simplifiées

  Textures                            atlas 512/1024; 2048 exceptionnel

  Audio                               musique boucle, vent, mer, pas, attaque, hit, cristal, porte, victoire
  ------------------------------------------------------------------------------------------------------------

Utiliser des primitives placeholders d'abord; remplacer progressivement par assets originaux. Chaque asset importé possède source/licence. Matériaux partagés, pas une instance unique par brin d'herbe. Budgets à mesurer, pas des plafonds arbitraires bloquants.

## 14. Level design

``` text
                 NORD
            [TEMPLE / BOSS]
                   |
   [RUINES S3] --- carrefour --- [VILLAGE S2]
                   |
             [FORET S1]
                   |
              [PLAGE]
                 SUD
```

Distances courtes, chemins visuellement guidés, temple visible depuis certaines zones. Limite île par eau non navigable et falaises; chute -\> respawn checkpoint. Aucun mur invisible au milieu du chemin. Chaque zone peut être visitée dans l'ordre souhaité après tutoriel.

  ------------------------------------------------------------------------------------------------------------------
  Zone                                         Durée Interaction / technologie
  --------------------- ---------------------------- ---------------------------------------------------------------
  Plage                                        2 min mouvement, saut, caméra, panneau tutoriel, premier checkpoint

  Forêt                                        3 min deux ennemis, cristal, ombres, végétation instanciée

  Village                                      2 min PNJ et plaque de pression activée avec caisse physique

  Ruines                                       3 min trois plateformes, saut, cristal, particules

  Temple                                    3--5 min porte conditionnelle, boss, transition, victoire
  ------------------------------------------------------------------------------------------------------------------

S1 : vaincre deux ennemis puis récupérer cristal; S2 : pousser une caisse sur plaque, ouvrir coffre; S3 : petite section de plateformes menant au cristal. Chaque cristal est associé à un sanctuaire unique; interaction à l'autel l'active, couleur et son modifiés. Le joueur peut récupérer un cristal même après avoir quitté la zone. Une fois les trois actifs, porte du temple déverrouillée. Aucun puzzle ne peut bloquer définitivement la partie : reset caisse si hors zone, checkpoint et respawn cristal si chute.

## 15. Gameplay détaillé

  Action                       Valeur de départ
  ---------------------------- ------------------------------------------
  Marche/course                4,5 / 7 m/s
  Saut                         vitesse verticale 6 m/s, gravité 18 m/s²
  Vie                          100 HP
  Attaque                      épée, 25 dégâts, cooldown 0,55 s
  Portée attaque               1,6 m, hitbox face au joueur
  Invulnérabilité après coup   0,65 s
  Interaction                  2 m, touche E
  Caméra                       distance 4,5 m, hauteur cible 1,5 m

Inputs : ZQSD/WASD, souris, Space, Shift, clic gauche, E, Escape. Mouvement relatif à caméra, diagonales normalisées, saut au sol uniquement; coyote time 0,1 s facultatif. Attaque par fenêtre hitbox synchronisée avec animation; une cible touchée une fois par swing. Feedback : flash, léger recul, effet particules, son; pas de secousse excessive, option désactivation. Mort : fondu court et respawn, HP restaurés, sanctuaires déjà activés conservés; définir clairement quels ennemis respawnent (ceux du segment courant). Pas de perte irréversible de progression.

### 15.1 Ennemis

Slime / gardien mineur : 50 HP, vitesse 2,5 m/s, détection 8 m et leash 14 m, attaque 10 dégâts, anticipation 0,5 s, cooldown 1,4 s. FSM Idle -\> Chase -\> Windup -\> Attack -\> Recover -\> Chase; Hit/Dead et ReturnHome. Line of sight par raycast, waypoints autour d'obstacles prédéfinis; penser aux cas bloqués et retour home. Deux variantes visuelles, pas de système IA générique complexe.

### 15.2 Boss

Gardien du temple : 200 HP, arène circulaire, phase 1 : attaque de proximité télégraphiée et récupération ; phase 2 sous 50% HP : attaque de zone télégraphiée par cercle au sol. Dégâts 20/25, cooldown 2--3 s, fenêtre vulnérable 1 s. Pas de nouveaux systèmes hors moteur. Joueur peut recommencer le combat depuis entrée temple. Mort déclenche animation, désactive hitboxes et écran victoire avec temps écoulé. Aucune attaque après mort.

### 15.3 UI et progression

Menu Play/Settings/Quit, HUD HP et sanctuaires activés, prompts contextuels, pause Resume/Restart/Quit, victoire Replay/Main Menu. Paramètres : volumes, sensibilité souris, qualité, résolution/fenêtré, camera shake. GameState : Menu, Playing, Paused, Victory; registre unique de trois IDs sanctuaires (idempotent). Sauvegarde ou checkpoint en mémoire pour MVP; si sauvegarde disque implémentée, versionner IDs, position checkpoint et progression, jamais entités ECS. Temple charge après confirmation de disponibilité des assets; écran chargement si nécessaire.

## 16. Implémentation de Project Island avec le SDK public

``` text
examples/project-island/
  project.json
  scenes/{Menu,Island,Temple}.scene.json
  prefabs/{Player,Slime,Boss,Crystal,Shrine,Crate,PressurePlate}.prefab.json
  scripts/{GameState,Crystal,Shrine,EnemyAI,BossAI,Door,NPC,HUD,Checkpoint}.ts
  assets/{models,textures,materials,audio}/
  settings/{input,render}.json
  LICENSE-ASSETS.md
```

Tout script Island utilise uniquement engine.d.ts. Toute fonctionnalité manquante est ajoutée au moteur comme API générique, documentée et testée avec un projet différent minimal. Événements : crystal.collected(id), shrine.activated(id), player.died, boss.defeated, objective.changed. Les transitions de quêtes sont idempotentes. Tests : double collision cristal, activation répétée, mort avec cristal, retour temple, boss touché deux fois par swing, reprise pause, caisse reset. Démo commercialisable techniquement mais contenu prévu uniquement comme vitrine.

## 17. Matrice de validation moteur par la démo

  ---------------------------------------------------------------------------------------------------------------
  Mécanique               Capacité moteur                       Critère d'acceptation
  ----------------------- ------------------------------------- -------------------------------------------------
  Plage                   caméra, input, character controller   10 min de mouvement sans traverser sol

  Forêt                   instancing, matériaux toon            qualité cohérente et frame budget

  Cristaux                triggers, scripts, audio              comptage exact une fois

  Caisse                  rigid body, forces                    plaque active/désactive correctement

  Village                 UI, interactions                      prompt seulement à portée

  Ruines                  collisions, animation, checkpoint     chute récupérable

  Temple                  chargement scène                      pas de références runtime périmées

  Boss                    scripts, animation, particules        combat complet, victoire une fois

  Export                  packaging                             même progression sur Mac et Windows

  Modification            éditeur                               changer vitesse/couleur/placer ennemi sans Rust
  ---------------------------------------------------------------------------------------------------------------

------------------------------------------------------------------------

# PARTIE III --- PLAN DE RÉALISATION

## 18. Jalons et ordre de développement

Chaque jalon termine sur une build jouable et tests verts. Ne pas commencer le jalon suivant si le précédent ne fonctionne pas sur plateforme cible ou si un blocage n'est pas documenté. Priorités P0 = indispensable, P1 = après tranche verticale.

### M0 --- Spike multiplateforme (P0)

-   [ ] Workspace, toolchain, dépendances verrouillées, CI Windows/macOS ARM64 (runner adéquat ou machine réelle).
-   [ ] Fenêtre Bevy, cube, caméra, egui, import GLB, body Rapier, script JS exécuté et interrompu.
-   [ ] Build release sur deux OS, ADR sur versions et éventuels blocages.

### M1 --- Tranche verticale éditeur (P0)

-   [ ] New/Open, scene JSON, UUID, arbre, inspecteur Transform, création primitives.
-   [ ] Viewport picking/gizmo, sauvegarde, undo/redo.
-   [ ] Play/Stop isolé, export runtime minimal.
-   [ ] Validation : cube créé dans éditeur visible dans player exporté, scène identique après Stop.

### M2 --- Gameplay générique (P0)

-   [ ] Import GLB, matériaux standard/toon, collisions, ThirdPerson, FollowCamera.
-   [ ] Prefabs, triggers, input actions, Health, Audio, Animator, UI de base.
-   [ ] TS-\>JS, SDK, champs exposés, callbacks, erreurs et délais limites.
-   [ ] Validation : mini scène joueur + pièce + porte produite entièrement via éditeur, testée sur les deux OS.

### M3 --- Island graybox (P0)

-   [ ] Terrain simple et quatre zones, trois cristaux, puzzles, ennemis, boss, victoire.
-   [ ] Checkpoints, menu, HUD, audio placeholder.
-   [ ] Parcours complet sans commande développeur et aucun code Rust Island.

### M4 --- Island visuel (P0/P1)

-   [ ] Remplacement des placeholders visibles, toon, terrain, végétation, eau, éclairage, animations, audio.
-   [ ] P1 : outlines, vent avancé, particules enrichies, preset rétro, contrôle FPS.
-   [ ] Profilage, réduction surcoûts et polish gameplay.

### M5 --- Livraison (P0)

-   [ ] Export hôte Mac et Windows, test machine propre, dossiers et licences corrects.
-   [ ] Tutoriel 10 min, SDK docs, projet exemple, captures, rapport benchmark, limitations connues.
-   [ ] Test utilisateur novice : créer une scène, ajouter un contrôleur, placer une pièce, jouer, exporter.

Pas de durée garantie : projet ambitieux même en s'appuyant sur Bevy. Estimer après M0/M1; réduire P1 avant de sacrifier fiabilité du cœur ou support des deux OS.

## 19. Tests et qualité

Commandes CI : cargo fmt --all --check ; cargo clippy --workspace --all-targets -- -D warnings (adapter exceptions documentées) ; cargo test --workspace ; cargo build --release pour éditeur/player avec features appropriées. Tests sans fenêtre pour systèmes ECS, sérialisation roundtrip, migrations, cycles parentage, commandes inverse, refs prefab, validation paths, script timeout et événements. Tests d'intégration GPU sur machines réelles : resize, HiDPI, shader compile Metal/DX12, import modèles, focus input, audio, export. Test de stress 20 Play/Stop et ouverture de 5 projets, mémoire stabilisée après warmup; test scénario Island complet avec input simulé ou tester manuel documenté. Ne pas confondre build réussi et jeu validé. Journaliser anomalies, repro et OS.

Definition of Done : code implémenté, pas de bouton factice, pas de TODO critique, erreurs remontées, tests pertinents, documentation mise à jour, preuve de fonctionnement, pas de régression mesurée non expliquée. Les fonctionnalités non disponibles sont masquées ou explicitement désactivées, jamais simulées.

## 20. Instructions opérationnelles pour Claude Code

1.  Lire ce document intégralement, inspecter le dépôt existant, ne pas supprimer le travail préexistant.
2.  Créer docs/PLAN.md avec tâches M0-M5, docs/adr/ pour décisions, docs/STATUS.md pour vérifications réellement exécutées.
3.  Commencer uniquement M0, puis M1. Vérifier documentation des versions choisies avant d'écrire les intégrations. Ne pas inventer les API Bevy/Rapier/egui.
4.  Livrer des incréments petits et compilables. Après chaque changement majeur lancer fmt, check, tests ciblés puis smoke test si environnement graphique disponible. Ne jamais prétendre avoir testé un OS inaccessible.
5.  Si incompatibilité dépendances, documenter et choisir une version compatible; ne pas changer Rust, Bevy ou TypeScript sans expliquer le compromis et demander accord si changement majeur.
6.  Ne pas ajouter réseau, IA, renderer custom, multijoueur ou éditeurs avancés avant achèvement M5. Ne pas optimiser au hasard : fournir profil avant/après.
7.  Utiliser les assets de démo comme données, non comme exceptions dans les systèmes du moteur. Aucun hardcode de nom d'objet ou path Island dans engine-runtime.
8.  À chaque jalon, fournir : fichiers modifiés, commande de lancement exacte, scénario manuel, résultats de tests réels, métriques disponibles, blockers et prochaine tâche. En cas de fonctionnalité non testable dans l'environnement, la signaler explicitement.

## 21. Critère final de réussite

Sur un Mac Apple Silicon et un PC Windows, un utilisateur ouvre Project Island, joue du début à la victoire, arrête Play sans altérer la scène, modifie un matériau, duplique un ennemi, change la vitesse du joueur, sauvegarde, relance et exporte son propre jeu sans modifier Rust. Le jeu exporté fonctionne hors ligne indépendamment de l'éditeur. Les performances et limitations sont documentées. C'est cela qui prouve la promesse du moteur, pas une longue liste de fonctionnalités.
