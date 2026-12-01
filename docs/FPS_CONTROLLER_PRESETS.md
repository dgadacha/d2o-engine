> Note du 2026-12-01 : seul le preset Modern est disponible pour l'instant. Tactical, Arena, Realistic et Retro restent dans le menu avec la mention « Coming Soon », sans pouvoir être choisis ; leurs valeurs restent dans le moteur et une scène qui en utilise déjà un continue de fonctionner. Voir la stratégie dans `docs/PLAN.md`.

# D2O Engine — First Person Controller

## Objectif
Implémenter cinq presets natifs de déplacement FPS dans D2O Studio : Tactical, Modern, Arena, Realistic et Retro, ainsi qu'un mode Custom. Modern est le preset par défaut. Tous utilisent le même contrôleur configurable, sans logique spécifique à un jeu. Les valeurs sont des points de départ à valider en playtest, et non des mesures exactes des jeux de référence.

Convention : 1 unité = 1 mètre, axe Y vertical, temps en secondes, angles en degrés. Les accélérations et la gravité sont exprimées en m/s². Le symbole — signifie fonctionnalité désactivée, et non vitesse nulle imposée au personnage.

## 1. Déplacement

| Paramètre | Tactical | Modern | Arena | Realistic | Retro |
|---|---:|---:|---:|---:|---:|
| Walk Speed (m/s) | 4.5 | 5 | 8 | 2.5 | 8 |
| Sprint Speed (m/s) | — | 7.5 | — | 5.5 | 12 |
| Crouch Speed (m/s) | 1.8 | 2 | 3 | 1.2 | — |
| Strafe Multiplier | 1 | 0.9 | 1 | 0.75 | 1 |
| Backward Multiplier | 1 | 0.8 | 1 | 0.65 | 1 |
| Ground Acceleration (m/s²) | 45 | 35 | 80 | 15 | 100 |
| Ground Deceleration (m/s²) | 60 | 45 | 60 | 20 | 100 |
| Air Acceleration (m/s²) | 5 | 8 | 20 | 1 | 0 |

## 2. Saut et gravité

| Paramètre | Tactical | Modern | Arena | Realistic | Retro |
|---|---:|---:|---:|---:|---:|
| Gravity (m/s²) | 22 | 20 | 20 | 9.81 | 20 |
| Jump Velocity (m/s) | 5 | 5.5 | 7 | 3 | — |
| Jump Height (m) | 0.57 | 0.76 | 1.23 | 0.46 | — |
| Jump Duration (s) | 0.45 | 0.55 | 0.70 | 0.61 | — |
| Max Fall Speed (m/s) | 50 | 50 | 60 | 55 | 50 |
| Coyote Time (ms) | 0 | 80 | 100 | 0 | — |
| Jump Buffer (ms) | 50 | 100 | 150 | 0 | — |
| Auto Bunny Hop | Non | Non | Oui | Non | Non |

Hauteur théorique = v² / (2g). Durée théorique = 2v/g, pour un atterrissage à la hauteur de départ. Ces valeurs sont dérivées, non des paramètres indépendants. La discrétisation physique peut légèrement modifier les résultats.

## 3. Caméra

| Paramètre | Tactical | Modern | Arena | Realistic | Retro |
|---|---:|---:|---:|---:|---:|
| Vertical FOV | 60° | 65° | 80° | 60° | 75° |
| Sprint FOV Boost | 0° | 8° | 0° | 3° | 0° |
| Camera Height (m) | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 |
| Head Bob Amplitude (m) | 0.01 | 0.025 | 0 | 0.035 | 0.04 |
| Head Bob Frequency (Hz) | 1.8 | 2 | 0 | 1.6 | 2.5 |
| Camera Tilt | 0° | 1.5° | 2° | 0.5° | 0° |
| Landing Dip (m) | 0.02 | 0.05 | 0 | 0.06 | 0 |
| Mouse Smoothing | Non | Non | Non | Non | Non |

Prévoir des options pour désactiver le head bob, le tilt et les variations de FOV. Les effets visuels ne doivent pas déplacer le collider. Le FOV est vertical ; ne pas le confondre avec le FOV horizontal.

## 4. Collisions

| Paramètre | Tactical | Modern | Arena | Realistic | Retro |
|---|---:|---:|---:|---:|---:|
| Player Height (m) | 1.80 | 1.80 | 1.80 | 1.80 | 1.80 |
| Capsule Radius (m) | 0.30 | 0.30 | 0.30 | 0.30 | 0.30 |
| Crouch Height (m) | 1.20 | 1.10 | 1.10 | 1.20 | — |
| Step Height (m) | 0.30 | 0.35 | 0.40 | 0.25 | 0.40 |
| Max Slope Angle | 45° | 45° | 50° | 35° | 45° |
| Physics Tick Rate (Hz) | 60 | 60 | 60 | 60 | 60 |

Player Height désigne la hauteur totale de la capsule. Pour Rapier, la demi-hauteur du segment central vaut height / 2 - radius. Conserver les pieds au même niveau lors du changement de posture ; vérifier le dégagement au-dessus de la tête avant de se relever.

## 5. Mécaniques

