extends Node3D
# First-person extension of the kit's inspector. A single shared camera, +Z south.
const STEP := 0.2
const N := 200
# Original comparison domain remains fixed to preserve all cell addresses.
const SIZE := 40.0
const EDGE := Vector2(-117.4,-143.4)
const LIMIT := Vector2(103.6,77.6)
const EXT_N := 1105
const SPAN := 221.
const MAP_FOCUS := Vector2(-6.9,-32.9)
var ext_y:PackedFloat32Array
var traverse:Image
var atlas_rgb:ImageTexture
var atlas_thermal:ImageTexture
const EYE := 1.62
const RADIUS := 1.8
var labels := ["Crossing", "Lawn"]
const TILE_HASH := "01eec48dfc300c53bcb5589cdbef1359a9be3bf7ae31b39db19f9878d70305d5"
var magnified:=false
var camera := Camera3D.new()
var ground := ShaderMaterial.new()
var points := ShaderMaterial.new()
var context := MultiMeshInstance3D.new()
var extension := MultiMeshInstance3D.new()
var elevation := PackedFloat32Array()
var mask: Image
var valid: Image
var signal_image: Image
var visible_image: Image
var meta: Dictionary
var folder := ProjectSettings.globalize_path("res://../tile/").simplify_path()
var navigator:=preload("res://guide.gd").new()
var hud := preload("res://hud.gd").new()
var sites: Array[Vector2]=[]
var walking := true
var thermal := false
var loaded := false
var saved_walk: Transform3D
var low := false
var visits := [false,false]
var prediction := -1
var toast := ""
var life := 0.0
var blocked := 0.0
var args := OS.get_cmdline_user_args()

func _ready() -> void:
	if args.has("--missing-test"): folder = folder.path_join("absent")
	if not load_tile():
		for orphan in [camera,context,extension,surround,hud,tops]:
			if not orphan.is_inside_tree():orphan.free()
		var error := Label.new()
		error.text = "BTU  /  TILE UNAVAILABLE\nRestore the matching tile folder beside inspect. No fallback loaded."
		error.position = Vector2(30,40)
		error.add_theme_color_override("font_color",Color.BLACK)
		error.add_theme_font_size_override("font_size",22)
		add_child(error)
		if args.has("--missing-test"):
			print("PASS: missing dataset blocked")
			get_tree().quit()
		else: push_error("Real pilot tile missing or mismatched")
		return
	add_child(camera)
	camera.current = true
	camera.fov = 70
	camera.near = 0.05
	camera.far = 270.0
	hud.game = self
	add_child(hud)
	loaded = true
	reset()
	print("BTU UAV | Pilot08 221 m Campus | RGB + visual-only overview | ",meta.points+meta.outlying_points," context returns")
	if args.has("--verify") or args.has("--render-check"):
		var suite:=preload("res://verify.gd").new()
		await suite.run(self)

