# Maquettes de la refonte de l'interface

Validées par l'utilisateur le 2026-12-06. Spec : [`docs/specs/interface/README.md`](../../specs/interface/README.md).

Ces fichiers sont les **sources** d'une toile de maquettes publiée comme artefact Claude (privé au compte de l'utilisateur) :
<https://claude.ai/artifact/VVkRAkhC4n3gNL4aa9CPqM>

Ils ne s'ouvrent pas seuls dans un navigateur : ils ont besoin du support de la toile (`support.js`), fourni par l'artefact. Ils servent de référence exacte (couleurs, tailles, textes, comportements) pour l'implémentation. Pour les modifier et les republier, passer par les outils d'artefacts de Claude (slug `e6c376eb-3f1c-4ec0-a77a-54abb01edca4`, fichiers sous `project/`).

| Fichier | Ce qu'il montre |
|---|---|
| `canvas.json` | La toile : place des maquettes et notes |
| `DispositionB.dc.html` | **Disposition retenue** : rail d'outils à gauche, réglages à côté, calques à droite |
| `Main.dc.html` | Disposition A (rangée d'outils au-dessus du dock), écartée |
| `Ecran.dc.html` | L'écran commun : carte, barre des chiffres, horloge et cloche, menu du monde, barre d'état, dock |
| `Reglages.dc.html` | Les réglages de chacun des 11 outils |
| `Calques.dc.html` | Le panneau des calques |
| `Races.dc.html` | L'éditeur des races |
| `Fenetres.dc.html` | Les fenêtres (nouveau monde, charger, confirmations, travail en cours) |
| `Notifications.dc.html`, `Notif.dc.html` | Les trois propositions de messages ; la **3 · Pile de messages** est retenue |
