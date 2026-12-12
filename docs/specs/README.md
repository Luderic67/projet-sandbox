# Spécifications fonctionnelles

Les specs décrivent **uniquement le fonctionnel** : ce que le joueur voit, fait et obtient, ainsi que les règles du jeu. On n'y trouve **ni code, ni détail technique**. Les choix techniques sont dans [`../adr`](../adr/README.md).

- **Organisation :** un dossier par domaine, avec un `README.md` d'entrée. On peut ajouter d'autres fichiers dans le dossier si le domaine grossit.
- **Mise à jour :** une spec est un document vivant. Elle reflète toujours le comportement voulu à date.

| Domaine | Contenu | État |
|---|---|---|
| [Vision](vision/README.md) | Intention, piliers, direction artistique, questions ouvertes | Validé dans le brainstorming |
| [Feuille de route](roadmap/README.md) | Phases et paliers | Phase A en cours de conception |
| [Le monde](world/README.md) | Phase A : blocs, caméra, sauvegarde, terrain, calques et détails, eau et chemins, eau et îles, décor | Palier 0 fait ; eau et chemins (palier 2) fait ; eau et îles en vérification |
| [Les races](races/README.md) | Aspect des personnages, éditeur de races, groupes, mannequins | En conception |
| [Les aventuriers](aventuriers/README.md) | Phase B : population, personnalités, journée type, bulles, relations, fiche, journal, registre | En vérification |
| [Les outils de debug](debug/README.md) | Mode dev seulement : panneau de debug, connecter des aventuriers | En vérification |
| [La bordure du monde](bordure/README.md) | Le vide autour du monde, la brume, les ombres de nuages, le curseur du pinceau | Fait |
| [L'interface](interface/README.md) | Charte, disposition de l'écran, rail d'outils, dock des menus, fenêtres, messages | En vérification |