func load_tile() -> bool:
	var path := folder.path_join("tile.json")
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=TILE_HASH:return false
	var m = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not m is Dictionary or m.get("source")!="BTU UAV" or m.get("mode")!="visual-only" or m.get("grid")!=N or m.get("span")!=SIZE: return false
	if m.get("revision")!="Pilot08":return false
	meta = m
	for name in meta.sha256:
		var f := folder.path_join(name)
		if not FileAccess.file_exists(f) or FileAccess.get_sha256(f)!=meta.sha256.get(name,""):return false
	ext_y=FileAccess.get_file_as_bytes(folder.path_join("terrain_ext.bin")).to_float32_array()
	traverse=Image.load_from_file(folder.path_join("traverse.png"))
	if ext_y.size()!=EXT_N*EXT_N or not traverse or traverse.get_size()!=Vector2i(EXT_N,EXT_N):return false
	atlas_rgb=make_mip("atlas_rgb.png")
	atlas_thermal=ImageTexture.create_from_image(Image.load_from_file(folder.path_join("atlas_heat.png")))
	elevation=FileAccess.get_file_as_bytes(folder.path_join("ground.bin")).to_float32_array()
	if elevation.size()!=N*N:return false
	mask=Image.load_from_file(folder.path_join("walk.png"))
	valid=Image.load_from_file(folder.path_join("valid.png"))
	visible_image=Image.load_from_file(folder.path_join("visible.png"))
	signal_image=Image.load_from_file(folder.path_join("signal.png"))
	if not mask or not valid or not visible_image or not signal_image:return false
	if mask.get_size()!=Vector2i(N,N) or valid.get_size()!=mask.get_size() or signal_image.get_size()!=mask.get_size():return false
	for p in meta.sites:
		var v:=Vector2(p[0],p[1])
		if not allowed(v) or not supported(v):return false
		sites.append(v)
	if sites.size()!=2 or not allowed(Vector2(meta.start[0],meta.start[1])):return false
	visible_image.generate_mipmaps()
	ground.shader=preload("res://tile.gdshader")
	rgb_tex=ImageTexture.create_from_image(visible_image)
	ir_tex=ImageTexture.create_from_image(signal_image)
	ground.set_shader_parameter("rgb",rgb_tex)
	ground.set_shader_parameter("signal_map",ir_tex)
	build_ground()
	setup_environment()
	build_cloud()
	build_surround()
	build_tops()
	load_survey_textures()
	build_fibres()
	return true

