extends RefCounted

# Sweep elliptical sections along Y. Each section contains height, lateral
# and fore-aft radii, then optional fore-aft and lateral centre offsets.
# A seam under the left arm keeps both sides of the jersey uninterrupted.
static func loft(parent: Node3D, rows: Array, material: Material, segments := 20, cloth := 0.0, power := 1.0) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride := segments+1
	for j in rows.size():
		var row: Array = rows[j]
		var t: float = (row[0]-rows[0][0])/(rows[-1][0]-rows[0][0])
		for i in stride:
			var u := float(i)/segments
			var a := TAU*(u-0.25)
			var x := sin(a)
			var z := cos(a)
			# Uneven folds run across the fabric, closer near cuffs and seams.
			var fold := cloth*sin(PI*t)*(sin(5*a+8*t)+0.6*sin(9*a-5*t)+sin(3*a+29*t))
			var dy := cloth*1.5*sin(2*a+t*6)*sin(PI*t)
			vertices.append(Vector3(
				(row[1]+fold)*signf(x)*pow(absf(x),power)+(row[4] if row.size()>4 else 0),
				row[0]+dy,
				(row[2]+fold)*signf(z)*pow(absf(z),power)+(row[3] if row.size()>3 else 0)))
			uv.append(Vector2(u,1-t))
			if j>0 and i>0:
				var k := j*stride+i
				indices.append_array([k-stride-1,k-1,k,k-stride-1,k,k-stride])
	for j in rows.size():
		for i in stride:
			var across := vertices[j*stride+(i+1)%segments]-vertices[j*stride+(i+segments-1)%segments]
			var along := vertices[mini(j+1,rows.size()-1)*stride+i]-vertices[maxi(j-1,0)*stride+i]
			normals.append(across.cross(along).normalized())
	return surface(parent,vertices,normals,uv,indices,material)

static func surface(parent: Node3D, points: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array, indices: PackedInt32Array, material: Material) -> MeshInstance3D:
	var channels := []
	channels.resize(Mesh.ARRAY_MAX)
	channels[Mesh.ARRAY_VERTEX] = points
	channels[Mesh.ARRAY_NORMAL] = normals
	if uv.size(): channels[Mesh.ARRAY_TEX_UV] = uv
	channels[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channels)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	return part

# Shaped side plates, visor cut-outs and vents in the YZ plane.
static func panel(parent: Node3D, side: float, outline: Array, mat: Material):
	var path := PackedVector2Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for p in outline:
		path.append(Vector2(p[1],p[0]))
		points.append(Vector3(side*p[2],p[1],p[0]))
		normals.append(Vector3.RIGHT*side)
	var triangles := Geometry2D.triangulate_polygon(path)
	if side>0: triangles.reverse()
	return surface(parent,points,normals,path,triangles,mat)

# A shallow cylindrical lens, recessed on both sides. Pinch the lower
# edge above the nose, leaving the full field of view across the brow.
static func goggles(parent: Node3D, mat: Material, border: bool):
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in 31:
		var u := (i-15)/15.0
		var a := u*(1.23 if border else 1.10)
		for j in 5:
			var v := j/4.0
			var edge := 0.012*pow(absf(u),6)
			var t := 0.022*maxf(0,1.0-absf(u)*4.5)
			var y := lerpf(-0.052+t+edge,0.05-edge,v)
			var r := (0.141 if border else 0.146)+sin(PI*v)*0.004
			points.append(Vector3(sin(a)*r,y*(1.0 if border else 0.79),-0.036-cos(a)*r))
			normals.append(Vector3(sin(a),0.45*(v-0.5),-cos(a)).normalized())
			if j and i:
				var k := 5*i+j
				indices.append_array([k-6,k-1,k,k-6,k,k-5])
	surface(parent,points,normals,[],indices,mat)

# Combine static siblings once per material so bolts, spokes, vents and
# fingers don't each need their own draw call. Only call on rigid groups.
static func batch(parent: Node3D):
	var groups := {}
	for part in parent.get_children():
		if part is MeshInstance3D and part.get_child_count()==0:
			var mat: Material = part.material_override
			if not groups.has(mat): groups[mat] = []
			groups[mat].append(part)
	for mat in groups:
		if groups[mat].size()<3: continue
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in groups[mat]:
			builder.append_from(part.mesh,0,part.transform)
			part.free()
		var joined := MeshInstance3D.new()
		joined.mesh = builder.commit()
		joined.material_override = mat
		parent.add_child(joined)
