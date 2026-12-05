class_name CharacterModel
extends RefCounted
## The body every character shares (ADR-0016 §1, docs/maquettes/races-editeur.html): units, foot at (0, 0), y down.

enum Dir { FACE, DOS, PROFIL, PROFIL_G }
enum Anim { REPOS, MARCHE, COURSE, INTERACTION }

const HEAD_R := 6.1
const HEAD_Y := -16.2
const LEG_H := 3.4
const LEG_W := 3.0
const BODY_W := 9.2
const BODY_W_PROFIL := 7.4
const BODY_H := 7.2
const BODY_TOP := -10.4
## Height of the mark above the top of the skull.
const ANCHOR_MARGIN := 2.0
