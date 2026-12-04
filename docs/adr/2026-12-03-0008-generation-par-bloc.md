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

## Mise à jour du 2026-12-04 (palier 1)

- **Terrain vierge :** il utilise désormais le type `vierge` (ardoise), et non plus l'herbe ([ADR-0010](2026-12-04-0010-fond-verrouille-et-grille.md)). Un monde neuf démarre vierge. La génération s'applique au déblocage en mode « Généré », ou avec l'outil « Générer un bloc ».
- **Règles de génération :** elles sont décrites dans `data/generation.json` ([ADR-0005](2026-12-03-0005-contenu-defini-par-donnees.md)). C'est une liste de couches appliquées dans l'ordre sur un fond d'herbe : terre en plaques, roche en affleurements, boue en flaques. Chaque couche donne :
  - un type de sol ;
  - une échelle de bruit ;
  - un seuil ;
  - une largeur de fondu ;
  - un décalage de graine.
- **Déterminisme :**
  - Le bruit vient de `FastNoiseLite`, intégré au moteur. Il est configuré uniquement à partir de la graine du monde et du décalage de chaque couche, puis échantillonné en coordonnées monde, par image entière (`get_image` avec décalage) plutôt que texel par texel.
  - La **base générée** d'un bloc, sans aucune bande, ne dépend que de la graine et de ses coordonnées. Elle est identique octet pour octet à chaque calcul.
  - Elle est gardée en cache mémoire pour les blocs « générés intacts », et recalculée au chargement si besoin.
- **Blocs « générés intacts » :**
  - Un bloc est marqué intact quand il vient d'être généré. Il perd ce statut dès qu'un outil d'édition y écrit.
  - Les bandes de raccord ne comptent pas comme une édition.
  - Ce statut est **sauvegardé** dans `world.json`, par bloc (`"genere_intact": true`). Le champ est facultatif : absent, il vaut faux. Les mondes déjà sauvegardés restent donc valides, et `format_version` ne change pas ([ADR-0004](2026-12-03-0004-format-de-sauvegarde-lisible.md)).
- **Bandes de raccord (16 texels, soit 64 unités, le long de chaque bord) :** un bloc généré intact est la base générée, modifiée sur chaque bord selon le voisin.
  - **Voisin verrouillé, ou débloqué entièrement vierge :** les poids sont fondus vers 100 % `vierge` à la frontière, avec un profil adouci et une largeur modulée par un bruit pour que le bord ne soit pas droit.
  - **Voisin généré intact :** pas de bande ; la base est continue d'un bloc à l'autre.
  - **Voisin retouché à la main (ni intact, ni entièrement vierge) :** les poids sont fondus vers la rangée de bord réelle du voisin.
  - Les coins combinent les deux bords en prenant le fondu le plus fort.
- **Recalcul :**
  - Après chaque commande, chaque bloc généré intact voisin d'un bloc dont l'état a changé recalcule ses bandes, à partir de la base en cache.
  - L'état d'un bloc change quand il est débloqué, verrouillé, généré, retouché, ou que sa rangée de bord change.
  - Ce recalcul fait partie de la même commande, et s'annule avec elle. L'état final ne dépend donc que des blocs actuels, jamais de l'ordre des opérations.
- **Palette :** les types générés et les types du fondu entrent dans la palette du bloc selon la règle des 8 types ([ADR-0011](2026-12-04-0011-peinture-des-sols-par-bloc.md)). Si la palette déborde, le fondu remplace le type manquant par `vierge`.
