# ADR-0008 (2026-12-03) — Génération déterministe, bloc par bloc

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md#monde-et-blocs-palier-0)

## Contexte

D'après la spec, un bloc verrouillé ne contient rien : il s'affiche comme un fond neutre. Au moment de le débloquer, le joueur peut demander un terrain généré, qui doit se raccorder à des voisins parfois déjà retouchés à la main. Générer tout le monde d'avance serait inutile, alourdirait les sauvegardes et ferait jusqu'à environ 300 000 éléments de décor à stocker.

## Décision

**Génération**
- Elle se fait **bloc par bloc, de façon déterministe**. Le résultat ne dépend que de la **graine du monde** et des **coordonnées du bloc** : les fonctions de bruit sont échantillonnées en coordonnées monde, pas en coordonnées locales au bloc.
- Un bloc verrouillé n'a **aucune donnée** : ni carte de poids, ni masque d'eau, ni décor. Il est rendu par un simple fond neutre.

**Raccord avec les voisins déjà modifiés**
- Sur une **bande de raccord** le long des bords partagés avec un bloc débloqué, les poids générés sont fondus progressivement vers ceux du voisin, tels qu'ils sont réellement.
- Le décor généré respecte l'espacement minimal avec le décor existant du voisin.

**Terrain vierge**
- Le bloc est rempli d'un type de sol par défaut (l'herbe), défini dans les données.

**Annulation**
- Débloquer un bloc est une commande annulable ([ADR-0007](2026-12-03-0007-historique-annulation-par-commandes.md)).

## Options considérées

- **Génération à la demande, par bloc (retenue) :** sauvegardes légères, en accord avec la spec (« ce n'est même pas du terrain »), et permet de choisir entre terrain généré et terrain vierge.
- **Tout générer à la création du monde :** plus simple, mais les sauvegardes sont lourdes et c'est contraire à la spec. Écartée.

## Conséquences

- La qualité du raccord doit être vérifiée visuellement. Un test automatisé vérifie aussi qu'à graine égale, un bloc généré est identique quel que soit l'ordre de déblocage, tant que ses voisins n'ont pas été modifiés.
- Le nombre de fichiers et le poids de la sauvegarde ne croissent qu'avec les blocs débloqués.
