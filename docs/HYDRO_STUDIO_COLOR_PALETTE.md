# Hydro Studio — Palette & Design System macOS

**Projet interne :** D2O · **Marque publique :** Hydro · **Studio :** Deedoo Labs

## 1. Direction artistique

Créer un éditeur de jeux natif macOS, sobre, compact et professionnel, inspiré de Final Cut Pro, Xcode et Logic Pro, sans suggérer une affiliation avec Apple. Cette spécification remplace l'ancien accent orange `#FF6633` et la proposition d'accent glacier `#38BDF8` pour l'interface. Le logo H bleu existant reste inchangé.

## 2. Palette de référence

Les valeurs suivantes sont des références de design, non des valeurs garanties des couleurs système sur toutes les versions de macOS. Privilégier les couleurs sémantiques natives dynamiques.

| Token | Dark | Light | Usage |
|---|---|---|---|
| window.background | `#1C1C1E` | `#F2F2F7` | Fond principal |
| panel.background | `#2C2C2E` | `#FFFFFF` | Hiérarchie, inspecteur, assets |
| control.background | `#3A3A3C` | `#E5E5EA` | Champs et contrôles |
| separator | `#48484A` | `#D1D1D6` | Séparateurs |
| text.primary | `#F5F5F7` | `#1D1D1F` | Texte principal |
| text.secondary | `#98989D` | `#6E6E73` | Labels secondaires |
| accent | `#0A84FF` | `#007AFF` | Accent bleu par défaut |

Le bleu doit rester ponctuel : sélection active, focus, outils actifs et actions principales. Privilégier les états natifs hover, pressed, disabled et selected plutôt que des couleurs arbitraires. Respecter le contraste du texte sur les fonds sélectionnés ; ne pas supposer que le blanc est toujours suffisamment contrasté sur le bleu.

## 3. Branding distinct de l'interface

| Couleur | Hex |
|---|---|
| Hydro Cyan | `#00E5FF` |
| Hydro Sky | `#0EA5E9` |
| Hydro Deep | `#007AFF` |
| Hydro Glacier | `#38BDF8` |

Ces nuances constituent la palette de marque proposée, pas un relevé exact des pixels du logo. Réserver les dégradés au logo et aux supports marketing. Ne pas redessiner le H validé.

## 4. Couleurs fonctionnelles

Utiliser les couleurs système dynamiques pour succès (vert), avertissement (jaune/orange), erreur (rouge) et information (bleu). Références sombres : succès `#30D158`, avertissement `#FFD60A`, erreur `#FF453A`, information `#64D2FF`. Ne jamais remplacer mécaniquement tous les oranges : préserver les avertissements, matériaux, textures, couleurs de scènes et conventions des gizmos X/Y/Z (rouge/vert/bleu). Associer les statuts à une icône ou un texte.

## 5. Implémentation SwiftUI / AppKit

| Usage | API recommandée |
|---|---|
| Accent | `Color.accentColor`, `NSColor.controlAccentColor` |
| Texte | `Color.primary`, `Color.secondary`, `NSColor.labelColor`, `NSColor.secondaryLabelColor` |
| Fond de fenêtre | `NSColor.windowBackgroundColor` |
| Séparateur | `NSColor.separatorColor` |
| Sélection | Contrôles natifs, couleurs de sélection sémantiques AppKit |
| Police | `.system(size: 13)` |
| Icônes | `Image(systemName:)` |
| Toolbar | `NSToolbar` ou toolbar SwiftUI native |
| Panneaux | `NSSplitViewController` ou split views natives |
| Matériaux | `NSVisualEffectView` si pertinent |

Centraliser les tokens dans un module de thème adapté à l'architecture existante. Éviter les hex dispersés dans les vues. Utiliser les couleurs système pour suivre l'apparence et, lorsque pertinent, l'accent choisi par l'utilisateur. Le bleu indiqué est la référence de marque et le défaut souhaité, pas une obligation d'écraser les préférences système. Prévoir System / Light / Dark, avec System par défaut proposé. Ne pas figer la résolution des couleurs dynamiques au démarrage. Pour les overlays Rust/wgpu, transmettre les tokens résolus lorsque l'apparence change, sans modifier les couleurs des jeux exportés.

## 6. Règles visuelles

- SF Pro via les API système ; valeurs numériques en chiffres tabulaires ou police monospace système.
- Texte standard 13 pt ; labels 11–12 pt ; titres de section 13 pt semibold.
- Espacements 4, 8, 12, 16, 24 pt ; arrondis 6–8 pt pour les contrôles personnalisés si nécessaires.
- Animations discrètes 120–200 ms, respect de la réduction des animations.
- Panneaux compacts, séparateurs fins, toolbar native, menus contextuels natifs.
- Pas de néon, dégradés de boutons, ombres décoratives excessives, gros boutons web ou transparence généralisée.
- Laisser les composants natifs gérer les évolutions visuelles de macOS, dont Liquid Glass sur les versions compatibles, sans imposer d'effets personnalisés.

## 7. Plan de migration pour Claude Code

1. Auditer les couleurs, asset catalogs, styles SwiftUI/AppKit, overlays du viewport et écrans de démarrage.
2. Identifier les usages de l'ancien orange et du bleu glacier ; distinguer branding, accent UI et couleurs fonctionnelles.
3. Présenter les fichiers concernés, les tokens proposés et le plan avant de modifier le code ; attendre validation.
4. Centraliser les couleurs et migrer les contrôles vers les API natives lorsque possible.
5. Appliquer le thème aux fenêtres, toolbar, hierarchy, inspector, assets, console, préférences, dialogues, templates et overlays de sélection.
6. Conserver le logo H, le dépôt Git `d2o`, les fonctionnalités, l'architecture et les performances. Ne pas modifier les scènes ou assets utilisateur.

## 8. Critères de validation

- Aucun accent orange historique résiduel dans l'interface, hors usages fonctionnels intentionnels.
- Cohérence du bleu et des neutres en mode clair et sombre.
- Changement d'apparence système sans redémarrage, si pris en charge par les vues concernées.
- États focus clavier, hover, pressed, sélection active/inactive et disabled lisibles.
- Vérifier les réglages d'accessibilité (contraste accru, réduction de transparence et d'animations), ainsi que les accents système.
- Vérifier Retina, viewport, Play Mode et export : aucune modification visuelle involontaire des jeux.
- Comparer des captures avant/après et signaler les écarts, limitations et décisions prises.

## 9. Résultat attendu

Hydro Studio doit évoquer un véritable outil professionnel natif macOS : une interface essentiellement neutre, un accent bleu discret et des contrôles familiers. Le logo conserve une identité propre à Hydro. Aucun changement fonctionnel n'est requis par cette spécification.