func build_ground() -> void:
	var verts:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for r in range(N+1):
		for c in range(N+1):
			var p:=Vector2(c,r)*STEP
			verts.append(Vector3(p.x,ground_height(p),p.y))
			uv.append(p/SIZE)
			if c<N and r<N:
				var k:=r*(N+1)+c
				indices.append_array(PackedInt32Array([k,k+1,k+N+1,k+1,k+N+2,k+N+1]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=ground
	add_child(node)

func build_cloud() -> void:
	var data:=FileAccess.get_file_as_bytes(folder.path_join("context.bin")).to_float32_array()
	var splats:=MultiMesh.new()
	splats.transform_format=MultiMesh.TRANSFORM_3D
	splats.use_colors=true
	splats.use_custom_data=true
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	splats.mesh=quad
	splats.instance_count=int(meta.points)
	var buf:=PackedFloat32Array()
	buf.resize(splats.instance_count*20)
	for i in range(splats.instance_count):
		var k:=i*10
		var j:=i*20
		buf[j]=1.0
		buf[j+5]=1.0
		buf[j+10]=1.0
		buf[j+3]=data[k]
		buf[j+7]=data[k+1]
		buf[j+11]=data[k+2]
		buf[j+12]=data[k+3]
		buf[j+13]=data[k+4]
		buf[j+14]=data[k+5]
		buf[j+15]=1.0
		buf[j+16]=data[k+6]
		buf[j+17]=data[k+7]
		buf[j+18]=data[k+8]
		buf[j+19]=data[k+9]
	splats.buffer=buf
	splats.custom_aabb=AABB(Vector3(-54,-4,-62),Vector3(144,70,148))
	points.shader=preload("res://context.gdshader")
	context.multimesh=splats
	context.material_override=points
	add_child(context)
	# The supplemental cloud is a direct, measured instance buffer in this local frame.
	var extra:=MultiMesh.new()
	extra.transform_format=MultiMesh.TRANSFORM_3D
	extra.use_colors=true
	extra.use_custom_data=true
	extra.mesh=quad
	extra.instance_count=int(meta.outlying_points)
	extra.buffer=FileAccess.get_file_as_bytes(folder.path_join("survey07.bin")).to_float32_array()
	extra.custom_aabb=AABB(Vector3(-129,-5,-155),Vector3(244,45,244))
	extension.multimesh=extra
	extension.material_override=points
	context.add_child(extension)

func ground_height(p: Vector2) -> float:
	if inside(p):return core_height(p)
	var q:Vector2=((p-EDGE)/STEP-Vector2(.5,.5)).clamp(Vector2.ZERO,Vector2.ONE*(EXT_N-1))
	var i:=floori(q.x)
	var j:=floori(q.y)
	var a:=j*EXT_N
	var b:=mini(j+1,EXT_N-1)*EXT_N
	var k:=mini(i+1,EXT_N-1)
	var sampled:=lerpf(lerpf(ext_y[a+i],ext_y[a+k],q.x-i),lerpf(ext_y[b+i],ext_y[b+k],q.x-i),q.y-j)
	var edge:=p.clamp(Vector2.ZERO,Vector2.ONE*SIZE)
	return lerpf(core_height(edge),sampled,smoothstep(0.,.32,p.distance_to(edge)))

func core_height(p: Vector2) -> float:
	var x:=clampf(p.x/STEP-0.5,0.0,N-1.0)
	var z:=clampf(p.y/STEP-0.5,0.0,N-1.0)
	var i:=floori(x)
	var j:=floori(z)
	var a:=j*N
	var b:=mini(j+1,N-1)*N
	var k:=mini(i+1,N-1)
	return lerpf(lerpf(elevation[a+i],elevation[a+k],x-i),lerpf(elevation[b+i],elevation[b+k],x-i),z-j)

func inside(p: Vector2) -> bool:
	return p.x>=0 and p.x<SIZE and p.y>=0 and p.y<SIZE

func in_world(p:Vector2) -> bool:
	return p.x>=EDGE.x and p.x<LIMIT.x and p.y>=EDGE.y and p.y<LIMIT.y

func allowed(p: Vector2) -> bool:
	if inside(p):return mask.get_pixelv(Vector2i((p/STEP).floor())).r>.5
	if not in_world(p):return false
	var ij:=Vector2i(((p-EDGE)/STEP).floor()).clamp(Vector2i.ZERO,Vector2i(EXT_N-1,EXT_N-1))
	return traverse.get_pixelv(ij).r>.5

func supported(p: Vector2) -> bool:
	return inside(p) and valid.get_pixelv(Vector2i((p/STEP).floor())).r>0.5

func place(p: Vector2) -> void:
	camera.position=Vector3(p.x,ground_height(p)+EYE,p.y)

func location() -> Vector2:
	if overhead:return Vector2(on_foot.origin.x,on_foot.origin.z)
	var v:=camera.position if walking else saved_walk.origin
	return Vector2(v.x,v.z)

func advance(offset: Vector2) -> void:
	if overhead or not walking or offset.is_zero_approx():return
	var p:=location()
	var steps:=maxi(1,ceili(offset.length()/0.08))
	var inc:=offset/steps
	for step in range(steps):
		var old:=p
		if allowed(p+Vector2(inc.x,0)): p.x+=inc.x
		if allowed(p+Vector2(0,inc.y)): p.y+=inc.y
		if p==old:
			blocked=0.8
			break
	place(p)

func show_view(on: bool) -> void:
	thermal=on
	ground.set_shader_parameter("thermal",on)
	points.set_shader_parameter("thermal",on)
	surfaces.set_shader_parameter("thermal",on)
	upper.set_shader_parameter("thermal",on)
	refresh_daylight()

func switch_camera(enable: bool) -> void:
	if overhead:set_overhead(false)
	if walking==enable:return
	if walking:
		saved_walk=camera.transform
		resume_mouse=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	walking=enable
	surround.visible=walking
	env.background_mode=Environment.BG_SKY if walking else Environment.BG_COLOR
	ground.set_shader_parameter("detailed",walking and not low)
	context.visible=walking and not low
	refresh_daylight()
	if walking:
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		camera.transform=saved_walk
		if resume_mouse:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.rotation=Vector3(-PI/2,0,0)
		map_scope(false)

func map_scope(close:bool) -> void:
	var focus:=Vector2(20,20) if close else MAP_FOCUS
	camera.position=Vector3(focus.x,65,focus.y)
	camera.size=51.2 if close else 282.88

func set_lens(enabled:bool) -> void:
	magnified=enabled
	camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(35.))/2.5)) if enabled else 70.

