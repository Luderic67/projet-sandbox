# ADR format (Projet Sandbox)

This project already has strict ADR rules. They win over anything generic.

- ADRs live in `docs/adr/`, named `AAAA-MM-JJ-NNNN-titre-court.md` (date of the decision, then the next free number). Scan `docs/adr/` for the highest number and add one.
- Start from the template `docs/adr/0000-modele.md` (Statut, Décidé le, Spec liée, Contexte, Décision, Options considérées, Conséquences). Write in French.
- Add the new ADR to the index in `docs/adr/README.md`.
- **Never rewrite or delete an accepted ADR.** When a decision changes, either append a dated note *« Mise à jour (date, tâche N) »* to the old ADR, or write a new ADR and set the old one's status to « Remplacé le AAAA-MM-JJ par ADR-XXXX ».
- Status starts at « Proposé » and becomes « Accepté » (dated) when the user validates the palier.
- Every new technical decision gets its ADR in the same change as the code (AGENTS.md).

## When to offer an ADR

All three must be true:

1. **Hard to reverse**: changing your mind later has a real cost.
2. **Surprising without context**: a future reader would wonder "why did they do it this way?".
3. **A real trade-off**: there were genuine alternatives and one was picked for specific reasons.

Note: in this project, AGENTS.md asks for an ADR for *every* technical decision of a palier. The three criteria above decide whether to *offer* one during a grilling session, not whether a palier's technical choices get written down.
