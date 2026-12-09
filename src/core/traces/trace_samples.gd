class_name TraceSamples
extends RefCounted
## A trace sampled along its length (TraceGeometry.sample).

var pos := PackedVector2Array()
var width := PackedFloat32Array()
## Unit normal (left of the direction of travel).
var normal := PackedVector2Array()
## Distance from the first point, along the trace.
var length_at := PackedFloat32Array()
## Index of the segment (between points i and i+1) each sample belongs to.
var segment := PackedInt32Array()
