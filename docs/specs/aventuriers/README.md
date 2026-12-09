# Les aventuriers

*Palier « Aventuriers » (phase B) : les joueurs simulés du MMO se connectent, se déplacent, cherchent ce qu'ils aiment, se parlent, pensent tout haut, se lassent et partent. Les choix techniques seront dans un ADR dédié. La **charte de l'interface** et sa refonte de l'écran suivent ce palier ([L'interface](../interface/README.md)) ; le **fondu de brume** en bordure de carte aura son propre petit palier.*

## But

Le joueur regarde **son MMO prendre vie**. Des aventuriers arrivent, chacun avec **sa personnalité et ses habitudes**, et vivent leurs soirées dans le monde que le joueur a dessiné. Le joueur n'intervient jamais : il **observe**, comprend ce qu'ils veulent et ce qui leur manque, et en tire ses décisions de création.

- **Aucun aventurier ne se comporte comme un autre** : ils n'aiment pas les mêmes choses, ne jouent pas aux mêmes heures et ne réagissent pas de la même façon.
- **On lit leurs envies et leurs plaintes** directement sur la carte, par de **vraies petites phrases**, des pensées et des émotes.
- **Tout ce qu'un aventurier a vécu est consultable** : sa fiche, son journal complet, ses relations, et le registre de tous les joueurs.
- **Le monde du joueur compte** : les aventuriers réagissent au décor, aux blocs ouverts, au vide.
- **Une petite communauté** : quelques joueurs, une dizaine au plus, qu'on apprend à connaître un par un.

## Hors périmètre du palier

