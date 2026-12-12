---
name: domain-modeling
description: Build and sharpen a project's domain model. Use when discussing codebase terminology, writing or editing a GLOSSAIRE.md, or recording or editing an ADR.
---

# Domain Modeling

Actively build and sharpen the project's domain model as you design. This is the *active* discipline: challenging terms, inventing edge-case scenarios, and writing the glossary and decisions down the moment they crystallise. (Merely *reading* `GLOSSAIRE.md` for vocabulary is not this skill: that's a one-line habit any skill can do. This skill is for when you're changing the model, not just consuming it.)

## File structure (Projet Sandbox)

```
/
├── GLOSSAIRE.md          ← the project's shared language, in French
├── docs/
│   ├── adr/              ← dated ADRs, see ADR-FORMAT.md
│   └── specs/<domaine>/  ← functional specs (what the player sees and does)
└── src/
```

The project has a single context. Create `GLOSSAIRE.md` lazily, when the first term is resolved. The functional rules of the game belong in `docs/specs/`, not in the glossary.

## During the session

### Challenge against the glossary

When the user uses a term that conflicts with the existing language in `GLOSSAIRE.md`, call it out immediately. "Your glossary defines 'cancellation' as X, but you seem to mean Y. Which is it?"

### Sharpen fuzzy language

When the user uses vague or overloaded terms, propose a precise canonical term. "You're saying 'account': do you mean the Customer or the User? Those are different things."

### Discuss concrete scenarios

When domain relationships are being discussed, stress-test them with specific scenarios. Invent scenarios that probe edge cases and force the user to be precise about the boundaries between concepts.

### Cross-reference with code

When the user states how something works, check whether the code agrees. If you find a contradiction, surface it: "Your code cancels entire Orders, but you just said partial cancellation is possible. Which is right?"

### Update GLOSSAIRE.md inline

When a term is resolved, update `GLOSSAIRE.md` right there. Don't batch these up: capture them as they happen. Use the format in [GLOSSAIRE-FORMAT.md](./GLOSSAIRE-FORMAT.md).

`GLOSSAIRE.md` should be totally devoid of implementation details. Do not treat `GLOSSAIRE.md` as a spec, a scratch pad, or a repository for implementation decisions. It is a glossary and nothing else.

### Offer ADRs sparingly

Only offer to create an ADR when all three are true:

1. **Hard to reverse**: the cost of changing your mind later is meaningful
2. **Surprising without context**: a future reader will wonder "why did they do it this way?"
3. **The result of a real trade-off**: there were genuine alternatives and you picked one for specific reasons

If any of the three is missing, skip the ADR. Use the format in [ADR-FORMAT.md](./ADR-FORMAT.md).
