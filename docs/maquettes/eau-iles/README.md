# Maquettes du palier eau et îles

Validées par l'utilisateur le 2026-12-10. Spec : [`docs/specs/world/README.md`](../../specs/world/README.md#eau-et-îles).

Ces fichiers sont les **sources** d'une toile de maquettes publiée comme artefact Claude (privé au compte de l'utilisateur) :
<https://claude.ai/artifact/WNyn6cimyf9EWhGwi4EskB>

Ils ne s'ouvrent pas seuls dans un navigateur : ils ont besoin du support de la toile (`support.js`), fourni par l'artefact. Pour les modifier et les republier, passer par les outils d'artefacts de Claude (slug `edeaa175-fe45-4484-87c5-946316fa69a8`, fichiers sous `project/`). `ile.js` est le code de dessin commun, publié dans l'artefact comme fichier joint (`/_blob/d0031c54fe1ff06378117a0d4019f908`).

| Fichier | Ce qu'il montre |
|---|---|
| `canvas.json` | La toile : place des maquettes et notes |
| `Main.dc.html` | L'île qui sort de l'eau : Pinceau de sol (la terre monte tant qu'on appuie) et outil Eau (creuser) |
| `TypeEtendue.dc.html` | **A, retenue** : un clic choisit une eau entière, puis son type et sa couleur |
| `TypeZone.dc.html` | B, écartée : le type peint au pinceau |
| `TypesEtCouleurs.dc.html` | Les quatre types (Mer, Lac, Marais, Rivière) en mouvement et les cinq couleurs |
| `ile.js` | Hauteur du sol, plages, eau par type (houle, risées, courant, algues), nénuphars, roseaux, écume |
| `carte-par-defaut.png` | **Retenue le 2026-12-12** : la nouvelle carte par défaut (modèle « Exemple ») |
| `carte.js` | Le générateur de cette image (`node carte.js sortie.png 7`) : relief, écoulement de l'eau, humidité, puis sols fondus |

La carte du jeu est tirée du même algorithme par `tools/example_map.js`, qui l'écrit dans `data/example_map/`.
