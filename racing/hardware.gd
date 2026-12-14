extends RefCounted

# Array repeated parts in a single draw call. Used for cutouts, nipples,
# cassette teeth and the patterned tyre sidewall.
static func radial(parent: Node3D, material: Material, count: int, at: Vector3, size: Vector3, tilt := 0.0, phase := 0.0):
	var part := BoxMesh.new()
	part.size = size
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = part
	batch.instance_count = count
	for j in count:
		var axes := Basis(Vector3.RIGHT,TAU*j/count+phase)
		batch.set_instance_transform(j,Transform3D(axes*Basis(Vector3.RIGHT,tilt),axes*at))
	var group := MultiMeshInstance3D.new()
	group.multimesh = batch
	group.material_override = material
	parent.add_child(group)

static func wheel(b, hub: Node3D, rear: bool):
	var radius: float = b.radius
	for side in [-1,1]:
		radial(hub,b.alloy,16,Vector3(side*0.007,radius-0.081,0),Vector3(0.004,0.013,0.004))
		for i in 4:
			radial(hub,b.decal,3,Vector3(side*0.031,radius-0.033,0),Vector3(0.002,0.014,0.008),0.39,0.18+0.04*i)
		for i in 2:
			radial(hub,b.trim,3,Vector3(side*0.012,radius-0.071,0),Vector3(0.003,0.012,0.045),0.19,i*0.2+1.07)
	# Slotted rotor, floating carrier, axle end caps.
	radial(hub,b.rubber,30,Vector3(-0.055,0.086,0),Vector3(0.017,0.007,0.004),0.52)
	radial(hub,b.fabric,6,Vector3(-0.056,0.061,0),Vector3(0.008,0.054,0.01),0.46)
	radial(hub,b.alloy,6,Vector3(-0.062,0.03,0),Vector3(0.005,0.006,0.006))
	if rear:
		for i in 9:
			var x := 0.022+i*0.0052
			var r := 0.102-0.0082*i
			b.ring(hub,x,r,0.008,b.alloy if i%3==0 else b.fabric)
			radial(hub,b.fabric,6,Vector3(x,r*0.56,0),Vector3(0.004,r*0.81,0.009),0.26)
			if i%2==0:
				radial(hub,b.alloy,48-i*4,Vector3(x,r,0),Vector3(0.003,0.007,0.005))

# Solid ink paths on the plate, kept independent of installed fonts.
static func ink(plate: Node3D, path: PackedVector2Array, offset: float, mat: Material):
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for p in path:
		points.append(Vector3(-0.00065*(offset+p.x-113-(p.y-98)*0.17),0.00063*(98-p.y),-0.004))
		normals.append(Vector3.FORWARD)
	var triangles := Geometry2D.triangulate_polygon(path)
	preload("shape.gd").surface(plate,points,normals,path,triangles,mat)

static func race_plate(b, bars: Vector3):
	var plate := Node3D.new()
	b.bars_pivot.add_child(plate)
	plate.position = bars+Vector3(0,-0.062,-0.058)
	plate.rotation.x = 0.21
	b.box(plate,Vector3.ZERO,Vector3(0.215,0.165,0.005),b.piping)
	b.box(plate,Vector3(0,0.074,-0.003),Vector3(0.215,0.021,0.002),b.jersey)
	b.box(plate,Vector3(0,-0.078,-0.003),Vector3(0.215,0.009,0.002),b.webbing)
	for s in [-1,1]:
		b.tube(plate,Vector3(s*0.088,0.066,-0.006),Vector3(s*0.088,0.073,0.064),0.004,b.rubber)
		b.tube(plate,Vector3(s*0.088,0.066,-0.006),Vector3(s*0.088,0.068,-0.007),0.006,b.alloy)
	if b.rider_id==0:
		ink(plate,[Vector2(0,33),Vector2(35,0),Vector2(84,0),Vector2(84,196),Vector2(32,196),Vector2(32,51),Vector2(0,70)],0,b.webbing)
		ink(plate,[Vector2(0,0),Vector2(123,0),Vector2(123,45),Vector2(57,196),Vector2(1,196),Vector2(71,44),Vector2(0,44)],102,b.webbing)
	else:
		ink(plate,[Vector2(0,0),Vector2(106,0),Vector2(106,101),Vector2(46,134),Vector2(46,154),Vector2(106,154),Vector2(106,196),Vector2(0,196),Vector2(0,110),Vector2(60,76),Vector2(60,42),Vector2(0,42)],0,b.webbing)
		ink(plate,[Vector2(0,0),Vector2(46,0),Vector2(46,104),Vector2(64,104),Vector2(64,0),Vector2(107,0),Vector2(107,196),Vector2(64,196),Vector2(64,145),Vector2(0,145)],125,b.webbing)

