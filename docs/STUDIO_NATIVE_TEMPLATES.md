> Note du 2026-12-01 : les templates se développent désormais un à la fois, chacun validé par un vrai jeu (voir la stratégie dans `docs/PLAN.md`). Seuls Empty 3D et First Person sont disponibles ; Third Person et Top Down sont repassés en « Coming Soon », sans rien supprimer. Ce document reste la référence de ce que chaque template devra être.

# D2O Studio — Native Game Templates

Version 3 — Remplace la v2 : Empty 3D est réintégré au MVP, sans démo dédiée.

## 1. Mission

Ce document est une spécification pour Claude Code. D2O Studio est un éditeur macOS natif SwiftUI/AppKit, avec moteur Rust/Bevy/wgpu et scripting TypeScript. Le moteur et les templates natifs sont gratuits et open source. Les kits commerciaux du futur D2O Store sont distincts.

Objectif : **From idea to playable in seconds.** Un utilisateur crée un projet, clique sur Play et contrôle immédiatement un personnage lorsque le template comporte un joueur. Trois démos officielles remplacent SUNBOUND comme vitrines du MVP. Elles doivent partir des templates publics, sans modification spécifique du moteur.

## 2. Audit obligatoire avant implémentation

- Lire les spécifications existantes et inspecter le dépôt, les versions des dépendances, le format de scène, les composants, les entrées, le cycle Play/Stop et l'export.
- Identifier ce qui existe, ce qui manque et les incompatibilités. Ne pas inventer d'API ni remplacer une architecture fonctionnelle sans justification.
- Présenter un plan incrémental, les fichiers concernés et les tests. Réutiliser les systèmes existants.
- Les noms de composants ci-dessous sont des contrats fonctionnels proposés, pas des API déjà disponibles.

## 3. Périmètre et priorités

| Template | Priorité | Usage |
|---|---|---|
| First Person | P0 | FPS, exploration |
| Third Person | P0 | Aventure, action TPS |
| Top Down | P0 | RPG, action, horde |
| Empty 3D | P0 | Scène vierge, création libre |
| Platformer | Coming Soon | Plateformes 3D |
| Isometric | Coming Soon | Stratégie, simulation |

Empty 3D, FPS, TPS et Top Down sont livrés au MVP. Seuls les trois templates de gameplay disposent d’une démo officielle. Les autres cartes sont visibles mais désactivées, sans projet factice ni téléchargement. Ne pas implémenter leurs systèmes spécifiques maintenant. Pas de marketplace, multijoueur ni éditeur visuel de scripts dans ce lot.

## 4. UX macOS — New Project

Fenêtre native inspirée du sélecteur de projets Xcode : titre Choose a Template, grille de cartes avec aperçu réel du template, nom, description et catégorie. Cartes disponibles : Empty 3D, First Person, Third Person, Top Down. Cartes futures : badge Coming Soon, non sélectionnables, aucune action Continue possible pour elles ; utiliser un aperçu conceptuel explicitement identifié ou une icône. Sélection unique, navigation clavier, VoiceOver, focus visible, support Retina et thème système. Boutons Cancel et Continue ; double-clic ou Return valide la sélection. Étape suivante : Project Name, Location (sélecteur Finder), Create. Afficher les erreurs de nom, droits ou dossier existant sans écraser les données. Retour possible sans perdre la sélection.

Style : graphite en mode sombre, SF Pro système, SF Symbols, accent orange D2O #FF6633 (remplacé le 2026-12-01 par le bleu glacier #38BDF8 de Hydro) avec contraste suffisant. Aperçus cohérents, sans marketing excessif. Interface anglaise initiale, chaînes localisables. Après création : ouvrir la scène principale, cadrer le niveau et sélectionner le joueur si présent. Play accessible immédiatement. Aucun compte ni réseau requis.

## 5. Architecture des templates

Les templates sont des projets de données, non des branches du moteur. Ils utilisent exactement les mêmes composants, systèmes, inspecteurs et API publiques que les projets utilisateurs. Aucun `if template == fps` dans la boucle runtime. Les variations sont des configurations et compositions de composants.