func reset() -> void:
	navigator.clear()
	if overhead:set_overhead(false)
	set_lens(false)
	picking=false
	chosen.clear()
	labels=["Crossing","Lawn"]
	sites.clear()
	for pair in meta.sites:sites.append(Vector2(pair[0],pair[1]))
	switch_camera(true)
	show_view(false)
	visits=[false,false]
	prediction=-1
	life=0
	blocked=0
	place(Vector2(meta.start[0],meta.start[1]))
	camera.basis=Basis.from_euler(Vector3(-0.14,-0.415,0))
	minimal=false
	found_gap=false
	revealed=false
	scan=0
	logged=[Color.TRANSPARENT,Color.TRANSPARENT]
	route=PackedVector2Array([location()])

func hint(msg: String) -> void:
	toast=msg
	life=2.3

func nearest() -> int:
	return 0 if location().distance_to(sites[0])<location().distance_to(sites[1]) else 1

func inspect() -> void:
	var i:=nearest()
	if not walking:hint("P   Return to eye level first")
	elif thermal and not inside(location()):hint("No thermal data here   /   P   Locate the mission")
	elif location().distance_to(sites[i])>RADIUS:hint("Move within 1.8 m of a marker")
	elif visits[i]:hint("Already logged  /  "+labels[i])
	elif not supported(sites[i]):hint("No supported colour here")
	elif not thermal:hint("T   Switch to the overview to record a colour")
	else:
		visits[i]=true
		logged[i]=signal_image.get_pixelv(Vector2i((sites[i]/STEP).floor()))
		hint("Colour logged  /  "+labels[i])

var book := false
var minimal := false
var revealed := false
var found_gap := false
var resume_mouse := false
var scan := 0.0
var route:=PackedVector2Array()
var logged: Array[Color]=[Color.TRANSPARENT,Color.TRANSPARENT]
var rgb_tex: ImageTexture
var ir_tex: ImageTexture

func compare(a:Color,b:Color) -> int:
	# A visual task only. Do not recover, rank or estimate physical readings.
	if a.a==0.0 or b.a==0.0:return -2
	if is_equal_approx(a.get_luminance(),b.get_luminance()):return -1
	return 0 if a.get_luminance()>b.get_luminance() else 1

func comparison() -> String:
	var brighter:=compare(logged[0],logged[1])
	if brighter==-2:return "Collect both colours"
	if brighter==-1:return "Equal display brightness"
	return labels[brighter]+" looks brighter"

func toggle_notes() -> void:
	book=not book
	if book:
		if walking:resume_mouse=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif walking and resume_mouse:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func map_position() -> Vector2:
	var pos:=camera.project_ray_origin(get_viewport().get_mouse_position())
	return Vector2(pos.x,pos.z)

func check_gap(pos:Vector2) -> void:
	if found_gap:hint("Mask already found   /   N   Choose a new pair")
	elif not visits.has(false):
		if not thermal:hint("T   Switch to the overview first")
		elif not inside(pos):hint("Select a grey gap in the 40 m mission square")
		elif supported(pos):hint("Colour available here. Find grey ground.")
		else:
			found_gap=true
			hint("Mask found. No signal can be interpreted here.")
	else:hint("P   Return to eye level to visit a site")

