# Skills du projet

Skills légers, versionnés avec le dépôt, qui remplacent superpowers (retiré le 2026-12-11). Claude Code les trouve seuls dans `.claude/skills/`.

| Skill | Qui le lance | Rôle |
|---|---|---|
| `grill-me` | l'utilisateur (`/grill-me`) | interrogatoire serré sur un plan ou une idée, jusqu'à ce que toutes les décisions soient prises |
| `grilling` | Claude ou `grill-me` | la méthode d'interrogatoire elle-même (questions numérotées, réponse recommandée) |
| `grill-with-docs` | l'utilisateur (`/grill-with-docs`) | même chose, et tient à jour `GLOSSAIRE.md` et les ADR au fil de la discussion |
| `domain-modeling` | Claude ou `grill-with-docs` | glossaire et ADR, adaptés aux règles du projet (ADR datés, jamais réécrits) |
| `diagnosing-bugs` | Claude | boucle de diagnostic des bugs (reproduire, réduire, hypothèses, corriger avec un test) |
| `handoff` | l'utilisateur (`/handoff`) | résumé de la session pour la reprendre dans une autre |
| `visual-companion` | Claude, avec l'accord de l'utilisateur | page locale pour montrer des maquettes rapides et cliquer sur un choix |

Origine : les six premiers viennent de [mattpocock/skills](https://github.com/mattpocock/skills) (licence MIT, `LICENSE-mattpocock-skills.txt`), le compagnon visuel de [obra/superpowers](https://github.com/obra/superpowers) (licence MIT, `LICENSE-superpowers.txt`). Ils ont été adaptés au projet : ne pas les remplacer par une mise à jour de l'original sans relire les adaptations.