Proposition de structure (adapter au format existant) :

```text
Templates/
  third-person/
    template.json
    preview.png
    project/
      project.d2o
      scenes/Main.scene
      assets/
      scripts/
      LICENSES/
```

Manifest : identifiant stable, nom, description, catégorie, version du template, version de schéma, compatibilité moteur, chemin de l'aperçu et de la scène de démarrage, liste des licences. Les chemins sont relatifs. Distribuer les templates dans les ressources de l'application ou via le mécanisme natif existant.

Création : valider le manifest et la destination, copier dans un dossier temporaire voisin, initialiser les métadonnées et identifiants du projet selon le format existant, préserver les références internes, vérifier les assets, puis finaliser atomiquement si possible. En cas d'échec, nettoyer uniquement les fichiers temporaires créés. Ne jamais modifier le template original. Deux projets issus du même template doivent être indépendants. Ne pas écraser un projet existant. Les mises à jour du moteur ne remplacent pas les scènes utilisateur ; migrations versionnées et sauvegarde si nécessaire.

## 6. Composants génériques

| Famille | Contrats fonctionnels |
|---|---|
| Core | Transform, hiérarchie, activation, identifiants stables |
| Rendering | Mesh Renderer, Material, Light, Camera |
| Physics | Collider, Rigidbody, Trigger, Character Controller |
| Movement | Move, Jump, Sprint, Crouch (selon besoin) |
| Camera | First Person, Third Person, Top Down |
| Input | Action Map, bindings clavier/souris/manette |
| World | Spawn Point, Checkpoint, Kill Zone |
| Gameplay | Interactable, Collectible, Health, Damage (nécessaires aux démos, pas forcément aux scènes de base) |
| Animation | Animator, états idle/walk/run/jump (si pipeline prêt) |
| Audio | Audio Source, Audio Listener |

Le contrôleur de personnage doit utiliser le système physique existant, gérer sol, gravité, pentes, obstacles et saut. Éviter de déplacer directement un transform à travers les colliders. Les systèmes utilisent le delta temporel approprié et la simulation physique à pas fixe. Les composants exposent leurs paramètres dans l'inspecteur avec unités, valeurs par défaut, limites, tooltips et undo/redo. La caméra et le déplacement restent découplés. Les références sont sérialisables et résolues après chargement. Les systèmes avancés (navigation, combat, inventaire) ne bloquent pas les templates de base.

## 7. Spécifications par template

Les valeurs suivantes sont des points de départ à ajuster après test. Convention : mètres, secondes, degrés dans l'UI ; respecter les axes du moteur.

### Empty 3D — P0

Scène minimale : une caméra principale, une lumière directionnelle et un environnement par défaut. Aucun sol imposé, personnage, contrôleur, script de gameplay ou asset superflu. Utiliser les mêmes composants et le même format de scène que les autres templates. Empty 3D constitue la base conceptuelle commune des trois templates de gameplay, sans dépendance runtime entre projets.

Validation : créer, ouvrir, sauvegarder et exporter la scène hors ligne ; Play affiche la vue de la caméra sans erreur, même sans joueur. Ajouter une primitive et modifier son matériau depuis Studio, puis vérifier le résultat en Play. Aucune démo officielle dédiée.

### Third Person — P0

Scène : sol 30 × 30 m, obstacles, rampe, petite plateforme, zone de respawn, lumière et joueur capsule ou mannequin original. Caméra orbitale avec suivi et évitement des obstacles. Déplacement relatif à la caméra, rotation vers la direction de déplacement, marche, sprint, saut, gravité. Paramètres initiaux : marche 4 m/s, sprint 7 m/s, hauteur de saut 1,2 m, gravité 9,81 m/s², caméra à 4 m, hauteur cible 1,5 m, FOV vertical 60°. Limiter le pitch et éviter les traversées de murs. Respawn si chute. Animations si disponibles, sinon mannequin statique clairement identifié. Aucun combat obligatoire.