func key(k: Key) -> void:
	if overhead:
		match k:
			KEY_B:set_overhead(false)
			KEY_ESCAPE:
				set_overhead(false)
				Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
				resume_mouse=false
			KEY_LEFT,KEY_A:select_view(view_index-1)
			KEY_RIGHT,KEY_D:select_view(view_index+1)
			KEY_F:
				view_zoom=not view_zoom
				select_view(view_index)
			KEY_T:
				show_view(not thermal)
				revealed=true
				scan=.46 if not low else 0.
			KEY_P:switch_camera(false)
			KEY_H:minimal=not minimal
			KEY_R:reset()
		return
	if k==KEY_BACKSPACE and not book and not picking:
		if navigator.active():
			navigator.clear()
			hint("Route cleared")
		return
	if k==KEY_B:
		set_overhead(true)
		return
	if k==KEY_N and not book:
		begin_pair()
		return
	if picking and k!=KEY_R:
		if k==KEY_ESCAPE or k==KEY_P:begin_pair()
		elif k==KEY_E:choose_site(map_position())
		return
	if k==KEY_TAB:
		toggle_notes()
		return
	if k==KEY_ESCAPE:
		resume_mouse=false
		book=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		return
	if k==KEY_R:
		if book:toggle_notes()
		reset()
		return
	if book:return
	match k:
		KEY_P:switch_camera(not walking)
		KEY_T:
			show_view(not thermal)
			revealed=true
			scan=0.46 if not low else 0.0
			life=0.0
		KEY_E:
			if walking:inspect()
			else:check_gap(map_position())
		KEY_1,KEY_2:
			if not revealed and prediction==-1:
				prediction=0 if k==KEY_1 else 1
				hint("Prediction saved   /   "+labels[prediction])
			else:hint("R   Restart for a new prediction")
		KEY_F:
			if walking:set_lens(not magnified)
		KEY_V:
			if not walking or thermal or low:
				hint("Lighting is available in full-detail RGB walk")
				return
			set_light(not lit)
			hint("Illustrative daylight" if lit else "Lighting off   /   aerial colours")
		KEY_L:
			low=not low
			refresh_daylight()
			ground.set_shader_parameter("detailed",walking and not low)
			surfaces.set_shader_parameter("detailed",not low)
			context.visible=walking and not low
			hint("Low detail    /    point cloud off" if low else "Full LiDAR context")
		KEY_H:minimal=not minimal

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		resume_mouse=false

func _unhandled_input(event: InputEvent) -> void:
	if not loaded:return
	if event is InputEventKey and event.pressed and not event.echo:key(event.keycode)
	elif book or overhead:return
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		if not walking and not picking:navigator.select(self,map_position())
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if picking:choose_site(map_position())
		elif walking:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		else:check_gap(map_position())
	elif walking and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		look(-event.relative*0.0024)

func look(delta_angle: Vector2) -> void:
	var rot:=camera.rotation
	if magnified:delta_angle*=.4
	rot.y+=delta_angle.x
	rot.x=clampf(rot.x+delta_angle.y,-1.47,1.25)
	camera.rotation=rot

func axis(pos: Key,neg: Key) -> float:
	return float(Input.is_key_pressed(pos))-float(Input.is_key_pressed(neg))

func _process(delta: float) -> void:
	if not loaded:return
	life-=delta
	blocked-=delta
	scan=maxf(0,scan-delta)
	if walking and not overhead and not book and not args.has("--render-check") and not args.has("--verify"):
		var dt:=minf(delta,0.08)
		var rot:=Vector2(axis(KEY_LEFT,KEY_RIGHT),axis(KEY_UP,KEY_DOWN))*dt*1.6
		if rot!=Vector2.ZERO:look(rot)
		var move:=Vector2(axis(KEY_D,KEY_A),axis(KEY_S,KEY_W)).limit_length()
		var speed:=4.4 if Input.is_key_pressed(KEY_SHIFT) else 2.45
		advance(move.rotated(-camera.rotation.y)*speed*dt)
	if walking and not overhead and not book:navigator.tick(self,delta)
	if route.size()>0 and route[-1].distance_to(location())>0.38:
		route.append(location())
		if route.size()>600:route.remove_at(0)
	hud.queue_redraw()

var surround:=MeshInstance3D.new()
var surfaces:=ShaderMaterial.new()
var env:=Environment.new()

var daylight_sky:=ShaderMaterial.new()
func setup_environment() -> void:
	var sky:=Sky.new()
	daylight_sky.shader=preload("res://daylight.gdshader")
	sky.sky_material=daylight_sky
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.background_color=Color("10202e")
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)

