# ADR 0003 — macOS en premier

Date : 2026-11-30. Statut : accepté. Décision du porteur du projet.

## Contexte

Le cahier des charges demande Windows x64 et macOS ARM64 à parité, et interdit de commencer un jalon tant que le précédent n'est pas validé sur les deux OS. Aucune machine Windows n'est disponible pour le développement.

## Décision

Le moteur est développé et validé sur macOS ARM64 d'abord. Un jalon est clos quand il est validé sur macOS. La validation Windows ne bloque plus l'avancement.

Cette décision remplace, pour ce dépôt, la règle de blocage des sections 18 et 20 du cahier des charges.

## Ce qui reste vrai

- Le code reste portable : pas d'API propre à macOS, chemins traités de façon portable, un seul pipeline de rendu.
- La CI continue de compiler et de tester sur Windows x64. Un échec Windows est noté dans `docs/STATUS.md` et corrigé quand il est simple, mais il ne bloque pas un jalon.
- `docs/STATUS.md` continue de dire explicitement ce qui n'a pas été vérifié sur Windows.

## Conséquences

- Le critère final du cahier des charges (section 21) n'est garanti que sur Mac Apple Silicon tant qu'une campagne de tests Windows n'a pas eu lieu.
- Les sujets propres à Windows (rendu DX12, export `.exe`, signature) sont regroupés dans une campagne ultérieure, à planifier quand une machine sera disponible.

## Mise à jour du 2026-11-30

`docs/STUDIO_MAC_FIRST_UI_UX.md` va plus loin : le MVP est l'éditeur et l'export macOS ARM64 seulement. Windows devient une cible future du runtime, puis de l'éditeur. La CI Windows reste en place tant qu'elle ne coûte rien.
