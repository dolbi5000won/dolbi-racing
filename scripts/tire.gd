class_name Tire
extends RefCounted


## F_lat = -mu * N * clamp(alpha / alpha0, -1, 1)
static func lateral_force(mu: float, load_n: float, slip: float, slip_limit: float) -> float:
	return -mu * load_n * clampf(slip / slip_limit, -1.0, 1.0)