Validation : marcher, courir, sauter, monter la rampe, heurter un mur, orbiter, tomber et réapparaître. Modifier la vitesse dans l'inspecteur puis constater le résultat. Ce template est le point de départ de la démo inspirée de Super Mario 64.

### First Person — P0

Scène : petite arène graybox, murs, portes ouvertes, rampe, obstacle bas, objet interactif de test si système disponible. Capsule avec caméra à hauteur des yeux (1,65 m), yaw/pitch, marche 4 m/s, sprint 7 m/s, saut 1 m, accroupissement 2 m/s si supporté. Vérifier l'espace libre avant de se relever. FOV vertical 70°, pitch limité. Capture souris uniquement dans le jeu, libération avec Escape ou Stop ; aucune capture permanente. Raycast d'interaction 3 m si disponible. Aucun système d'armes nécessaire.

Validation : collisions, mouvement relatif à la vue, saut, capture/libération souris, interaction éventuelle et export.

### Top Down — P0

Scène : arène avec obstacles et collectibles de test si disponibles. Caméra perspective inclinée ou orthographique configurable, suivi doux, déplacement sur plan horizontal à 5 m/s. Orientation vers le curseur via intersection rayon/plan ; conserver la dernière direction valide si intersection impossible. Manette : orientation via stick droit si disponible. Ne pas imposer le tir automatique. Validation : déplacement diagonal normalisé, caméra stable, collisions, orientation et respawn.

## 8. Input et comportement Play/Stop

Actions configurables : Move, Look, Jump, Sprint, Crouch, Interact, Pause, Select, Zoom, Pan. WASD et ZQSD via bindings alternatifs ou positions physiques documentées ; flèches si pertinentes. Espace saut, Shift sprint, Ctrl/C accroupissement, E interaction, Escape libère le curseur. Manette si backend disponible : sticks, bouton sud saut, gâchettes/boutons selon action. Ne pas intercepter les raccourcis macOS hors viewport de jeu. Gérer perte de focus, déconnexion manette et touches bloquées.

Play utilise une instance runtime séparée ou un snapshot isolé selon architecture. Stop restaure la scène d'édition, sans persister les mutations de gameplay. Les modifications intentionnelles de l'éditeur suivent les règles de sauvegarde existantes. Pause et reprise ne doivent pas accumuler un delta excessif. Aucun asset du template ne dépend d'un chemin absolu du dépôt.

## 9. Assets et licences

Utiliser des primitives ou assets originaux/redistribuables. Inclure les notices de licences et attributions nécessaires. Code des templates sous MIT si compatible avec les dépendances ; assets sous licences explicites. Aucun asset commercial tiers sans droit de redistribution. Aperçus générés depuis les scènes réelles. Pas de téléchargement au premier lancement. Garder les projets légers ; partager les ressources système immuables uniquement si l'export autonome reste garanti.

## 10. Frontière avec D2O Store

Les templates gratuits fournissent les fondations jouables. Les kits payants apportent du contenu et des systèmes avancés : armes, IA, inventaire, quêtes, niveaux, animations, VFX. Aucun composant essentiel ne doit être artificiellement verrouillé. Prévoir des identifiants et manifests compatibles avec une future importation de packages, sans développer paiement, DRM ou marketplace maintenant.

## 11. Tests et critères d'acceptation

- Création de chaque template actif depuis l'UI dans un dossier vide et hors ligne.
- Ouverture, sauvegarde, fermeture, réouverture : mêmes références et paramètres.
- Deux copies indépendantes ; modification d'une copie sans effet sur l'autre.
- Échec propre sur dossier non accessible, nom invalide, manifest corrompu, destination existante.
- Play/Stop répété 20 fois sans fuite manifeste, crash ni mutation de scène non voulue.
- Tests de comportement propres à chaque template ; vérifier clavier AZERTY/QWERTY, souris et trackpad, manette si supportée.
- Export macOS ARM64 autonome, lancé hors du dépôt, sans accès réseau ni éditeur.
- Mesurer création, Play, FPS et mémoire sur machine de référence Apple Silicon ; objectifs indicatifs : création <10 s, Play <1 s, 60 FPS stables sur scènes simples à résolution documentée. Publier mesures et écarts, ne pas prétendre les atteindre sans test.
- Tests automatisés : validation manifest, sérialisation, copie, références, actions input et logique de mouvement ; tests manuels UI et rendu.

