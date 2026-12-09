class_name TraceDrag
extends RefCounted
## What a drag on a trace moves (ADR-0020 §3).

const POINT := 0
## The outgoing curvature handle; the incoming one follows, mirrored.
const HANDLE_OUT := 1
const HANDLE_IN := 2
## The width handle: the width becomes twice the distance from the point.
const WIDTH := 3
