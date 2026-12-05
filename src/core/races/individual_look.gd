class_name IndividualLook
extends RefCounted
## What an individual drew within its race (RaceRoller.look).

var peau := Color.WHITE
var cheveux := Color.WHITE
var tenue := Color.WHITE
var variants := {} # part id -> variant id
var size := 1.0
var phase := 0.0 # 0..1, offset in the animations
var blink_period := 4.0 # seconds
