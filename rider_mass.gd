extends RefCounted

# Relative centre of mass in metres, in the frame's right/up/back axes.
# The springs represent arms and legs, with travel limited by reach.
const MASS := 72.0
const BIKE := 15.0
const SHARE := MASS/(MASS+BIKE)
var offset := Vector3.ZERO
var velocity := Vector3.ZERO
var acceleration := Vector3.ZERO

func step(dt: float, stance: Vector3, frame_accel: Vector3) -> Vector3:
	var target := stance*Vector3(0.14,0.21,0.19)
	var force := (target-offset)*Vector3(480,340,400)-velocity*Vector3(38,30,34)
	# Work in the accelerating frame. Limit impulses from bottoming out.
	acceleration = force-frame_accel.limit_length(48)
	velocity += acceleration*dt
	offset += velocity*dt
	var limit := Vector3(0.18,0.28,0.23)
	for axis in 3:
		if absf(offset[axis])>limit[axis]:
			offset[axis] = signf(offset[axis])*limit[axis]
			velocity[axis] = 0
	# Opposite reaction carried through pedals and bars. The suspension
	# already supports the static weight of both rider and bike.
	return -SHARE*acceleration
