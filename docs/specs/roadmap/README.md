# Feuille de route

Le jeu se construit par **petits paliers**, chacun testable de lui-même. On ne passe au palier suivant que lorsque le précédent tient.

| Phase | Palier | Spec | Statut |
|---|---|---|---|
| **A. Le monde** | 0 · Socle (caméra, blocs, nouveau monde, sauvegarde) | [Le monde](../world/README.md) | **Fait (2026-12-04)** ¹ |
| | 1 · Terrain et terraforming | [Le monde](../world/README.md) | **En vérification** |
| | 1b · Calques et détails (petites herbes, fleurs, cailloux) | [Le monde](../world/README.md#calques-et-détails-palier-1b) | **En vérification** |
| | 1c · Sols et détails enrichis (11 sols, 22 détails, traces qui s'adaptent au sol) | [Le monde](../world/README.md#sols-et-détails-enrichis-palier-1c) | **En vérification** |
| | 3 · Décor (20 types, pose au clic et au pinceau, couleur, sélection) ² | [Le monde](../world/README.md#décor-palier-3) | **En vérification** |
| | 2 · Eau et chemins (rivières, lacs, routes, sentiers, ponts, sentiers naturels nés du passage) ⁷ | [Le monde](../world/README.md#eau-et-chemins-palier-2) | Fait |
| | Eau et îles (l'océan remplace l'ardoise, la terre sort de l'eau, mer, lac, marais, types et couleurs d'eau) ⁸ | [Le monde](../world/README.md#eau-et-îles) | Fait |
| | Bâtiments | — | Reporté |
| | Zones (régions, villes, points d'apparition) | — | Reporté |
| **B. La vie** | Aventuriers (apparition, déplacements, journée type, bulles, fiche, registre) | [Les aventuriers](../aventuriers/README.md) | **En vérification** |
| | Outils de debug (mode dev : connecter des aventuriers au hasard) | [Les outils de debug](../debug/README.md) | **En vérification** |
| | Grande échelle (milliers d'aventuriers, temps accéléré) | — | Plus tard |
| | Monstres | — | Plus tard |
| | Refonte des pensées des aventuriers (plus profondes, et plus légères à l'écran) ⁹ | — | Plus tard |
| **C. Les règles** | Stats personnalisées | — | Plus tard |
| | Races · apparence (éditeur de races, personnages, groupes) ³ | [Les races](../races/README.md) | **En vérification** |
| | Races · règles (stats et bonus raciaux) | — | Plus tard |
| | Refonte des personnages et de la création des races ¹⁰ | — | À spécifier |
| | Statistiques sur tous les éléments (décors et autres : chacun a ses stats, visibles par le joueur) | — | À spécifier |
| | Combat au tour par tour | — | Plus tard |
| | Éditeur de sorts et labo de combat | — | Plus tard |
| | Classes | — | Plus tard |
| | Progression | — | Plus tard |
| **D. Économie MMO** | Objets et équipement | — | Plus tard |
| | Récolte et métiers | — | Plus tard |
| | Fabrication | — | Plus tard |
| | Hôtel des ventes et monnaie | — | Plus tard |
| | Quêtes | — | Plus tard |
| | Donjons | — | Plus tard |
| **E. Gestion** | Population et serveurs (arrivée de nouveaux joueurs, places sur le serveur, ajout de capacité, répartition de la charge, temps de chargement) ⁴ | — | Plus tard |
| | Gestion financière (abonnements, prix par défaut, packs d'extension, argent et coûts) | — | Plus tard |
| | Calendrier et évènements (évènements organisés par le joueur, évènements subis : vacances = plus de joueurs…) | — | Plus tard |
| | Temps de développement et patchs | — | Plus tard |
| | Crises (bots, inflation, déséquilibres) | — | Plus tard |
| | Groupes et guildes | — | Plus tard |
| **Interface** | Charte et refonte (rail d'outils, dock des menus, fenêtres, pile de messages) ⁵ | [L'interface](../interface/README.md) | **En vérification** |
| | Fondu de brume en bordure de carte (brume, points du vide, ombres de nuages, pinceau assorti) | [La bordure du monde](../bordure/README.md) | Fait |
| | QOL, correctifs et UI (menu pause, menu réglages, mode normal hors édition, aventuriers bloqués, décors qui clignotent, chasse aux bugs) ¹¹ | — | À spécifier |
| | Versions des cartes (faire des versions, les revoir, les publier) ⁶ | — | Plus tard |
| Hors phase | Relief sculptable (collines, falaises) | — | Repoussé |

¹ Au déblocage, l'outil propose « Vierge » ou « Généré ».

² Le décor passe avant l'eau et les chemins (décidé le 2026-12-05). Les règles du décor liées à l'eau et aux routes arriveront avec le palier 2.

³ L'apparence des races passe avant la phase B (décidé le 2026-12-05) : les aventuriers seront des individus de ces races.

⁴ Au palier Aventuriers, le serveur ouvre avec une poignée de joueurs (une dizaine au plus) et personne d'autre n'arrive (décidé le 2026-12-06). La croissance de la population est assez complexe pour avoir son propre palier.

⁵ Maquettes validées le 2026-12-06 : disposition « B » (outils à gauche, calques à droite) et messages en pile sous l'horloge. Ce palier suit le palier Aventuriers.

⁶ Idée de l'utilisateur (2026-12-06), à concevoir comme un palier à part.

⁷ Le palier vient après la phase B : l'eau arrête les aventuriers, qui passent par les ponts. Les sentiers naturels (idée de l'utilisateur, 2026-12-09) font partie du même palier, à sa demande.

⁸ Idée de l'utilisateur (carte « Water System and Island » du kanban, 2026-12-09), choisie comme palier suivant le 2026-12-10, avant les zones.

⁹ Demandé par l'utilisateur le 2026-12-12 : les pensées actuelles sont trop superficielles. À revoir quand le jeu aura plus de contenu sur lequel s'appuyer, avec une refonte visuelle pour ne pas surcharger l'interface (à spécifier en détail).

¹⁰ Demandé par l'utilisateur le 2026-12-12 : le rendu actuel des personnages et de l'éditeur de races n'est pas assez identitaire ni assez soigné, et paraît cheap à côté du reste du jeu. Il est à refaire entièrement.

¹¹ Demandé par l'utilisateur le 2026-12-12. Le mode normal permet de se balader et d'interagir avec les éléments et les joueurs sans être en édition de carte ni ouvrir le menu Joueurs. Les autres points se spécifient ensemble pendant le palier.