| Mécanique | Tactical | Modern | Arena | Realistic | Retro |
|---|---|---|---|---|---|
| Sprint | Non | Oui | Non | Oui | Oui |
| Crouch | Oui | Oui | Oui | Oui | Non |
| Jump | Oui | Oui | Oui | Oui | Non |
| Air Strafe | Limité | Limité | Avancé | Minimal | Non |
| Bunny Hop | Non | Non | Oui | Non | Non |
| Stamina | Non | Non | Non | Oui | Non |
| Fall Damage | Oui | Optionnel | Optionnel | Oui | Non |
| Slide | Non | Optionnel | Non | Non | Non |
| Auto Step | Oui | Oui | Oui | Oui | Oui |

Références de sensations : Tactical (Counter-Strike, Valorant), Modern (Call of Duty), Arena (Quake, Unreal Tournament), Realistic (Arma, Squad), Retro (DOOM, Wolfenstein 3D). Stamina, slide et dégâts de chute peuvent être des comportements séparés ; ne pas introduire de dépendance obligatoire à un système de santé.

## 6. Architecture et implémentation

- Auditer le contrôleur, les composants ECS, les bindings Rust/éditeur et les conventions existantes avant de modifier le code. Ne pas inventer d'API.
- Définir une configuration sérialisable commune et une table de presets. Séparer les booléens d'activation des valeurs numériques.
- Normaliser l'entrée diagonale, puis appliquer les multiplicateurs latéral/arrière. Ne pas renormaliser après ces multiplicateurs.
- Utiliser un pas physique fixe et appliquer l'accélération en fonction de dt. Découpler le rendu et la simulation.
- Avec un contrôleur cinématique Rapier, intégrer la gravité une seule fois, calculer le déplacement souhaité puis résoudre les collisions. Utiliser le résultat de collision pour déterminer l'état grounded et annuler la vitesse verticale contre le plafond ou le sol selon le sens du contact.
- Déclencher le saut sur front montant, sauf auto bunny hop. Consommer le buffer une seule fois ; empêcher les doubles sauts involontaires pendant le coyote time.
- Pour Arena, prévoir une accélération par projection directionnelle, une friction au sol et une conservation du momentum en l'air. Une simple interpolation vers la vitesse cible ne reproduit pas le mouvement Quake. Définir et tester une limite de vitesse aérienne configurable.
- Pour Retro, conserver la gravité même si le saut est désactivé. L'accélération aérienne nulle ne doit pas supprimer instantanément la vitesse horizontale.
- Ne pas lier le contrôleur à une fréquence de rendu particulière. Préserver les bindings clavier/souris existants.

### Pseudocode Rust (à adapter aux API existantes)

```rust
if grounded && vertical_velocity < 0.0 {
    vertical_velocity = 0.0;
}
if jump_enabled && can_jump && consume_jump_request() {
    vertical_velocity = jump_velocity;
}
vertical_velocity = (vertical_velocity - gravity * dt).max(-max_fall_speed);
// Calculer le déplacement horizontal selon le modèle choisi.
// Résoudre le déplacement avec le contrôleur de collisions.
// Mettre à jour grounded et les vitesses après résolution.
```

## 7. Inspecteur D2O Studio

Composant : First Person Controller.

- Menu Preset : Tactical, Modern, Arena, Realistic, Retro, Custom.
- Sections : Movement, Jump & Gravity, Camera, Collision, Advanced.
- Afficher les unités, les infobulles et les valeurs dérivées de hauteur/durée du saut en lecture seule.
- Sélectionner un preset applique ses valeurs en une seule opération undo/redo. Modifier une propriété active Custom sans perdre les autres réglages.
- Désactiver visuellement les champs des fonctionnalités inactives, sans empêcher leur configuration après réactivation.
- Ajouter Reset to Preset, sérialisation, support des prefabs et sauvegarde des valeurs personnalisées.
- Modern est le défaut pour les nouveaux projets FPS ; ne pas écraser les contrôleurs existants lors d'une migration.

## 8. Validation

Créer une scène de test générique : sol plat, couloir mesuré, escalier, pentes, plafond bas et plateforme surélevée.

- Vérifier les vitesses stabilisées et l'absence de bonus diagonal.
- Mesurer hauteur et durée de saut sur sol plat ; documenter les écarts liés au pas physique.
- Vérifier sprint, crouch, saut et désactivation de chaque fonctionnalité.
- Tester coyote time, jump buffer, auto bunny hop et conservation du momentum Arena.
- Tester collisions, plafond, escaliers, pentes, chute et changement de posture.
- Comparer le comportement à 30, 60, 120 et 144 FPS de rendu, avec simulation fixe à 60 Hz.
- Vérifier sauvegarde/rechargement, undo/redo, Play/Stop et export runtime.
- Tester les effets caméra désactivés et l'absence de déplacement du collider par ces effets.

## 9. Consignes pour Claude Code

Commencer par un audit du code réel. Présenter les fichiers concernés, les écarts avec cette spécification et un plan d'implémentation avant de coder. Attendre la validation du plan. Réutiliser l'architecture existante et éviter les refactorings non nécessaires. Implémenter progressivement les presets, l'inspecteur et les tests. Signaler les fonctionnalités non encore disponibles au lieu de simuler leur fonctionnement. Les valeurs de cette spécification sont des hypothèses de game design à affiner après test, notamment le modèle Arena et les paramètres de stamina, slide et dégâts de chute, qui restent à définir si ces comportements sont implémentés.