# Vector sidewall lettering follows the tyre arc. Both faces are part of
# the spinning wheel mesh, so the lettering can't billboard or slide.
static func side_print(b, hub: Node3D):
	var outlines := [
		[0,0, 8,0, 8,2, 3,2, 3,4, 7,4, 7,6, 3,6, 3,10, 0,10],
		[10,0, 19,0, 19,10, 10,10, 10,5, 13,5, 13,8, 16,8, 16,2, 13,2, 13,4.8, 10,4.8],
		[21,0, 29,0, 30,1, 30,5, 28,6, 31,10, 27,10, 24,6, 24,10, 21,10, 21,4, 27,4, 27,2, 21,2],
		[33,0, 42,0, 42,2, 36,2, 36,8, 39,8, 39,6, 37,6, 37,4, 42,4, 42,10, 33,10],
		[44,0, 52,0, 52,2, 47,2, 47,4, 51,4, 51,6, 47,6, 47,8, 52,8, 52,10, 44,10]]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	for side in [-1,1]:
		for turn in [0.53,0.53+PI]:
			for glyph in outlines:
				var path := PackedVector2Array()
				var base := points.size()
				for k in range(0,glyph.size(),2):
					var y: float = glyph[k+1]
					var x: float = glyph[k]+(5-y)*0.19
					path.append(Vector2(x,y))
					var angle: float = turn-side*(x-26)*0.0072
					var r: float = b.radius-0.033+(5-y)*0.0022
					points.append(Vector3(0.0317*side,r*cos(angle),r*sin(angle)))
					normals.append(Vector3.RIGHT*side)
				var indices := Geometry2D.triangulate_polygon(path)
				if side<0: indices.reverse()
				for i in indices: triangles.append(i+base)
	preload("shape.gd").surface(hub,points,normals,[],triangles,b.decal)

static func valve(b,hub: Node3D):
	var reach: float = b.radius-0.075
	var out := Vector3(0,-0.48,0.877).normalized()
	b.tube(hub,out*reach,out*(reach-0.031),0.0036,b.alloy)
	b.tube(hub,out*(reach-0.024),out*(reach-0.036),0.0048,b.decal)
	b.tube(hub,out*reach,out*(reach-0.009),0.007,b.rubber)

static func fork_arch(b):
	# Attached to the lowers, with room above the centre tread even as
	# the fork compresses. The bridge turns with the front wheel.
	var pivot: Node3D = b.wheels[0]
	var last := Vector3.ZERO
	for i in 13:
		var a := PI*i/12
		var point := Vector3(0.064*cos(a),b.radius-0.032+0.068*sin(a),0.126)
		if i: b.tube(pivot,last,point,0.014,b.rubber)
		last = point
	for side in [-1,1]:
		var shoulder := Vector3(0.064*side,b.radius-0.032,0.126)
		b.tube(pivot,shoulder,Vector3(0.064*side,b.radius-0.095,0.093),0.014,b.rubber)
		b.tube(pivot,shoulder,shoulder+Vector3.RIGHT*side*0.017,0.006,b.alloy)
	preload("shape.gd").batch(pivot)

# The two chain runs are already articulated between the chainring and
# rear mechanism. Attach the outer plates in each run's local coordinates.
static func chain(b):
	for i in 2:
		var group := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(0.011,0.033,0.007)
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = plate
		batch.instance_count = 21
		for j in 21:
			batch.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(0,(j+0.5)/21-0.5,0)))
		group.multimesh = batch
		group.material_override = b.alloy
		b.links[i][0].add_child(group)
