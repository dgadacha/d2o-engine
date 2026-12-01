> **Couleurs, 2026-12-01 :** la palette de l'interface est maintenant décrite par [`HYDRO_STUDIO_COLOR_PALETTE.md`](HYDRO_STUDIO_COLOR_PALETTE.md). L'interface suit l'accent choisi dans macOS (bleu par défaut) ; le bleu glacier #38BDF8 et les autres couleurs de la marque restent au logo et aux supports.

> **Seconde précision du 2026-12-01, qui prime sur la première.** D2O reste uniquement le nom de code interne et le nom du dépôt Git. Toute l'API publique et tous les identifiants exposés aux créateurs de jeux adoptent Hydro : identifiants des composants (`hydro.health`), namespaces publics, SDK TypeScript, événements et actions, extensions et formats de fichiers, noms des exécutables et applications distribués, identifiants des templates, documentation et exemples. Les crates et modules strictement internes gardent leur nom quand le renommer n'apporte rien. Les anciens identifiants sérialisés sont migrés automatiquement.

> **Précision du 2026-12-01, qui prime sur ce document.** D2O reste le nom de code interne du projet ; Hydro devient uniquement son identité publique et commerciale. Le nom du dépôt, les crates, les packages, modules et namespaces, l'historique Git et les identifiants techniques sont conservés. Seuls les éléments visibles par l'utilisateur passent à Hydro (interface, nom de l'application, documentation publique, logos, écran d'accueil), et l'orange #FF6633 est remplacé par le bleu glacier #38BDF8. Pas de remplacement global de D2O par Hydro dans le code.

# Hydro — Rebranding de D2O

## 1. Objectif

Renommer D2O en **Hydro**, marque de moteur de jeu natif, léger, open source et Mac-first, développé par Deedoo Labs. Le rebranding ne doit pas modifier les fonctionnalités, les performances, la licence MIT ni l’architecture du moteur.

## 2. Nomenclature officielle

| Ancien nom | Nouveau nom | Rôle |
|---|---|---|
| D2O | Hydro | Marque principale |
| D2O Engine | Hydro Engine | Moteur de jeu |
| D2O Studio | Hydro Studio | Éditeur natif |
| D2O Runtime | Hydro Runtime | Exécution des jeux |
| D2O SDK | Hydro SDK | API de développement |
| D2O Store | Hydro Store | Marketplace de kits et assets |
| D2O Originals | Hydro Originals | Jeux vitrines |
| D2O Docs | Hydro Docs | Documentation |
| D2O Hub (si présent) | Hydro Hub | Gestionnaire de projets et versions |

Graphie publique : `Hydro`, et non `HYDRO` dans les textes courants. Les identifiants techniques utilisent `hydro` selon les conventions du langage. Ne pas créer les produits futurs simplement pour les renommer.

Signature proposée : **Create without friction.**

## 3. Identité visuelle

### Changement impératif : orange → bleu

L’orange historique de D2O est abandonné comme couleur de marque. Le bleu glacier devient l’accent officiel de Hydro, dans l’ensemble de l’éditeur et des supports de communication.

| Token | Ancienne valeur connue | Nouvelle valeur proposée |
|---|---|---|
| Accent principal | `#FF6633` | `#38BDF8` |
| Accent hover | À auditer | `#7DD3FC` |
| Accent pressed | À auditer | `#0EA5E9` |
| Accent en thème clair | À auditer | `#0369A1` |
| Fond accent subtil (sombre) | À auditer | `#123447` |
| Fond accent subtil (clair) | À auditer | `#E0F2FE` |
| Fenêtre sombre | `#1C1C1E` | Inchangé |
| Panneaux sombres | `#2C2C2E` | Inchangé |
| Contrôles sombres | `#3A3A3C` | Inchangé |
| Séparateurs sombres | `#48484A` | Inchangé |
| Texte principal sombre | `#F5F5F7` | Inchangé |

Les nuances secondaires sont des propositions à valider visuellement. Utiliser des tokens sémantiques centralisés, adaptés aux thèmes clair, sombre et système. Sur un bouton bleu glacier, privilégier un texte sombre si nécessaire pour le contraste. Vérifier les contrastes WCAG AA (4,5:1 pour le texte normal, 3:1 pour les composants et grands textes concernés).

Remplacer l’orange de marque dans les boutons principaux, sélections, focus rings, onglets actifs, liens, toggles, sliders, indicateurs de progression, états Play, écrans de démarrage et autres éléments réellement liés à l’accent. Ne pas remplacer aveuglément les oranges sémantiques (avertissements, diagnostics), les couleurs des axes 3D, les matériaux ou les assets des projets utilisateurs. Conserver la signification des états et la lisibilité des contrôles désactivés.

### Logo et icône

Le symbole retenu est le **H seul**, incliné, constitué de formes géométriques arrondies reliées par une vague fluide, avec un dégradé cyan vers bleu électrique. Ne pas réintroduire de goutte d’eau, de cube, ni de texte dans le symbole.

