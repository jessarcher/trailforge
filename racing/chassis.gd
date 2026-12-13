extends RefCounted

const Shape = preload("shape.gd")

# Frame points are expressed relative to the axle line, in metres. The
# fixed ends travel with the sprung frame. Moving ends follow the rear hub.
static func beam(b, a: Vector3, end: Vector3, width: float, depth: float, mat: Material, arch := 0.0):
	var tube := Shape.loft(b.frame,[
		[-0.50,width,depth],[-0.43,width,depth*0.99,arch*0.23],
		[-0.19,width*0.92,depth*0.88,arch*0.85],[0.06,width*0.89,depth*0.85,arch],
		[0.32,width*0.94,depth,arch*0.67],[0.47,width*1.04,depth*1.16],
		[0.5,width*1.04,depth*1.16]],mat,24,0,0.72)
	b.connect_points(tube,a,end)

static func pivot(b, at: Vector3, width: float):
	b.tube(b.frame,at-Vector3.RIGHT*width,at+Vector3.RIGHT*width,0.024,b.paint)
	for side in [-1,1]:
		var offset: Vector3 = Vector3.RIGHT*side
		b.tube(b.frame,at+offset*width,at+offset*(width+0.004),0.016,b.webbing)
		b.tube(b.frame,at+offset*(width+0.004),at+offset*(width+0.006),0.009,b.alloy)

static func label(b, index: int, bottom: Vector3, top: Vector3, edge: float):
	var axis := (top-bottom).normalized()
	for side in [-1,1]:
		var text := Label3D.new()
		text.text = ["S I S K I U","M A R L I N","V 1 0","T R I D","MINI","S T E R E O"][index]
		text.font_size = 58
		text.outline_size = 0
		text.pixel_size = 0.00085 if index==2 else 0.00069
		text.shaded = true
		text.double_sided = false
		var normal: Vector3 = Vector3.RIGHT*side
		var right: Vector3 = axis*side
		text.transform = Transform3D(Basis(right,normal.cross(right),normal),bottom.lerp(top,0.59)+normal*edge)
		b.frame.add_child(text)
		b.model_labels.append(text)

static func build(b, index: int, bb: Vector3, stem: Vector3, head: Vector3, collar: Vector3):
	var rail: Material = b.trim if index==0 else b.paint
	var widths := [0.036,0.027,0.039,0.027,0.023,0.059]
	var width: float = widths[index]
	var down := bb
	if index in [0,2]:
		down = bb+Vector3(0,0.018,-0.115)
		beam(b,bb,down,width,0.035,b.paint)
	beam(b,down,stem,width,[0.038,0.031,0.044,0.029,0.027,0.066][index],b.paint,-0.005)
	label(b,index,down,stem,width*1.04)
	var post := bb
	if index==2:
		# Low V10 shock tunnel, short seat mast and fork brace.
		var elbow := collar+Vector3(0,0,-0.18)
		post = collar+Vector3(0,-0.081,-0.038)
		beam(b,collar,elbow,0.03,0.022,rail)
		beam(b,elbow,head,0.028,0.024,rail)
		beam(b,post,elbow+Vector3.DOWN*0.032,0.024,0.019,rail)
		beam(b,elbow,down.lerp(stem,0.33),0.032,0.022,rail)
	else:
		beam(b,collar,head,0.021 if index!=5 else 0.032,0.018 if index!=5 else 0.029,rail,-0.004)
	beam(b,post,collar,0.023,0.023,rail)
	var main := bb+Vector3(0,0.055,0.03) if b.spec.shock>0 else bb
	var seat_stay := collar
	if index==0: seat_stay = collar+Vector3(0,-0.072,0.0)
	if index==2:
		main = bb+Vector3(0,0.04,0.034)
		seat_stay = collar+Vector3(0,-0.127,0.042)
		beam(b,post,seat_stay,0.027,0.02,b.fabric)
	if b.spec.shock>0:
		beam(b,bb,main,0.024,0.024,b.paint)
		pivot(b,main,0.064)
		pivot(b,seat_stay,0.051)
	for s in [-1,1]:
		var offset: Vector3 = Vector3.RIGHT*0.065*s
		b.link(1,main+offset,offset,0.017 if index!=1 else 0.013,b.rubber if index==2 else b.paint)
		b.link(1,seat_stay+offset*0.60,offset,0.011 if index==1 else 0.015,rail)
	if b.spec.shock==0: return
	var mount := down.lerp(stem,0.69)
	var eye := seat_stay
	if index==2:
		mount = down.lerp(stem,0.25)
		eye = seat_stay
	if index in [3,5]:
		mount = bb+Vector3(0,0.035 if index==3 else 0.062,-0.048)
		eye = Vector3(0,collar.y-0.028,mount.z-0.017)
		beam(b,bb,mount,0.026,0.025,b.paint)
		beam(b,collar,eye,0.025,0.022,b.fabric)
		pivot(b,eye,0.033)
	if index==0:
		mount += Vector3(0,0.028,0.041)
		beam(b,down.lerp(stem,0.62),mount,0.02,0.024,b.webbing)
	pivot(b,mount,0.037)
	# Travel at the shock eye is a fraction of rear wheel travel.
	var offset: Vector3 = eye-Vector3.BACK*b.half_base
	b.shock_start = b.links.size()
	b.link(1,mount,offset,0.012,b.alloy)
	b.link(1,mount,offset,0.025,b.webbing,0.09,0.61)
	b.link(1,mount,offset,0.028,b.fabric,0.15,0.22)
	b.link(1,mount,offset,0.027,b.rubber,0.48,0.68)
	if index==2:
		for i in 9:
			b.link(1,mount,offset,0.035,b.fabric,0.16+i*0.075,0.192+i*0.075)