func build_surround() -> void:
	var data:=FileAccess.get_file_as_bytes(folder.path_join("surfaces.bin")).to_float32_array()
	data.append_array(FileAccess.get_file_as_bytes(folder.path_join("margin_ext.bin")).to_float32_array())
	var verts:=PackedVector3Array()
	var cols:=PackedColorArray()
	var uv:=PackedVector2Array()
	for k in range(0,data.size(),8):
		verts.append(Vector3(data[k],data[k+1],data[k+2]))
		cols.append(Color(data[k+3],data[k+4],data[k+5]))
		uv.append(Vector2(data[k+6],data[k+7]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_COLOR]=cols
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var combined:=FileAccess.get_file_as_bytes(folder.path_join("indices.bin")).to_int32_array()
	combined.append_array(FileAccess.get_file_as_bytes(folder.path_join("margin_index.bin")).to_int32_array())
	arrays[Mesh.ARRAY_INDEX]=combined
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surfaces.shader=preload("res://margin.gdshader")
	surround.mesh=mesh
	surround.material_override=surfaces
	add_child(surround)

# Additional game markers are player choices, never new survey observations.
var picking:=false
var chosen:Array[Vector2]=[]

func centre(p:Vector2) -> Vector2:
	return ((p/STEP).floor()+Vector2(.5,.5))*STEP

func eligible(p:Vector2) -> bool:
	if not inside(p):return false
	var q:=centre(p)
	if chosen.size()==1 and q.distance_to(chosen[0])<5.0:return false
	for z in range(-11,12):
		for x in range(-11,12):
			if x*x+z*z>121:continue
			var a:=q+Vector2(x,z)*STEP
			if not allowed(a) or not supported(a):return false
	return true

func begin_pair() -> void:
	chosen.clear()
	if picking:
		picking=false
		map_scope(false)
		hint("Selection cancelled")
		return
	if visits.has(false):
		hint("Log the first pair before choosing new sites")
		return
	if walking:switch_camera(false)
	minimal=false
	picking=true
	map_scope(true)
	life=0.0
	scan=0.0
	show_view(false)

func choose_site(p:Vector2) -> void:
	if not eligible(p):
		hint("Choose open ground, 5 m apart and clear of grey")
		return
	chosen.append(centre(p))
	life=0
	if chosen.size()<2:return
	var pair:=chosen.duplicate()
	reset()
	sites.assign(pair)
	labels=["Site A","Site B"]
	hint("New pair ready   /   Predict with 1 or 2")

func make_mip(file:String) -> ImageTexture:
	var im:=Image.load_from_file(folder.path_join(file))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func load_survey_textures() -> void:
	shadows=make_mip("light08.png")
	var masks:=make_mip("material.png")
	var wide:=make_mip("aerial07.png")
	for material in [points,surfaces,upper]:
		material.set_shader_parameter("wide_rgb",wide)
		for j in 3:
			var fit:Array=meta.correction07[j]
			material.set_shader_parameter(["delta_x","delta_z","delta_offset"][j],Vector2(fit[0],fit[1]))
			var r:Array=meta.aerial_uv[j]
			material.set_shader_parameter(["wide_x","wide_z","wide_origin"][j],Vector2(r[0],r[1]))
	points.set_shader_parameter("top_mask",make_mip("topmask.png"))
	surfaces.set_shader_parameter("ext_support",ImageTexture.create_from_image(Image.load_from_file(folder.path_join("ext_support.png"))))
	surfaces.set_shader_parameter("outer_laser",make_mip("land07.png"))
	surfaces.set_shader_parameter("outer_mask",make_mip("mask07.png"))
	var ridges:=make_mip("ridges06.png")
	var terrain_detail:=make_mip("terrain08.png")
	surfaces.set_shader_parameter("masonry",make_mip("skin08.png"))
	var grain:=make_mip("grain.png")
	var grain08:=make_mip("grain08.png")
	for surface in [ground,surfaces]:
		surface.set_shader_parameter("close_grain",grain08)
	points.set_shader_parameter("crown_normals",make_mip("foliage08.png"))
	points.set_shader_parameter("crown_photo",make_mip("leaves.png"))
	var ortho:=make_mip("ortho_native.png")
	var laser:=make_mip("ground_laser.png")
	var coverage:=make_mip("support.png")
	for material in [ground,surfaces,points]:
		material.set_shader_parameter("native_rgb",ortho)
		if material!=points:
			material.set_shader_parameter("coverage",coverage)
			material.set_shader_parameter("sunlight",shadows)
			material.set_shader_parameter("material_map",masks)
			material.set_shader_parameter("local_grain",grain)
			material.set_shader_parameter("ridges",ridges)
			material.set_shader_parameter("terrain_detail",terrain_detail)
			material.set_shader_parameter("ground_laser",laser)
		for j in 3:
			var row:Array=meta.uv[j]
			material.set_shader_parameter(["affine_x","affine_z","affine_origin"][j],Vector2(row[0],row[1]))
	surfaces.set_shader_parameter("atlas",make_mip("walls.png"))
	surfaces.set_shader_parameter("north_env",make_mip("ambient0_08.png"))
	surfaces.set_shader_parameter("east_env",make_mip("ambient1_08.png"))

var lit:=true
var turf:MultiMeshInstance3D
var shadows:ImageTexture
# Cross three short graphics over the location of each real low return.
# All three share its measured height residual, ground and local RGB.
func fibre_mesh() -> ArrayMesh:
	var vertices:=PackedVector3Array()
	var coords:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for i in 3:
		var az:=float(i)*PI/3.0
		var lateral:=Vector3(cos(az),0.,sin(az))*.5
		var j:=4*i
		vertices.append_array(PackedVector3Array([-lateral,lateral,lateral+Vector3.UP,-lateral+Vector3.UP]))
		coords.append_array(PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]))
		indices.append_array(PackedInt32Array([j,j+1,j+2,j,j+2,j+3]))
	var arr: Array=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices
	arr[Mesh.ARRAY_TEX_UV]=coords
	arr[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func build_fibres() -> void:
	turf=MultiMeshInstance3D.new()
	var patch:=MultiMesh.new()
	patch.transform_format=MultiMesh.TRANSFORM_3D
	patch.use_colors=true
	patch.use_custom_data=true
	patch.mesh=fibre_mesh()
	patch.instance_count=int(meta.low_returns)
	var data:=FileAccess.get_file_as_bytes(folder.path_join("tufts.bin")).to_float32_array()
	var buf:=PackedFloat32Array()
	buf.resize(patch.instance_count*20)
	for i in range(patch.instance_count):
		var k:=i*9
		var j:=i*20
		buf[j]=1.
		buf[j+5]=1.
		buf[j+10]=1.
		buf[j+3]=data[k]
		buf[j+7]=data[k+1]
		buf[j+11]=data[k+2]
		for a in 3:
			buf[j+12+a]=data[k+3+a]
			buf[j+16+a]=data[k+6+a]
		buf[j+15]=1.
	patch.buffer=buf
	patch.custom_aabb=AABB(Vector3(-.2,-1,-.2),Vector3(40.4,3.,40.4))
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://tufts.gdshader")
	mat.set_shader_parameter("sunlight",shadows)
	turf.material_override=mat
	turf.multimesh=patch
	add_child(turf)
	build_landscape(mat)

var grass_field:MultiMeshInstance3D
var stems:MeshInstance3D

func build_landscape(mat:ShaderMaterial) -> void:
	var field:=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_colors=true
	field.use_custom_data=true
	field.mesh=fibre_mesh()
	field.instance_count=int(meta.appearance.ground.outer_tuft_points)
	field.buffer=FileAccess.get_file_as_bytes(folder.path_join("grass08.bin")).to_float32_array()
	field.custom_aabb=AABB(Vector3(-129,-5,-155),Vector3(244,12,244))
	grass_field=MultiMeshInstance3D.new()
	grass_field.material_override=mat
	grass_field.multimesh=field
	turf.add_child(grass_field)
	# Fitted envelopes are bounded by the observed ends of narrow vertical runs.
	var raw:=FileAccess.get_file_as_bytes(folder.path_join("stems08.bin")).to_float32_array()
	var vertices:=PackedVector3Array()
	var colours:=PackedColorArray()
	var coords:=PackedVector2Array()
	for i in range(0,raw.size(),8):
		vertices.append(Vector3(raw[i],raw[i+1],raw[i+2]))
		colours.append(Color(raw[i+3],raw[i+4],raw[i+5]))
		coords.append(Vector2(raw[i+6],raw[i+7]))
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_INDEX]=FileAccess.get_file_as_bytes(folder.path_join("stem_index08.bin")).to_int32_array()
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var bark:=ShaderMaterial.new()
	bark.shader=preload("res://stems08.gdshader")
	bark.set_shader_parameter("sunlight",shadows)
	stems=MeshInstance3D.new()
	stems.mesh=mesh
	stems.material_override=bark
	add_child(stems)