Utiliser le dernier visuel validé comme référence. Le fichier source du logo doit être fourni séparément à Claude Code ; ne pas inventer son chemin. Préparer une version propre sans halo pour les petits formats et une version monochrome pour les usages techniques. Conserver la silhouette du H. L’icône macOS peut utiliser ce H centré sur un carré arrondi graphite, sans texte, avec marges optiques adaptées. Cette déclinaison est une proposition, pas un nouveau logo validé.

Prévoir SVG si un véritable master vectoriel est disponible ou réalisé, PNG transparent haute résolution, variantes claires/sombres et AppIcon macOS avec les tailles requises par le projet. Ne pas présenter un PNG encapsulé comme un SVG vectoriel.

### Direction artistique

Interface native macOS, minimaliste et premium. Conserver SF Pro via les API système, SF Symbols, hiérarchie visuelle, espacements, raccourcis et ergonomie existants. Le changement de couleur ne doit pas entraîner une refonte de l’UX.

## 4. Périmètre technique

Auditer le dépôt avant toute modification :

- Noms de crates Rust, packages, modules, imports, workspace Cargo, binaires, scripts de build et CI.
- Cibles Xcode, noms de produits, Info.plist, menus macOS, titres de fenêtres, About, écran d’accueil, templates, préférences, messages et logs.
- Pont FFI Rust/Swift, headers, symboles exportés et scripts de liaison.
- SDK TypeScript : envisager `@hydro/sdk` à la place de `@d2o/sdk` si ce dernier existe réellement.
- Extensions de projet et de packs : envisager `.hydro` et `.hydropack` seulement après audit des formats existants et validation de la stratégie de migration.
- Documentation, README, exemples, captures, assets de marque, métadonnées de distribution, installateurs et export standalone.

Ne pas effectuer un remplacement global aveugle de `D2O`, `d2o` ou des codes orange. Distinguer branding public, identifiants internes et contrats de compatibilité. Les identifiants de bundle, Team ID, entitlements, signatures, chemins de stockage et namespaces persistants exigent une attention particulière. Ne pas changer le Team ID ni les identifiants de jeux utilisateurs.

## 5. Compatibilité et migration

Priorité : aucun projet existant ne doit être perdu ou rendu inutilisable.

- Conserver la lecture des anciens formats et extensions ; introduire une migration versionnée si nécessaire.
- Préserver UUID, références d’assets, scènes, composants, scripts et données sérialisées.
- Prévoir alias ou couche de compatibilité pour les anciens imports SDK et symboles publics si utilisés.
- Identifier les préférences, caches et dossiers de support historiques avant de déplacer quoi que ce soit. Ne pas supprimer les données originales.
- Tester une copie de projet D2O avant toute migration réelle. Une migration doit être idempotente et récupérable.
- Conserver les mentions historiques utiles, licences et attributions tierces.
- Si le renommage du bundle compromet les mises à jour ou les préférences, conserver temporairement son identifiant technique historique.

## 6. Plan d’exécution

1. Audit en lecture seule : inventaire des occurrences, couleurs, assets et dépendances.
2. Présentation du plan et des risques ; validation par le propriétaire du projet.
3. Centralisation et remplacement des tokens de couleur, vérification des thèmes.
4. Renommage du branding visible et intégration des assets approuvés.
5. Renommage technique par étapes cohérentes, avec compilation à chaque étape.
6. Mise en place des migrations nécessaires et tests de compatibilité.
7. Mise à jour de la documentation, du packaging et des workflows de distribution.
8. Rapport final : fichiers modifiés, tests réellement exécutés, anciennes références conservées volontairement et limitations restantes.

## 7. Critères d’acceptation

- Hydro Studio démarre et affiche la nouvelle identité.
- Aucun accent orange historique ne subsiste dans les éléments de marque ; les couleurs sémantiques restent correctes.
- Le H est net dans le Dock, le Finder et les écrans de l’application.
- Les thèmes clair/sombre/système sont lisibles et cohérents.
- Les builds Rust et macOS, tests existants et SDK passent lorsqu’ils sont disponibles.
- Les anciens projets s’ouvrent sans perte de données ; sauvegarde et réouverture fonctionnent.
- Création de projet, templates, Play/Stop, undo/redo, import d’assets et export standalone restent fonctionnels.
- Aucun changement de gameplay, de physique, de renderer ou de performance n’est introduit volontairement.
- Les références publiques à D2O sont remplacées, hors historique et compatibilité documentée.

## 8. Consigne à Claude Code

Lis intégralement ce document. Commence par auditer le code réel de D2O Engine et D2O Studio. Présente-moi les occurrences de branding, les tokens de couleurs, les fichiers concernés, les risques de migration et ton plan détaillé. Attends ma validation avant de modifier le dépôt. Ne suppose pas l’existence de fichiers, d’API ou de composants. Ne change pas l’architecture ni les fonctionnalités dans le cadre du rebranding. Signale les assets manquants et les décisions qui nécessitent mon accord.

## 9. Points à valider

La disponibilité juridique de Hydro, des noms de domaine, des organisations GitHub et des namespaces de packages n’a pas été vérifiée. Les identifiants et formats techniques proposés doivent être confrontés au dépôt réel. Les variantes d’icône et les nuances secondaires nécessitent une validation visuelle. Le présent document spécifie le rebranding ; il ne constitue pas une preuve de son implémentation.