## 12. Démos officielles — D2O Showcase

Les templates sont des scènes de départ neutres ; les trois templates de gameplay sont immédiatement jouables. Empty 3D reste une scène minimale sans démo associée. Les démos sont trois projets distincts, complets, gratuits, éditables et exportables, construits à partir de ces templates. Les références commerciales ci-dessous décrivent les mécaniques, pas une autorisation de copier leurs assets, niveaux, personnages, sons, logos ou marques. Utiliser des identités originales ; noms de travail provisoires, à valider ultérieurement.

### 12.1 FPS — DOOM-like (nom de travail : INFERNO)

- Référence : DOOM classique, combat rapide, ambiance rétro 3D. Une petite map originale de 3 à 5 salles, couloirs et porte de sortie.
- Boucle : explorer, tirer, éliminer les ennemis, récupérer soins et munitions, atteindre la sortie. Durée cible 2 à 4 minutes.
- Une arme hitscan (cadence, dégâts, portée et munitions configurables), un type d'ennemi, deux types de pickups. Ennemis avec poursuite et attaque simple, trajectoires adaptées à la petite map ; pas de navmesh complexe obligatoire.
- HUD : santé, munitions, réticule ; victoire, mort, restart. Effets d'impact, flash de tir, sons originaux, éclairage contrasté, textures rétro originales ou primitives.
- Hors scope : arsenal complet, boss, réseau, niveaux multiples, secrets complexes, reproduction exacte de DOOM ou de son moteur.
- Validation : tirs touchent les cibles, ennemis infligent des dégâts, pickups fonctionnent, sortie déclenche la victoire, restart restaure l'état initial.
- Vitrine Studio : construction de salles, duplication d'objets, matériaux, éclairage, colliders, raycast, audio, scripts et HUD. Montrer une modification de cadence et de lumière suivie de Play.

### 12.2 TPS — Super Mario 64-like (nom de travail : STARHOP)

- Une petite île ou arène colorée originale d'environ 30 × 30 m, personnage original, caméra orbitale, plateformes, rampe, 10 pièces et un objectif final original.
- Boucle : courir, sauter, explorer, collecter les pièces et atteindre l'objectif. Durée cible 2 à 3 minutes. Aucun combat requis.
- Contrôleur TPS réutilisé ; réglages de vitesse, accélération, saut et caméra. Une plateforme mobile si le contrôleur la supporte ; checkpoint et respawn après chute. Animations idle/run/jump simples si pipeline prêt ; sinon animation procédurale du personnage original.
- HUD : pièces collectées, objectif, victoire et restart. Direction artistique low poly colorée, ombres douces, particules de collecte.
- Hors scope : monde ouvert, multiples niveaux, mouvements acrobatiques complexes, personnages ou niveaux Nintendo. Le template Platformer reste Coming Soon : les capacités nécessaires sont des composants génériques du TPS.
- Validation : parcours réalisable, caméra sans traversée majeure, collecte unique par pièce, chute et respawn, objectif déverrouillé après collecte, restart.
- Vitrine Studio : placement des plateformes, édition des matériaux, contrôleur et caméra, triggers, animation et UI. Montrer le déplacement d'une plateforme et le réglage du saut en direct.

### 12.3 Top Down — Horde zombie (nom de travail : ZOMBLAST)

