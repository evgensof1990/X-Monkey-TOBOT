extends AnimatableBody3D
## Один вагон: знает свою скорость, чтобы всё, что на нём стоит, ехало вместе с ним.
var train: Train
var vel := Vector3.ZERO
var placed := false
func carry_velocity() -> Vector3:
	return vel