func refresh_daylight() -> void:
	stems.visible=walking and not low and lit and not thermal
	tops.visible=walking and (not low or overhead)
	upper.set_shader_parameter("lit",lit and not low)
	turf.visible=walking and not overhead and not low and lit and not thermal
	daylight_sky.set_shader_parameter("daylight",walking and not low and lit and not thermal)

func set_light(enable:bool) -> void:
	lit=enable
	for material in [surfaces,ground,points]:
		material.set_shader_parameter("lit",lit)
	refresh_daylight()

# Four virtual observation positions. They are framing choices, never recovered camera poses.
const VIEWS:=[
	["Junction",Vector3(16.,61.,38.),-72.,0.,47.],
	["North roof",Vector3(16.,61.,1.),-68.,13.,39.],
	["Curved roof",Vector3(25.,52.,29.),-59.,-77.,40.],
	["South garden",Vector3(9.,49.,26.),-66.,180.,37.],
]
var overhead:=false
var view_index:=0
var view_zoom:=false
var on_foot:Transform3D
var foot_fov:=70.
var tops:=MeshInstance3D.new()
var upper:=ShaderMaterial.new()

func select_view(index:int) -> void:
	view_index=posmod(index,VIEWS.size())
	var data:Array=VIEWS[view_index]
	camera.position=data[1]
	camera.rotation=Vector3(deg_to_rad(data[2]),deg_to_rad(data[3]),0.)
	camera.fov=data[4]*(.60 if view_zoom else 1.)
	life=0.
	scan=0.

