# La bordure du monde

Palier « Fondu de brume » de la [feuille de route](../roadmap/README.md). Il change l'aspect de tout ce qui entoure le terrain débloqué : le vide des blocs verrouillés, le bord du terrain, et quelques effets qui vont avec. Il ne change aucune règle du jeu.

- **Maquettes validées le 2026-12-09** : [toile](https://claude.ai/artifact/4StjARsMgcjeE72u1KQvds), sources dans [`docs/maquettes/brume/`](../../maquettes/brume/README.md). Les maquettes qui font référence sont **7 · Points qui s'allument autour du terrain** (brume, points, survol) et les idées **8** (ombres de nuages), **11** (pinceau) et **14** (aventuriers et décor dans la brume).
- Référence de la [vision](../vision/README.md) : le bord de carte de Northgard, fondu au noir avec une brume froide.

## Choix faits par l'utilisateur (ne pas les redemander)

- **Brume sombre** (fondu au noir, brume froide), pas la brume claire sur fond gris.
- **Des points à la place de la grille** dans le vide.
- **Sans survol, des points proches du terrain s'allument au hasard**, puis s'éteignent. L'animation doit rester **très légère** : elle ne doit pas attirer l'œil.
- En plus de la brume et des points, ce palier contient **trois** idées de la liste : les **ombres de nuages**, le **curseur du pinceau assorti**, les **aventuriers et le décor qui se fondent dans la brume**.
- Les autres idées de la liste (brume qui s'ouvre au déblocage, brume qui s'écarte de la souris, brume qui suit l'heure, lucioles, repère G en points, ardoise en points, vignette au dézoom) **ne font pas partie de ce palier**.

## Ce que le joueur voit

### Le vide autour du monde

Les blocs verrouillés ne montrent plus une grille de lignes. Ils montrent :

- **un fond très sombre**, presque noir, légèrement bleuté près du terrain et plus noir en s'éloignant ;
- **des points fins et pâles partout dans le vide**, un à chaque croisement de l'ancienne grille (8 par côté de bloc), aussi visibles loin du terrain qu'à côté. Seuls les points qui s'allument (plus bas) restent près du terrain. Ils restent nets à tous les niveaux de zoom ;
- **le liseré des blocs disparaît** du vide : on ne voit plus le découpage en blocs, sauf avec l'outil Débloquer (plus bas).

### Les points qui s'allument

- De temps en temps, **un point proche du terrain s'allume** doucement, reste allumé un instant, puis s'éteint. Chaque point a son propre rythme.
- **Plus un point est loin du terrain, plus c'est rare.** Au-delà d'environ deux blocs, aucun point ne s'allume.
- Un point allumé est **à peine plus clair** que les autres, avec une lueur très faible. Le but est un frémissement qu'on remarque en regardant le bord, pas un clignotement.

### Le survol à la souris

- Quand la souris passe sur le vide, **les points s'allument en halo** autour d'elle : vifs au centre, de plus en plus pâles vers l'extérieur, avec une lueur froide. Le halo suit la souris sans délai.
- Le halo ne se voit **que sur le vide**, jamais sur le terrain (le terrain peint n'a pas de grille visible, comme le dit la spec [Le monde](../world/README.md)).
- Avec l'outil **Débloquer**, le bloc sous la souris, s'il peut être débloqué, **se dessine par un contour fin et lumineux aux coins arrondis**, avec une pastille **« Débloquer ce bloc »** au-dessus. Il remplace le contour actuel. Un bloc qu'on ne peut pas débloquer ne se dessine pas.

### La brume

- Une **vraie brume** entoure le terrain : plusieurs nappes de brume froide, grise et bleutée, qui **dérivent lentement**, chacune à sa vitesse et dans sa direction. C'est ce décalage qui donne l'impression de volume.
- La brume est **la plus épaisse juste au bord du terrain**. Elle s'éclaircit en s'éloignant, et le vide finit dans le noir.
- **Une nappe passe derrière le bord, une autre devant.** Celle de devant mord un peu sur le terrain : le bord n'est plus le carré des blocs, il devient **irrégulier et s'efface dans la brume**. Le terrain s'assombrit aussi légèrement en approchant du bord.
- La brume suit le terrain : quand on débloque un bloc, elle se place autour du nouveau bord.
- Elle reste la même de jour comme de nuit (la brume qui suit l'heure n'est pas dans ce palier).
- La brume ne gêne ni le pinceau ni les outils : on peut peindre et poser du décor jusqu'au bord du terrain, même sous la brume.

### Aventuriers et décor dans la brume

- **Les aventuriers ne quittent jamais les blocs débloqués** (règle inchangée). Ceux qui marchent près du bord passent **sous la nappe de devant** : ils s'estompent dans la brume au lieu d'être coupés net.
- **Le décor** dont le pied est sur un bloc débloqué peut déborder sur un bloc verrouillé (règle inchangée). La partie qui déborde **se fond dans la brume**, sans bord droit.
- Les noms, les bulles et la fiche des aventuriers restent lisibles : la brume ne passe pas devant l'interface.

### Les ombres de nuages

- De **grandes ombres douces** passent lentement sur le terrain, comme des nuages vus d'en haut. Elles assombrissent un peu le sol, le décor et les personnages.
- Elles sont **lentes et discrètes** : il faut plusieurs dizaines de secondes pour qu'une ombre traverse un bloc. Elles ne changent jamais assez la couleur du sol pour gêner la peinture.
- Elles ne passent que sur le terrain débloqué, pas sur le vide.

### Le curseur du pinceau

- Le cercle qui montre la taille du pinceau (Pinceau, Gomme, Adoucir, Pinceau de décor) devient **un anneau fin, blanc et lumineux**, avec la même lueur froide que les points. Il remplace le cercle doré actuel.
- Il garde son rôle : il montre exactement la taille du pinceau, à tous les zooms.

## Ce qui ne change pas

- Les règles des blocs, du déblocage et de la caméra.
- L'espace de jeu vierge (ardoise et sa grille), la grille de repère de la touche **G**, la peinture et le décor.
- Les sauvegardes : rien de ce palier n'est enregistré.

## Fluidité

- Tout le monde doit rester fluide, **les 256 blocs débloqués compris**, et au dézoom maximum, avec une forêt dense et des aventuriers à l'écran.

## Critères de réussite

- Le vide montre des points pâles, sans lignes ni liseré de bloc ; certains points proches du terrain s'allument très discrètement, sans survol.
- La souris allume les points en halo sur le vide, jamais sur le terrain.
- Avec l'outil Débloquer, un bloc débloquable se dessine avec son contour arrondi et la pastille « Débloquer ce bloc ».
- Une brume en plusieurs nappes qui dérivent entoure le terrain ; le bord du terrain est irrégulier et se perd dans la brume ; la brume se replace après un déblocage.
- Un aventurier ou un arbre au bord s'estompe dans la brume, sans coupure nette.
- Des ombres de nuages passent lentement sur le terrain seulement.
- Le curseur du pinceau est un anneau fin et lumineux, à la bonne taille.
- Le jeu reste fluide dans les conditions ci-dessus.
