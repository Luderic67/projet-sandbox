class_name DetailMath
extends RefCounted
## Encoding of a detail byte (ADR-0013): density 0..127 in the 7 high bits, distribution in the low bit
## (0 natural, 1 regular).


static func encode(density: int, regular: bool) -> int:
	return (clampi(density, 0, 127) << 1) | int(regular)


static func density(byte: int) -> int:
	return byte >> 1


static func regular(byte: int) -> bool:
	return (byte & 1) == 1


## Byte of slot s (0..7) at texel p (y × 256 + x) in a layer chunk's 256 × 512 details image (ADR-0014 §4).
static func index(p: int, s: int) -> int:
	return p * 4 + (s & 3) + (s >> 2) * 262144
