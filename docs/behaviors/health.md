# Health

Identifiant : `d2o.health`, version 1. Catégorie : Combat.

Des points de vie. N'importe quel objet peut en avoir : un personnage, une caisse, une porte. L'objet meurt une fois quand ils tombent à zéro.

## Propriétés

| Propriété | Clé | Défaut | Règle |
| --- | --- | --- | --- |
| Maximum | `max` | 100 | plus grand que 0 |
| Initial | `initial` | 100 | plus grand que 0 ; au-dessus du maximum, le jeu démarre au maximum |
| Invulnerability | `invulnerability` | 0 s | 0 ou plus : durée sans dégâts après chaque coup |
| Enabled | `enabled` | activé | désactivé, le comportement garde ses réglages et n'existe pas dans le jeu |

Dans une scène :

```json
"Health": { "max": 100, "initial": 40, "invulnerability": 0.5 }
```

## Dans le jeu

Rien ne modifie la vie directement. Les autres comportements envoient une demande ; Health les applique au pas fixe (60 fois par seconde), dans l'ordre : nouvelles vies, puis soins, puis dégâts.

| Action | Effet |
| --- | --- |
| Damage (amount) | retire de la vie. Ignoré si l'objet est mort ou invulnérable, ou si la quantité n'est pas un nombre positif |
| Heal (amount) | rend de la vie, jusqu'au maximum. Ignoré sur un objet mort |
| Kill | met la vie à zéro |
| Revive | rend la vie initiale et commence une nouvelle vie |

| Événement | Quand |
| --- | --- |
| On Damaged (amount) | la vie a baissé ; la quantité est ce qui a réellement été retiré |
| On Healed (amount) | la vie a monté ; la quantité est ce qui a réellement été ajouté |
| On Died | la vie a atteint zéro. Une seule fois par vie |

Un coup mortel ne retire que ce qui restait : 500 de dégâts sur 40 de vie annoncent 40. Une demande pour un objet disparu ou sans Health est ignorée.

Pendant Play, l'inspecteur affiche la valeur courante.

## Limites

- Un seul Health par objet.
- Les actions et les événements ne se relient pas encore dans Studio : aucun autre comportement n'existe pour infliger des dégâts. Ils serviront aux liaisons événement → action et aux armes.
- Kill n'est pas encore exposé comme demande dans le moteur : seule l'action de dégâts l'est. Il arrivera avec les liaisons.
- Pas de code de migration : c'est la version 1.
- Pas d'API de script.