func set_overhead(enabled:bool) -> void:
	if enabled==overhead:return
	if enabled:
		if not walking or book or picking:return
		on_foot=camera.transform
		foot_fov=camera.fov
		view_zoom=false
		select_view(0)
	else:
		camera.transform=on_foot
		camera.fov=foot_fov
		scan=0.
	overhead=enabled
	for material in [surfaces,upper,points]:
		material.set_shader_parameter("overhead",overhead)
	refresh_daylight()

func build_tops() -> void:
	var raw:=FileAccess.get_file_as_bytes(folder.path_join("tops.bin")).to_float32_array()
	var vertices:=PackedVector3Array()
	var colours:=PackedColorArray()
	var coords:=PackedVector2Array()
	var count:=int(raw.size()/8)
	vertices.resize(count)
	colours.resize(count)
	coords.resize(count)
	for j in count:
		var i:=j*8
		vertices[j]=Vector3(raw[i],raw[i+1],raw[i+2])
		colours[j]=Color(raw[i+3],raw[i+4],raw[i+5])
		coords[j]=Vector2(raw[i+6],raw[i+7])
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_INDEX]=FileAccess.get_file_as_bytes(folder.path_join("top_index.bin")).to_int32_array()
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	upper.shader=preload("res://tops.gdshader")
	upper.set_shader_parameter("sides",make_mip("facades07.png"))
	upper.set_shader_parameter("restored",make_mip("sides08.png"))
	tops.mesh=mesh
	tops.material_override=upper
	add_child(tops)