- **Récolte, métiers, monstres, combats, quêtes, objets, argent, niveaux** : ils arrivent avec leurs paliers. Ici, un aventurier qui en a envie **cherche, ne trouve pas et le dit** (voir [Ce qu'on peut faire dans ce palier](#ce-quon-peut-faire-dans-ce-palier)).
- **L'ajout en ami, les groupes, clans, factions et guildes** : phase E. Ici, les relations naissent seules des rencontres ; personne ne voyage en groupe.
- **L'arrivée de nouveaux joueurs et la croissance de la population** : un palier à part, avec les places sur le serveur, l'ajout de capacité, la répartition de la charge et les temps de chargement. Ici, la population ne fait que **diminuer** (départs) ou se **reconstituer** (retours).
- **Le temps accéléré et les milliers d'aventuriers** : palier « Grande échelle ». Ici, l'horloge tourne à une seule vitesse, avec une pause.
- **Les évènements** (organisés par le joueur, ou subis comme les vacances) : palier « Calendrier et évènements ».
- **Les points d'apparition placés par le joueur** : palier « Zones ». Ici, il n'y a qu'un point d'arrivée, placé par le jeu.
- **Le dock d'outils en bas de l'écran** : il arrive avec la refonte de l'interface (palier suivant). Ici, le registre s'ouvre par la touche J et un bouton « Joueurs » rangé avec les outils actuels.
- **Les abonnements et le lien entre départs et revenus** : phase E.
- **Agir sur un aventurier** (le déplacer, lui parler, le bannir) : jamais. Le joueur reste spectateur.

## Ce qui ferait échouer le palier

- **Des clones de comportement** : deux aventuriers qui font la même chose au même moment pour les mêmes raisons, ou des phrases qui se répètent mot pour mot à l'écran.
- **Des aventuriers qui traversent les arbres et les rochers**, ou qui passent toujours devant le décor.
- **Un monde qui se vide en une soirée** sans que le joueur ait compris pourquoi, ou au contraire des aventuriers que rien ne lasse.
- **Un journal qui ment** : une rencontre, une phrase ou un déplacement inscrit au journal qui n'a pas eu lieu là où il est indiqué.
- **Une perte de fluidité** quand les aventuriers marchent, parlent et que la caméra les suit.
- **Des bulles qui couvrent l'écran** au point de ne plus voir la carte.

---

## Le temps du jeu

- **Une minute réelle = une heure de jeu.** Une journée de jeu dure donc 24 minutes.
- **L'horloge** s'affiche en haut, au centre : « Jour 3 · 21:40 », avec une petite icône de soleil ou de lune selon l'heure.
- **La pause** : la touche **Espace** ou un clic sur l'horloge arrête tout (horloge, déplacements, bulles). On peut toujours éditer, ouvrir les fiches et le registre pendant la pause. Un second appui relance.
- **L'ouverture du serveur** : un nouveau monde commence au **Jour 1, 18:00**, le soir de l'ouverture.

## La population

### Arrivées

- **Le jour de l'ouverture**, une **poignée de joueurs** s'inscrit : **8** par défaut, réglable de 1 à 12.
- **Le soir de l'ouverture, tous viennent voir** : chacun se connecte dans les premières heures, puis suit ses propres habitudes dès le lendemain.
- **Personne d'autre n'arrive** à ce palier. La population ne change que par les départs et les retours.
- **Chaque nouvel aventurier** est un individu d'une race du monde ([Les races](../races/README.md)), tirée **à chances égales** entre les races. Il reçoit un **nom** sans doublon dans le monde :
  - les quatre races d'exemple ont chacune leur liste de noms, à leur image (Brakka, Thrag pour les orcs ; Liora, Eldrin pour les elfes…) ;
  - une race créée par le joueur pioche dans une **liste commune** de noms de fantasy.
- **Sa première connexion** se fait au **point d'arrivée**. Les fois suivantes, il reprend **là où il s'était déconnecté**.

### Quand le joueur modifie ses races

- **Modifier une race** change aussitôt l'apparence de tous ses joueurs, comme un patch. Leur journal ne le note pas.
- **Supprimer une race jouée** demande une confirmation (« 3 joueurs jouent cette race : ils quitteront le jeu »). Ses joueurs passent alors au statut **Parti**, avec la raison « sa race a été supprimée ». Ils gardent leur fiche et leur journal, avec leur dernière apparence, et **ne reviennent jamais**.

### Le point d'arrivée

- Le jeu le place **au centre de la zone de départ** (les 4 × 4 blocs débloqués au début).
- Il se voit sur la carte comme un **petit repère discret au sol**, sans bâtiment.
- Si le joueur pose du décor dessus, les arrivants apparaissent **juste à côté**, sur le premier espace libre.

### Statuts

Chaque joueur inscrit a un des quatre statuts :

| Statut | Sens |
|---|---|
| **En ligne** | il est sur la carte en ce moment |
| **Hors ligne** | il joue encore, mais pas maintenant |
| **Parti** | il a quitté le jeu, avec une **raison** (« rien à récolter », « aucun monstre », « personne avec qui jouer »…) |
| **Revenu** | il était parti et il est revenu voir si le jeu avait changé |

**Rien ne disparaît** : la fiche et le journal d'un joueur parti restent consultables.

### Départs et retours

- **Partir** : après une session qui finit mal, un aventurier peut décider d'arrêter. Plus son humeur est basse, et plus les mauvaises sessions se suivent, plus il a de chances de partir. La **raison** est sa plainte la plus fréquente sur ses dernières sessions.
- **Revenir** : un joueur parti peut revenir, **jamais avant 3 jours de jeu**. Ses chances grandissent :
  - avec le **temps écoulé** depuis son départ ;
  - avec **ce qui a changé** dans le monde depuis : blocs débloqués, décor posé, sols peints.
- **Un joueur revenu** a moins de patience. S'il est encore déçu, il **repart plus vite**, et il a moins de chances de revenir une seconde fois.
- Son journal le raconte : « Revient voir si le jeu a changé, après 6 jours », puis, le cas échéant, « Repart : toujours rien à récolter ».

## Qui est chaque aventurier

Chaque aventurier est tiré au hasard à son inscription, puis **garde sa personnalité** pour toujours. Deux aventuriers ne sont jamais identiques.

### Ses envies

- **Cinq envies** : **Métiers**, **Exploration**, **Quêtes**, **Social**, **Combat**.
- Chacune a un **penchant** de 0 à 100 %. Un aventurier a en général une ou deux envies fortes et le reste plus faible. Exemples : Aldric aime surtout les métiers et un peu l'exploration ; Brakka ne vit que pour le combat ; Mork vient pour parler.
- Les penchants **ne dépendent pas de la race** à ce palier (les préférences de race viendront avec ses règles, en phase C).

### Son tempérament

Trois traits, tirés eux aussi au hasard :

- **Patience** : combien de temps il cherche avant d'abandonner.
- **Bavardage** : à quel point il parle et pense tout haut.
- **Caractère** : plutôt **enjoué**, **neutre** ou **ronchon**. Il colore ses phrases et son humeur de départ.

### Ses habitudes

- **Plage horaire** : quand il se connecte en général. Profils possibles : matin, midi, après-midi, **soir** (le plus courant) et nuit. Il se connecte à son heure **à une demi-heure près**, jamais pile.
- **Durée de session** : de 30 minutes à 4 heures de jeu.
- **Fréquence** : tous les jours, ou un jour sur deux, ou de temps en temps.
- **Coin préféré** : il se forme tout seul, là où l'aventurier a passé ses meilleurs moments. Il porte un nom simple, tiré de sa position et de ce qui s'y trouve : « la forêt au nord », « les rochers à l'est », « près de l'arrivée ».

## La journée type

```
19:40  se connecte, à son heure habituelle (± un peu)
       → la 1re fois au point d'arrivée, ensuite là où il s'était arrêté
19:45  choisit une envie, tirée selon ses penchants (et ce qui l'a déçu récemment)
       → cherche ce qu'il faut pour cette envie dans les blocs ouverts
20:10  trouve      → il le fait, son humeur remonte
       ne trouve pas → « Il n'y a rien à récolter ici… », sa patience baisse
       croise quelqu'un → parfois une discussion, l'affinité bouge
21:30  fin de sa durée habituelle, ou patience à bout → se déconnecte
       (s'il part fâché, son journal le note : « une heure plus tôt que d'habitude »)
```

- Au cours d'une session, il **change d'envie** quand la précédente est satisfaite ou qu'il y renonce.
- Une envie qui l'a **déçu plusieurs fois** de suite est un peu moins souvent choisie, mais ne disparaît jamais : c'est ce qui le fera partir.

### Ce qu'on peut faire dans ce palier

| Envie | Ce qui se passe |
|---|---|
| **Exploration** | Vraie. Il va vers les endroits **qu'il n'a pas encore vus** dans les blocs ouverts. Un bloc tout juste débloqué ou un coin fraîchement décoré l'attire. Quand il a tout vu, il s'ennuie : « J'ai fait le tour. » |
| **Social** | Vraie. Il va vers d'autres aventuriers en ligne, de préférence ceux qu'il apprécie, et discute. |
| **Métiers** | Il cherche de quoi récolter. Il **repère** les arbres et les rochers et en parle (« Plein de chênes ici… dommage qu'on ne puisse rien en faire »), mais ne peut rien récolter. Sa patience baisse. |
| **Combat** | Il cherche des monstres, n'en trouve pas et le dit. |
| **Quêtes** | Il cherche quelqu'un ou quelque chose qui donne des quêtes, n'en trouve pas et le dit. |

Ainsi, la plainte « rien à récolter » devient **le signal** que le joueur doit ajouter du contenu. Par défaut, la patience est réglée pour qu'un aventurier déçu reste **quelques sessions** avant de partir, pas une seule soirée.

## L'humeur et la patience

- **L'humeur** va de 0 à 100 %. Elle commence vers 70 % (un peu plus si enjoué, un peu moins si ronchon).
  - **Elle monte** : un endroit nouveau découvert, une bonne discussion, un ami croisé, un joli coin.
  - **Elle baisse** : une recherche abandonnée, l'ennui, une rencontre avec quelqu'un qui le froisse, un coin vide.
  - Elle se **conserve d'une session à l'autre**, et remonte un peu pendant qu'il est hors ligne.
- **La patience** est une jauge propre à **ce qu'il cherche en ce moment**. Elle se vide tant qu'il ne trouve pas ; à zéro, il **renonce**, dit ce qui manque, et son humeur baisse.
- **Une humeur trop basse** le fait se déconnecter plus tôt que d'habitude.
- **Ses plaintes** sont retenues (« rien à récolter », « aucun monstre », « aucune quête », « personne avec qui jouer », « j'ai fait le tour ») : elles nourrissent la raison de départ et le chiffre « On se plaint ».

## Se déplacer

- Les aventuriers **marchent** (animation de marche des races) et s'arrêtent au **repos** pour parler, regarder ou réfléchir. Ils courent rarement, quand ils sont pressés de rejoindre un ami.
- **Ils contournent le décor** : arbres, rochers, buissons et tout élément de décor qui occupe le sol. Les petits détails peints (herbes, fleurs, cailloux) ne gênent pas.
- **Ils restent sur les blocs débloqués.** Ils peuvent longer la bordure, jamais y entrer.
- **Ils passent derrière le décor** : un aventurier derrière un arbre est caché par lui, comme un arbre derrière un autre.
- **Le monde peut changer sous leurs pieds** : si le joueur pose un arbre sur leur chemin, ils le contournent ; s'il en pose un sur un aventurier, celui-ci est **poussé juste à côté**. Les chemins s'adaptent sans qu'on attende.
- **L'eau les arrête** (palier 2) : ils ne traversent ni rivière ni lac. Ils passent par les **ponts** et font le tour des lacs.
- **Ils préfèrent les chemins** (palier 2) : une route, un sentier tracé ou un sentier naturel bien marqué les attire, s'il ne les détourne pas trop. Plus un sentier naturel est marqué, plus il attire. En marchant, ils **usent le sol** et creusent eux-mêmes ces sentiers (voir [Les sentiers naturels](../world/README.md#les-sentiers-naturels)).
- **Jamais en file indienne** (palier 2) : sur un chemin comme dans l'herbe, chacun garde **son propre écart** au milieu, qui varie doucement en marchant ; deux aventuriers qui se croisent ou se suivent **s'écartent** l'un de l'autre. Personne ne marche pile au milieu, personne ne marche dans les pas d'un autre.
- **Chacun seul** : les aventuriers ne forment pas de groupes à ce palier. Deux amis peuvent marcher l'un vers l'autre et discuter, puis chacun repart.

## Parler, penser, réagir

Trois formes de bulles, au style validé (maquette `docs/maquettes/aventuriers-bulles.html`, variante « Carte blanche, la phrase seule », et les émotes de `docs/maquettes/bordure-brume.html`) :

| Forme | Aspect | Usage |
|---|---|---|
| **Parole** | une carte blanc cassé, la **phrase seule** ; le nom de l'aventurier s'affiche **au survol** | ce qu'il dit aux autres |
| **Pensée** | un **fin contour blanc**, sans fond plein, et **deux petits points** qui mènent à la tête | ce qu'il pense tout seul |
| **Émote** | un **petit rond blanc** avec une icône au trait | une réaction sans mots |

- **Émotes** : content, surpris, perdu, s'ennuie, fâché, réfléchit.
- **Les phrases sont de vraies phrases**, courtes, dans le ton d'un chat de MMO : « Quelqu'un sait où on trouve du minerai ? », « Aucune idée, j'ai rien vu non plus. », « Joli coin, ces chênes. »
- **Sujets** :
  - saluer, dire au revoir ;
  - se plaindre de ce qui manque (selon l'envie déçue) ;
  - demander aux autres (« Il y a des monstres quelque part ? ») et répondre, d'accord ou non ;
  - **réagir au décor du joueur** : un coin dense (« Joli coin, ces chênes » : la phrase nomme le type de décor), un coin vide (« C'est vide par ici »), des fleurs, des rochers ;
  - réagir à la nouveauté : un bloc qui vient d'ouvrir, un endroit jamais vu ;
  - parler de son humeur (« Si demain c'est pareil, j'arrête. »).
- **Variété** : chaque sujet a de nombreuses tournures, nuancées par le caractère (un ronchon ne dit pas les choses comme un enjoué). Un même aventurier ne répète jamais la même phrase deux fois de suite, et deux aventuriers proches ne disent pas la même chose au même moment.
- **Discussions** : deux aventuriers qui se croisent peuvent échanger **quelques répliques** (2 à 6), chacun à son tour, face à face. Un bavard lance plus souvent la discussion.
- **Pensées** : plus rares que les paroles ; elles disent ce qu'il cherche, ce qu'il ressent ou ce qu'il voit.
- **Lisibilité à l'écran** :
  - les bulles ne s'affichent qu'à partir d'un **zoom suffisant** pour les lire ; plus loin, seules les émotes restent ;
  - le nombre de bulles visibles en même temps est **limité** ; l'aventurier **sélectionné** ou **suivi** passe toujours en priorité ;
  - une bulle reste le temps de la lire (selon sa longueur), puis s'efface en douceur ;
  - **tout ce qui est dit ou pensé est inscrit au journal**, même si la bulle n'a pas été affichée.

## Rencontres et relations

- **Une rencontre** a lieu quand deux aventuriers en ligne se croisent d'assez près et **échangent** (une discussion ou au moins un salut). Chacun garde le souvenir de l'autre.
- **L'affinité** de chacun envers l'autre bouge à chaque rencontre :
  - **elle monte** : envies en commun, une bonne discussion, la même plainte partagée (« toi non plus, t'as rien trouvé ? »), deux caractères qui s'accordent ;
  - **elle baisse** : des humeurs qui s'opposent, un ronchon face à un enjoué fatigant, un désaccord.
- **Étiquettes**, tirées de l'affinité :
  - **Connaissance** : croisé, sans plus ;
  - **Ami** : forte affinité. Un aventurier qui a envie de social va **chercher ses amis en ligne** en priorité ;
  - **Le froisse** : affinité négative. Il l'évite.
- L'affinité n'est pas forcément la même dans les deux sens.

## Ce que voit le joueur

Tous les écrans suivent la **charte de l'interface** ([L'interface](../interface/README.md)) : panneaux translucides sombres, cartes blanc cassé, icônes au trait, pastilles de statut. Références : Tiny Glade, WareTrack.

### Sur la carte

- **Survol d'un aventurier** : son nom apparaît au-dessus de lui.
- **Clic** : il est **sélectionné** (un anneau clair au sol) et **sa fiche s'ouvre** dans la colonne de droite.
- **Localiser et suivre** : le bouton rond de la fiche centre la caméra sur lui, puis la caméra le **suit**. Déplacer la caméra à la main arrête le suivi.
- **Échap** ferme la fiche et désélectionne.

### La barre des chiffres

En haut à gauche, une seule barre en trois cases :

- **En ligne** : le nombre d'aventuriers connectés, avec l'écart sur la dernière heure de jeu (« 6 +2 ») ;
- **Humeur** : l'humeur moyenne des aventuriers en ligne, avec son écart (« 62 % −3 ») ;
- **On se plaint** : la plainte la plus fréquente parmi les aventuriers en ligne ces dernières heures, avec sa part (« rien à récolter · 41 % »).

### La fiche d'un aventurier

Aspect de référence : `docs/maquettes/aventuriers-fiche.html`.

- **En-tête** : portrait carré, nom, race et statut (« Humain · en ligne depuis 42 min », « hors ligne depuis hier », « a quitté le jeu il y a 3 jours »), bouton rond **localiser et suivre** (grisé s'il n'est pas en ligne), bouton fermer.
- **Rail d'onglets vertical**, à gauche de la colonne, avec une bulle d'aide au survol :
  - actifs : **Aperçu**, **Journal**, **Relations** ;
  - grisés jusqu'à leur palier : **Sac**, **Équipement**, **Stats**, **Métiers**.
- **Aperçu** :
  - **Ce qu'il cherche maintenant** : une carte blanche avec l'envie en cours, depuis quand, et sa **jauge de patience** (« Cherche un coin à récolter · depuis 25 min, sans succès »). Hors ligne : « Hors ligne · revient en général vers 20 h ». Parti : « A quitté le jeu : rien à récolter ».
  - **Ses envies** : un **graphique en radar** à cinq branches, avec en pointillé **la moyenne de sa race** (calculée sur tous les aventuriers de cette race).
  - **Ses habitudes** : une grille 2 × 2 avec icônes : plage horaire, durée de session, coin préféré, humeur.
  - **Dernièrement** : les **5 derniers événements** du journal, puis le bouton **« Tout son journal »**.
- **Journal** : voir ci-dessous.
- **Relations** : la liste des aventuriers qu'il a rencontrés, avec leur race, le nombre de rencontres, la dernière fois, l'**étiquette** et une **jauge d'affinité**. Un filtre en haut : Tous, Amis, Connaissances (avec leur nombre).
- **Naviguer d'une fiche à l'autre** : un clic sur le nom d'un autre aventurier, dans les relations ou le journal, ouvre **sa** fiche. Un bouton **« ← Retour à Aldric »** ramène à la précédente.

### Le journal

- **Tout l'historique** de l'aventurier, depuis son inscription, sous forme de **frise verticale regroupée par session** (« Ce soir 20:58 – maintenant », « Hier 21:05 – 23:10 »), la plus récente en haut.
- **Événements de ce palier** :
  - se connecte ; se déconnecte (avec la raison si c'est plus tôt que d'habitude : « Part fâché, une heure plus tôt que d'habitude ») ;
  - pense « … » ; dit « … » ; la réponse de l'autre, avec son nom ;
  - rencontre (« Retrouve Brakka, 5ᵉ fois ») ;
  - découvre un endroit ;
  - cherche sans trouver, renonce (« Renonce à chercher du minerai ») ;
  - quitte le jeu (avec la raison) ; revient.
- **Filtres** : Tout, Pensées, Paroles, Rencontres, Connexions, Découvertes. Les filtres des paliers suivants sont déjà là, **grisés** : Combats, Butin, Échanges, Quêtes, Métiers. Une bulle d'aide dit avec quel palier ils arrivent.
- Le journal d'un joueur parti reste lisible en entier.

### Le registre des joueurs

Aspect de référence : `docs/maquettes/aventuriers-registre.html` (ses chiffres sont pour l'exemple ; le dock en bas et le lien « Voir un exemple » sont des outils de maquette, pas du jeu).

- **Ouverture** : touche **J** ou bouton **Joueurs**. Il s'ouvre dans un grand panneau à gauche, la carte s'assombrit un peu derrière. J ou la croix le ferme.
- **En-tête** : « Joueurs », le nombre d'inscrits depuis l'ouverture, puis les **partis** et **revenus** du jour. Les arrivées s'y ajouteront avec le palier de la population.
- **Outils** :
  - une **recherche** par nom ;
  - le filtre de **statut** : Tous, En ligne, Hors ligne, Partis, Revenus, avec leur nombre ;
  - à sa droite, un bouton **« Trier »** qui affiche le tri en cours et son sens (« Trier : Humeur ↓ »), et une pastille qui compte les filtres actifs. Un clic **déplie** le panneau des tris et filtres :
    - **Trier par** : Temps de jeu (par défaut), Humeur, Ancienneté, Amis ; puis, grisés jusqu'à leur palier : Niveau, Argent, Monstres tués, Récoltes, Quêtes finies ;
    - **Ordre** : du plus grand ou du plus petit ;
    - **Race**, **Envie principale**, **Humeur** (Contents, Mitigés, Mécontents) : des filtres **à choix multiples**. « Toutes » est coché au départ ; cliquer un autre choix décoche « Toutes » et coche celui-là ; on peut en cocher plusieurs ; tout décocher revient à « Toutes » ;
    - **Tout réinitialiser**.
- **Tableau**, une ligne par joueur :
  - **rang** selon le tri, les trois premiers en or, argent et bronze ;
  - **joueur** : visage, nom, race, « inscrit il y a 12 j » ;
  - **statut** en pastille de couleur, avec la raison sous « Parti » ;
  - **envie principale**, **humeur** en jauge, **temps de jeu** total, **dernière présence** (« maintenant », « il y a 5 h », « il y a 3 j »).
  - Les colonnes **Niveau** et **Argent** apparaîtront avec leurs paliers.
- **Un clic sur une ligne** ouvre la fiche dans la colonne de droite, et la ligne reste surlignée.

### Réglages de la simulation

Un petit panneau **« Simulation »**, ouvert par un bouton discret à côté de l'horloge :

- **Joueurs à l'ouverture** (8 par défaut, de 1 à 12) : il ne compte que pour un monde dont le serveur n'a pas encore ouvert ;
- **Patience générale** : de « très patients » à « très exigeants » (au milieu par défaut). Elle agit sur tous les aventuriers, sans changer leurs différences.

Les réglages s'appliquent à la suite de la partie ; ils ne réécrivent pas le passé.

## Sauvegarde

- **Tout est sauvegardé avec le monde** : l'heure, chaque joueur inscrit (aspect, personnalité, statut, humeur, position), son journal complet et ses relations, le point d'arrivée et les réglages.
- Un monde rechargé **reprend exactement** où il en était : les mêmes aventuriers en ligne, au même endroit.
- **Un monde plus ancien** s'ouvre au Jour 1, 18:00, sans joueur, et le serveur ouvre : la poignée de joueurs arrive.
- Les **mannequins** restent à part : ce ne sont pas des aventuriers, ils ne sont toujours pas sauvegardés.

---

**Le palier est atteint quand :**
- le serveur ouvre au Jour 1, 18:00 : la poignée de joueurs réglée arrive au point d'arrivée dans les premières heures, et personne d'autre n'arrive ensuite ;
- chaque aventurier se connecte à ses heures, reste le temps de ses habitudes, et reprend là où il s'était arrêté ;
- sur une soirée observée, deux aventuriers pris au hasard n'ont ni les mêmes envies, ni les mêmes horaires, ni les mêmes phrases ;
- les explorateurs découvrent vraiment les blocs ouverts, les sociables se rejoignent et discutent, et les autres cherchent, se plaignent avec de vraies phrases et finissent par partir avec une raison ;
- un joueur parti peut revenir quelques jours plus tard, plus souvent si le monde a changé, et repart plus vite s'il est encore déçu ;
- les aventuriers contournent le décor, passent derrière les arbres, restent sur les blocs ouverts et s'adaptent au décor posé pendant qu'ils marchent ;
- paroles, pensées et émotes s'affichent au style validé, sans couvrir l'écran, et tout est inscrit au journal ;
- les rencontres créent des relations, avec affinité et étiquettes, et les amis se recherchent ;
- la fiche (aperçu, journal, relations), la navigation entre fiches, le suivi caméra, la barre des chiffres, l'horloge, la pause et le registre fonctionnent comme décrit ;
- le jeu reste fluide (60 images par seconde sur la machine de référence) avec tous les joueurs en ligne, caméra en mouvement ; pour préparer la « Grande échelle », on **mesure** aussi 300 aventuriers en ligne, sans cible ;
- un monde sauvegardé puis rechargé reprend à l'identique, journaux et relations compris, et un monde plus ancien s'ouvre sur l'ouverture du serveur.
