# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack

PC game for Steam, built with Godot 4.7.2 in GDScript (Compatibility renderer), played with mouse and keyboard on a desktop screen. The interface is built in Godot. The HTML mockups in `.superpowers/brainstorm/` and `docs/maquettes/` are design references only. "web" above is the nearest value the schema offers for a desktop, mouse-driven interface. It is not a web product.

## Users

The player, alone at their PC. They design their own MMO and run it like a manager: they create the world, the races, and later the stats, classes, items and quests. Then they watch the simulated adventurers live in it.

## Product Purpose

A sandbox management game in which the player designs their own MMO and keeps it alive. The world is populated by simulated adventurers, not real players. Success means the player sees their world come alive, reads what the adventurers think of it, and adjusts the design to keep their subscribers.

## Positioning

It draws on MMOS: MMO Simulator, RimWorld and Dofus, and aims to go further than MMOS:
- richer visuals that still stay light;
- no creative ceiling: the player imports their own assets, defines their own stats and formulas, and works on a large map that grows during the game;
- MMO mechanics as deep as Dofus's, with a very developed economy;
- stories that emerge from the simulation, as in RimWorld.

## Operating Context

- **The player is a spectator.** They never act directly: no game-master actions, no manual bans. Problems such as bots or inflation are solved by changing the design of the world and its rules.
- **The world runs in real time.** Fights take place in a separate turn-based tactical view, on a grid, inspired by Dofus.
- **Creating costs money and time.** The money comes from subscriptions. Each creation has a development delay, so patches have to be planned, and the number of projects in progress is limited.
- **The map is edited freely, with no visible grid.** It is split into blocks that the player unlocks over time.

## Capabilities and Constraints

**Already built:**
- palier 0, the base;
- terrain and terraforming;
- layers and details;
- enriched grounds;
- decor;
- race appearance (race editor, chibi characters, groups).

**In design (phase B):** adventurers with their own personality and habits. Each has wishes for crafting, social play, combat, quests and exploration. They speak in real short sentences, have thoughts and emotes, remember the people they have met, and voice what is missing from the game, which can push them to log off.

**Scale:** the simulation will eventually have to handle thousands of adventurers on screen.

**Open:**
- how buildings will be drawn;
- how final assets will be produced;
- how players import their own assets.

## Brand Commitments

These are the user's explicit visual commitments.

- **World:** painted 2D seen from above. Earthy, desaturated palette, fine outlines, soft shadows. The tone is adult and sober.
- **Rejected look:** colourful, rounded "tycoon" visuals.
- **Characters:** smooth chibis without arms.
- **Item icons:** 16 px pixel art.
- **Interface references:**
  - Tiny Glade, for the interface and the bubbles;
  - WareTrack, for its uncluttered dashboard;
  - Northgard, for the map edge: fade to black with cold mist.
- **Rejected interface styles:**
  - classic comic bubbles;
  - parchment;
  - fantasy ornament;
  - anything "cheap".
- **Wanted:** clean, modern and simple.

## Evidence on Hand

- Specs in `docs/specs/`: vision, world, races, roadmap.
- ADRs in `docs/adr/`.
- Mockups in `docs/maquettes/`.
- No real testimonials, figures or players yet. Never invent any.

## Product Principles

- Management first, with the power of an editor.
- The player watches and understands; they do not intervene.
- Every adventurer is an individual with a story worth following.
- What adventurers think is feedback on the player's design.
- Readability first, even with hundreds of characters on screen.