- Une arène originale compacte, caméra inclinée, personnage contrôlé au clavier et visée souris. Un type de zombie, une arme, trois vagues progressives (ex. 10, 20, 30 ennemis), durée cible 2 à 3 minutes.
- Boucle : se déplacer, viser, tirer, éviter les zombies, survivre aux vagues. Spawn hors de la zone immédiate du joueur, poursuite simple, dégâts de contact avec délai, santé, score et compteur de vague. Limiter les ennemis simultanés ; éviter les allocations inutiles.
- HUD : santé, score, vague ; victoire après dernière vague, défaite à zéro santé, restart. Effets de tir et de mort simples, éclairage stylisé, modèles originaux légers.
- Hors scope : crafting, construction, inventaire, arbre de compétences, multijoueur, monde procédural, boss.
- Validation : visée fiable, tirs et dégâts, spawn et fin de vague, victoire/défaite, restart sans entités résiduelles. Mesurer FPS, temps CPU/GPU et mémoire avec 30 ennemis ; stress test séparé à 100 si pertinent, sans en faire une promesse de performance.
- Vitrine Studio : édition des paramètres de spawn, duplication/prefabs si disponibles, scripts, particules, audio, collisions et profiling. Montrer la modification du nombre de zombies puis Play.

## 13. Intégration des démos et apprentissage

Écran d'accueil : New Project, Open Project, Sample Games. Pour chaque démo : aperçu réel, description, template associé, Play (lancer), Explore (créer une copie éditable), Learn (ouvrir le guide de création). Adapter ces actions au mécanisme runtime existant ; ne pas afficher une action non fonctionnelle. Les projets exemples sont immuables à la source, autonomes, hors ligne et livrés avec licences. Les guides doivent permettre de reproduire les démos depuis les templates vierges.

Claude Code doit auditer les fonctionnalités réelles, puis guider l'utilisateur pas à pas dans Studio : emplacement des commandes, objets, composants, valeurs, scripts publics si nécessaires, test attendu. Attendre la validation de chaque étape. L'utilisateur effectue les manipulations ; Claude peut proposer des scripts à saisir/importer via le workflow public. Ne pas générer silencieusement les scènes ni contourner Studio par des modifications directes de fichiers. Si une capacité manque, documenter le blocage, proposer une amélioration générique et attendre l'autorisation avant de modifier le moteur. Aucun code Rust spécifique à une démo.

## 14. Plan d'implémentation

1. Audit et inventaire des composants existants.
2. Format de template, service de création, validation et copie indépendante.
3. Fenêtre New Project native, quatre cartes actives et deux cartes Coming Soon ; valider Empty 3D en premier.
4. Contrôleur partagé, input, caméra First Person et capture souris sûre.
5. Third Person : caméra orbitale, mouvement, saut et respawn.
6. Top Down : caméra inclinée, mouvement, orientation curseur.
7. Tests Play/Stop, sauvegarde, export autonome et validation des quatre templates.
8. Construire INFERNO avec le guide FPS ; ajouter uniquement les capacités génériques manquantes après accord.
9. Construire STARHOP avec le guide TPS.
10. Construire ZOMBLAST avec le guide Top Down.
11. Intégrer Sample Games, guides, licences, aperçus et mesurer les performances.

À chaque étape : compiler, tester, présenter les modifications et les limites. Ne pas annoncer une fonctionnalité terminée si elle n'est pas utilisable depuis Studio. Les anciens documents SUNBOUND et Project Island sont hors périmètre de cette livraison ; cette spécification prévaut pour les templates et démos MVP.

## 15. Definition of Done MVP

- Les quatre templates actifs sont modifiables, sauvegardables, réouvrables et exportables hors ligne sur macOS Apple Silicon. Les trois templates de gameplay sont immédiatement jouables ; Empty 3D démarre en Play sans erreur ni personnage.
- Les deux cartes Coming Soon sont visibles et désactivées ; aucune implémentation future ne bloque le MVP.
- Les trois démos sont jouables du début à la fin, avec victoire/défaite selon le jeu et restart ; aucun asset protégé repris sans autorisation.
- Chaque démo est reproductible à partir de son template via Studio et l'API publique, accompagnée d'un guide et d'une copie éditable indépendante.
- Les tests de la section 11 s'appliquent aux templates actifs et aux démos ; les objectifs de performance sont mesurés et les écarts documentés.
- Aucun compte, réseau, code Rust spécifique aux jeux ni kit payant requis.
