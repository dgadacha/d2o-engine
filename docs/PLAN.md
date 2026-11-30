# Plan d'implémentation — D2O Engine et Project Island

Référence : `docs/CAHIER_DES_CHARGES.md`. Les décisions sont dans `docs/adr/`, les vérifications réellement exécutées dans `docs/STATUS.md`.

Règles de conduite :

- un jalon se termine sur une build jouable et des tests verts ;
- on ne commence pas le jalon suivant tant que le précédent n'est pas validé sur les deux OS, ou que le blocage n'est pas documenté ;
- une case n'est cochée que si la vérification figure dans `docs/STATUS.md` ;
- P0 = indispensable, P1 = après la tranche verticale.

## M0 — Spike multiplateforme (P0)

- [x] Workspace Cargo, toolchain épinglée, `Cargo.lock` commité
- [x] Matrice de dépendances vérifiée et ADR 0001
- [x] VM JS : exécution, interruption d'une boucle infinie, limite mémoire, exceptions (tests)
- [x] Boucle fixe 60 Hz, rattrapage limité à 4 ticks, dépassements comptés (tests)
- [x] Body Rapier dynamique, un seul pas de physique par tick (test de chute libre sans fenêtre)
- [x] Fenêtre Bevy, cube, caméra, lumière
- [x] Import d'un GLB depuis le dossier du projet
- [x] Panneau egui dans l'éditeur
- [x] `player` sans dépendance à l'éditeur
- [x] Mode `--smoke-frames` avec vérifications et capture d'écran
- [x] Build release macOS ARM64
- [x] Workflow CI Windows x64 et macOS ARM64 écrit
- [ ] CI exécutée (demande un dépôt distant)
- [ ] Build release et smoke test sur Windows x64

## M1 — Tranche verticale éditeur (P0)

Crates créées à ce jalon : `engine-core`, `engine-export`.

- [ ] `engine-core` : UUID, schéma de scène versionné (serde), validation des références et des cycles
- [ ] Écriture atomique des fichiers, refus d'un format futur, composants inconnus préservés
- [ ] Chargement d'une scène JSON dans le runtime ; suppression du module `spike`
- [ ] Écran d'accueil : New, Open, Recent
- [ ] Nouveau projet : sol, caméra, lumière
- [ ] Mise en page : Scene Tree, Viewport, Inspector, panneau bas
- [ ] Viewport rendu dans une cible dédiée, sans réallocation à chaque pixel de drag
- [ ] Caméra libre de l'éditeur (WASD/ZQSD, orbite, zoom, focus)
- [ ] Scene Tree : créer, sélectionner, renommer, dupliquer, supprimer, reparenter sans cycle
- [ ] Inspecteur Transform (degrés affichés, radians stockés)
- [ ] Picking et surbrillance, sans sélection à travers les panneaux
- [ ] Gizmo translation, rotation, échelle, local/global (maison, voir ADR 0001)
- [ ] Commandes réversibles, undo/redo borné, drag coalescé
- [ ] Sauvegarde, indicateur de modification, confirmation à la fermeture
- [ ] Play/Stop dans un monde isolé, scène restaurée à l'identique
- [ ] Test automatisé de 20 cycles Play/Stop
- [ ] Export minimal de la plateforme hôte (player + données)
- [ ] Validation : un cube créé dans l'éditeur est visible dans le player exporté

## M2 — Gameplay générique (P0)

Crates créées à ce jalon : `engine-assets`, `engine-render`.

- [ ] Import GLB/PNG/JPEG/WAV/OGG par glisser-déposer, IDs stables, miniatures
- [ ] Matériaux Standard et Toon (WGSL)
- [ ] Colliders, rigid bodies, triggers, layers, raycast, debug draw
- [ ] CharacterController, ThirdPersonController, FollowCamera
- [ ] Prefabs avec overrides simples
- [ ] Actions d'input configurables (AZERTY/QWERTY)
- [ ] Health, Collectible, Interactable, Trigger, Rotator, Spawner
- [ ] Audio (activation de `bevy_audio`), Animator, UI runtime (activation de `bevy_ui`)
- [ ] ADR transpileur TypeScript, compilation TS vers JS
- [ ] `sdk/engine.d.ts`, cycle de vie Behavior, champs exposés par manifeste
- [ ] Mutations différées, budget de 2 ms, composant fautif désactivé
- [ ] Rechargement des scripts en mode édition
- [ ] Validation : mini scène joueur, pièce et porte faite dans l'éditeur, sur les deux OS

## M3 — Island graybox (P0)

- [ ] Terrain simple, quatre zones, temple
- [ ] Trois cristaux, trois sanctuaires, porte du temple
- [ ] Puzzles : ennemis de la forêt, caisse et plaque, plateformes
- [ ] Ennemis (FSM), boss en deux phases, victoire
- [ ] Checkpoints, respawn, menu, HUD, audio provisoire
- [ ] Parcours complet sans commande développeur, aucun code Rust propre à Island

## M4 — Island visuel (P0/P1)

- [ ] Remplacement des placeholders, toon, terrain, végétation instanciée, eau, éclairage
- [ ] Animations et audio définitifs
- [ ] P1 : outlines, vent avancé, particules enrichies, preset rétro, contrôle FPS
- [ ] Profilage et réduction des surcoûts, avec mesures avant/après

## M5 — Livraison (P0)

- [ ] Export hôte Mac et Windows, test sur machine propre
- [ ] Licences des assets et des dépendances
- [ ] Tutoriel de 10 minutes, documentation du SDK, projet exemple
- [ ] Rapport de benchmark et limitations connues
- [ ] Test utilisateur novice
