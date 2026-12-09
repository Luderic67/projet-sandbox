# Maquettes du palier brume (grille, survol et bordure de carte)

Proposées le 2026-12-09, **en attente du choix de l'utilisateur**.

Ces fichiers sont les **sources** d'une toile de maquettes publiée comme artefact Claude (privé au compte de l'utilisateur) :
<https://claude.ai/artifact/4StjARsMgcjeE72u1KQvds>

Comme pour `refonte-interface/`, ils ne s'ouvrent pas seuls dans un navigateur (ils ont besoin du `support.js` de la toile). Les deux captures `apercu-*.png` montrent le rendu. Pour les modifier et les republier, passer par les outils d'artefacts de Claude (slug `1be8e359-db58-4677-a998-aec72513a106`, fichiers sous `project/`).

| Fichier | Ce qu'il montre |
|---|---|
| `canvas.json` | La toile : place des maquettes et notes |
| `Main.dc.html` | **A** : brume sombre (Northgard), grille carrée ; la scène commune, réglable (ambiance, grille, halo, densité) |
| `BrumeClaire.dc.html` | **B** : brume claire sur fond gris doux (l'image de référence de l'utilisateur) |
| `GrilleCarree.dc.html`, `GrilleLosanges.dc.html`, `GrillePoints.dc.html` | Les trois grilles du vide, révélées en halo autour de la souris |
| `PointsFixes.dc.html`, `PointsScintillants.dc.html`, `PointsNappes.dc.html` | Brume sombre et points rendus moins visibles au hasard : intensité fixe, scintillement, ou effacement par nappes (demandé le 2026-12-09) |
| `PointsEveil.dc.html` | **7** : sans survol, des points proches du terrain s'allument un instant au hasard (précision de l'utilisateur, 2026-12-09) |
| `Idees.dc.html` | Quatorze idées dans le même esprit, à choisir pour ce palier ou plus tard |
| `I05Ouverture.dc.html` … `I14Aventuriers.dc.html` | Les idées 5 à 14 de la liste, maquettées sur la brume sombre et les points (réglages de `Main.dc.html`) |
