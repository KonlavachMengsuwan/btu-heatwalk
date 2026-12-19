extends RefCounted
func run(g) -> void:
	if g.args.has("--render-check"):
		var root:=ProjectSettings.globalize_path("res://../../private/").simplify_path()
		var out:=root.path_join("frames_"+str(int(Time.get_unix_time_from_system()*1000)))
		if DirAccess.make_dir_recursive_absolute(out)!=OK:
			push_error("Cannot make the local verification folder.")
			g.get_tree().quit(1)
			return
		var rgb:Image
		var pose:Transform3D=g.camera.transform
		for mode in ["rgb","thermal","outside","no_data","outside_map","out_rgb","birds_ir","junction","roof","east_roof","south_roof","map","map_rgb","east","east_zoom","front","green","paving","south","west","grass","facade","under_tree","near","end","book","bonus","minimal","picker","far_west","far_north","far_east","far_south","outer_thermal","outer_map","route_map","route_walk","route_thermal"]:
			if mode=="thermal":g.key(KEY_T)
			if mode=="outside":
				g.key(KEY_T)
				var spot:=Vector2(-20.,.8)
				if not g.allowed(spot):spot=Vector2(-26.,-8.)
				assert(g.allowed(spot))
				g.place(spot)
				g.camera.rotation=Vector3(-.2,-1.7,0.)
			if mode=="no_data":g.key(KEY_T)
			if mode=="outside_map":g.key(KEY_P)
			if mode=="out_rgb":g.key(KEY_T)
			if mode=="birds_ir":
				g.reset()
				g.key(KEY_T)
				g.key(KEY_B)
			if mode=="junction":g.key(KEY_T)
			if mode in ["roof","east_roof","south_roof"]:g.key(KEY_D)
			if mode=="map":
				g.key(KEY_B)
				assert(g.camera.transform==pose)
				g.key(KEY_T)
				g.key(KEY_P)
			if mode=="map_rgb":g.key(KEY_T)
			if mode=="east":
				g.key(KEY_P)
				g.camera.rotation=Vector3(0.01,-PI/2,0)
			if mode=="east_zoom":
				g.camera.rotation=Vector3(.107,-1.34,0.)
				g.key(KEY_F)
			if mode=="front":
				g.camera.rotation=Vector3(.13,.21,0.)
			if mode=="green":
				g.camera.rotation=Vector3(.130,-.725,0.)
			if mode=="paving":
				g.key(KEY_F)
				g.camera.rotation=Vector3(-.84,-.25,0.)
			if mode=="south":g.camera.rotation=Vector3(-0.01,PI,0)
			if mode=="west":g.camera.rotation=Vector3(-0.13,PI/2,0)
			if mode=="grass":
				g.reset()
				g.place(g.sites[1])
				g.camera.rotation=Vector3(-.44,-.79,0.)
				g.key(KEY_H)
			if mode=="facade":
				g.place(g.sites[0])
				g.camera.rotation=Vector3(.32,.23,0.)
			if mode=="under_tree":
				g.place(g.sites[1])
				g.camera.rotation=Vector3(.10,-2.16,0.)
			if mode=="near":
				g.reset()
				g.key(KEY_1)
				g.key(KEY_T)
				g.place(g.sites[0]+Vector2(0,1.4))
				g.camera.rotation=Vector3(-0.69,0,0)
			if mode=="end":
				g.key(KEY_E)
				g.place(g.sites[1])
				g.key(KEY_E)
				g.life=0
				g.camera.rotation=Vector3(-0.32,1,0)
			if mode=="book":g.key(KEY_TAB)
			if mode=="bonus":
				g.key(KEY_TAB)
				g.key(KEY_P)
			if mode=="minimal":
				g.key(KEY_P)
				g.key(KEY_H)
			if mode=="picker":
				g.key(KEY_N)
				g.choose_site(g.sites[0])
			if mode.begins_with("far_"):
				g.reset()
				var path_set=JSON.parse_string(FileAccess.get_file_as_string(g.folder.path_join("walk_test.json")))
				var side:=String(mode).trim_prefix("far_")
				var path:Array=path_set[side]
				var spot:Array=path[-1]
				var start7:=Vector2(spot[0],spot[1])
				assert(g.allowed(start7) and not g.supported(start7))
				g.place(start7)
				var target:=Vector2(-6.9,-32.9)
				g.camera.rotation=Vector3(-.10,atan2(start7.x-target.x,start7.y-target.y),0.)
			if mode=="outer_thermal":
				var before:Transform3D=g.camera.transform
				g.key(KEY_T)
				assert(g.hud.no_signal_here() and before==g.camera.transform)
			if mode=="outer_map":g.key(KEY_P)
			if mode=="route_map":
				g.reset()
				g.key(KEY_P)
				var routes=JSON.parse_string(FileAccess.get_file_as_string(g.folder.path_join("walk_test.json")))
				var dst=routes["north"][-1]
				assert(g.navigator.select(g,Vector2(dst[0],dst[1])))
				g.life=0
			if mode=="route_walk":g.key(KEY_P)
			if mode=="route_thermal":g.key(KEY_T)
			g.scan=0
			for i in 4: await g.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var frame:Image=g.get_viewport().get_texture().get_image()
			var file:String=out.path_join(mode+".png")
			var err:int=frame.save_png(file)
			assert(err==OK)
			assert(frame.get_size().x>=600)
			if mode in ["east_zoom","front","green"]:
				assert(g.magnified and g.camera.fov<33. and g.camera.position==pose.origin)
			if mode=="rgb":rgb=frame
			if mode=="thermal":
				assert(g.camera.transform==pose)
				var changed:=0
				for y in range(10,frame.get_height()-10,10):
					for x in range(10,frame.get_width()-10,10):
						var a:=rgb.get_pixel(x,y)
						var b:=frame.get_pixel(x,y)
						if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.16:changed+=1
				assert(changed>300)
				print("PASS: fixed rendered transform and distinct layer pixels")
		await verify_light_pixels(g)
		await verify_upper_pixels(g)
		print("PASS: 38 frames saved in ",out.get_file())
		g.get_tree().quit()
		return
	var initial:Transform3D=g.camera.transform
	assert(g.loaded and g.walking and not g.thermal and not g.meta.unit_verified)
	assert(g.camera==g.get_viewport().get_camera_3d())
	assert(g.allowed(g.location()) and g.supported(g.location()))
	g.key(KEY_F)
	var zoom:float=g.camera.fov
	assert(g.magnified and zoom<33. and g.camera.transform==initial)
	g.key(KEY_T)
	assert(g.camera.fov==zoom and g.thermal and g.camera.transform==initial)
	g.key(KEY_P)
	g.key(KEY_F)
	g.key(KEY_P)
	assert(g.camera.transform==initial and g.camera.fov==zoom and g.magnified)
	g.key(KEY_R)
	assert(g.camera.fov==70 and not g.magnified and not g.thermal)
	print("PASS: fixed zoom across T, map round trip and R")
	test_views(g)
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(12,-4)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	g._unhandled_input(click)
	if DisplayServer.get_name()!="headless":
		assert(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED)
		g._unhandled_input(motion)
		assert(g.camera.transform!=initial)
	g.key(KEY_ESCAPE)
	assert(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	g.look(Vector2(-.61,.14))
	g.advance(Vector2(0,-.8))
	var eye:Transform3D=g.camera.transform
	var origin:Vector2=g.location()
	var cam=g.camera
	for i in 12:
		g.key(KEY_T)
		assert(g.camera==cam and g.camera.transform==eye and g.camera.fov==70)
		assert(g.thermal==g.ground.get_shader_parameter("thermal"))
		assert(g.thermal==g.surfaces.get_shader_parameter("thermal"))
	assert(not g.thermal)
	g.key(KEY_P)
	var map:Transform3D=g.camera.transform
	assert(g.location()==origin and not g.context.visible)
	var q:Vector2=g.camera.unproject_position(Vector3(0,0,0))
	var r:Vector2=g.camera.unproject_position(Vector3(40,0,40))
	assert(q.x<r.x and q.y<r.y and absf(r.x-q.x-r.y+q.y)<.01)
	g.key(KEY_T)
	assert(g.camera.transform==map)
	g.key(KEY_P)
	assert(g.camera.transform==eye and g.context.visible)
	g.key(KEY_TAB)
	assert(g.book)
	g.key(KEY_TAB)
	assert(not g.book and g.camera.transform==eye)
	g.key(KEY_L)
	g.key(KEY_T)
	assert(g.camera.transform==eye and not g.context.visible and g.low)
	g.key(KEY_L)
	assert(g.context.visible)
	assert(g.meta.pilot==8 and g.extension.multimesh.instance_count==int(g.meta.outlying_points) and int(g.meta.points)==g.context.multimesh.instance_count)
	assert(g.ground.get_shader_parameter("detailed"))
	assert(g.ground.get_shader_parameter("native_rgb").get_size()==Vector2(2021,2378))
	g.key(KEY_L)
	assert(not g.ground.get_shader_parameter("detailed") and not g.context.visible)
	g.key(KEY_P)
	g.key(KEY_L)
	assert(not g.ground.get_shader_parameter("detailed") and not g.context.visible)
	g.key(KEY_P)
	assert(g.ground.get_shader_parameter("detailed") and g.context.visible)
	assert(g.camera.transform==eye)
	assert(g.turf.visible and g.lit and g.turf.multimesh.instance_count==int(g.meta.low_returns))
	assert(g.grass_field.multimesh.instance_count==int(g.meta.appearance.ground.outer_tuft_points))
	assert(g.stems.visible and g.grass_field.is_visible_in_tree() and g.shadows.get_size()==Vector2(3615,3615))
	g.key(KEY_V)
	assert(not g.turf.visible and not g.lit and not g.stems.visible and not g.grass_field.is_visible_in_tree())
	g.key(KEY_V)
	assert(g.turf.visible and g.lit)
	g.key(KEY_T)
	assert(not g.turf.visible and g.thermal and not g.stems.visible and not g.grass_field.is_visible_in_tree())
	print("PASS: Pilot08 foliage, surface light, grass and vertical supports isolated from thermal")
	g.key(KEY_P)
	assert(not g.turf.visible and not g.walking)
	g.key(KEY_T)
	assert(not g.turf.visible and not g.thermal)
	g.key(KEY_P)
	assert(g.camera.transform==eye and g.turf.visible)
	print("PASS: native RGB, measured returns, lighting toggle, canopy, isolation of low detail, map and thermal views")
	print("PASS: fixed walk + map transforms, north-up east-right, callbacks, notebook, low detail and 12 switches")
	# Walking integration uses the same sliding and masking as input, no teleporting.
	for order in [[0,1],[1,0]]:
		g.key(KEY_R)
		assert(g.camera.transform==initial)
		g.key(KEY_2)
		assert(g.prediction==1)
		g.key(KEY_E)
		assert(not g.visits.has(true))
		for i in order:
			var target:Vector2=g.sites[i]
			var count:=0
			while g.location().distance_to(target)>.06 and count<600:
				g.advance((target-g.location()).normalized()*.071)
				assert(g.allowed(g.location()))
				assert(absf(g.camera.position.y-g.ground_height(g.location())-g.EYE)<.001)
				count+=1
			assert(count<600)
			g.key(KEY_E)
			assert(not g.visits[i])
			g.key(KEY_T)
			var before:Vector3=g.camera.position
			g.key(KEY_E)
			assert(g.visits[i] and g.logged[i].a>0)
			g.key(KEY_E)
			assert(g.toast.begins_with("Already") and g.camera.position==before)
			g.key(KEY_T)
		assert(g.visits.count(true)==2)
		var a:Color=g.logged[0]
		var b:Color=g.logged[1]
		assert(g.compare(a,b)>=0 and g.compare(a,b)!=g.compare(b,a))
		assert(g.compare(a,a)==-1 and g.compare(Color.TRANSPARENT,b)==-2)
		g.key(KEY_P)
		g.check_gap(Vector2(36,5))
		assert(not g.found_gap)
		g.key(KEY_T)
		g.check_gap(g.sites[0])
		assert(not g.found_gap)
		g.check_gap(Vector2(36,5))
		assert(g.found_gap)
		g.key(KEY_N)
		assert(g.picking and not g.thermal)
		g.choose_site(Vector2(36,5))
		assert(g.chosen.is_empty())
		g.choose_site(g.sites[1])
		g.choose_site(g.sites[1]+Vector2(1,0))
		assert(g.chosen.size()==1)
		g.key(KEY_N)
		assert(not g.picking and g.visits.count(true)==2)
		g.key(KEY_N)
		var first:Vector2=g.sites[1]
		g.choose_site(first)
		g.choose_site(g.sites[0])
		assert(g.walking and not g.picking and g.sites[0].is_equal_approx(first))
		assert(not g.visits.has(true) and not g.thermal and not g.revealed)
	print("PASS: start-to-A-to-B and reverse continuous walks, RGB and distant rejection, duplicate, equal and reversed colour, missing, bonus and custom sites")
	g.reset()
	var a_pos:Vector2=g.sites[0]
	g.place(a_pos)
	g.key(KEY_T)
	var pixel:Vector2i=Vector2i(a_pos/g.STEP)
	var previous:Color=g.valid.get_pixelv(pixel)
	g.valid.set_pixelv(pixel,Color.BLACK)
	g.key(KEY_E)
	assert(not g.visits.has(true) and g.toast.begins_with("No supported"))
	g.valid.set_pixelv(pixel,previous)
	for step in 24:
		g.reset()
		g.advance(Vector2.RIGHT.rotated(TAU*step/24.0)*180.0)
		assert(g.allowed(g.location()))
	g.reset()
	assert(not g.supported(Vector2(36,5)) and not g.allowed(g.LIMIT))
	assert(not g.supported(Vector2(-.01,2)) and g.camera.transform==initial)
	assert(not g.thermal and g.prediction==-1 and g.visits.count(true)==0 and not g.found_gap)
	print("PASS: interactive mask rejection, 24 boundary directions, outside coordinates, final reset")
	check_expansion(g)
	g.get_tree().quit()

# Compare the full viewport without animated HUD hints, without writing extra frames.
func sample_pixels(g) -> PackedByteArray:
	g.scan=0
	for i in 3: await g.get_tree().process_frame
	await RenderingServer.frame_post_draw
	return g.get_viewport().get_texture().get_image().get_data()

func verify_light_pixels(g) -> void:
	g.reset()
	g.hud.visible=false
	var pose:Transform3D=g.camera.transform
	assert(g.lit and g.walking and not g.thermal and not g.low)
	g.key(KEY_F)
	var zoom:float=g.camera.fov
	var daylight:=await sample_pixels(g)
	g.key(KEY_T)
	var with_light:=await sample_pixels(g)
	g.key(KEY_T)
	g.key(KEY_V)
	var reference:=await sample_pixels(g)
	assert(not g.lit and reference!=daylight)
	g.key(KEY_T)
	var without_light:=await sample_pixels(g)
	assert(g.thermal and not g.lit and without_light==with_light)
	assert(g.camera.transform==pose and g.camera.fov==zoom and zoom<33.)
	g.key(KEY_F)
	g.key(KEY_T)
	var native:=await sample_pixels(g)
	assert(native!=daylight)
	g.key(KEY_T)
	var unlit_wide:=await sample_pixels(g)
	g.key(KEY_T)
	g.key(KEY_V)
	var lit_wide:=await sample_pixels(g)
	g.key(KEY_T)
	var thermal_wide:=await sample_pixels(g)
	assert(g.camera.fov==70 and g.camera.transform==pose)
	assert(lit_wide!=native and unlit_wide==thermal_wide and unlit_wide!=without_light)
	print("PASS: wide and magnified frame comparisons")
	print("PASS: RGB pixels changed, thermal pixels identical with daylight enabled and disabled")

func test_views(g) -> void:
	var pose:Transform3D=g.camera.transform
	var start:Vector2=g.location()
	g.key(KEY_F)
	var zoom:float=g.camera.fov
	g.key(KEY_B)
	assert(g.overhead and g.tops.visible and not g.turf.visible)
	for i in 4:
		assert(g.view_index==i)
		var upper_pose:Transform3D=g.camera.transform
		var field:float=g.camera.fov
		g.key(KEY_T)
		assert(g.thermal and g.upper.get_shader_parameter("thermal"))
		g.advance(Vector2(0,1.3))
		g.key(KEY_E)
		assert(g.camera.transform==upper_pose and g.location()==start and not g.visits.has(true))
		g.key(KEY_F)
		g.key(KEY_T)
		assert(not g.thermal and g.camera.transform==upper_pose and g.camera.fov<field)
		g.key(KEY_F)
		g.key(KEY_D)
	assert(g.view_index==0)
	g.key(KEY_A)
	assert(g.view_index==3)
	g.key(KEY_B)
	assert(g.camera.transform==pose and g.camera.fov==zoom and g.turf.visible)
	g.key(KEY_B)
	g.key(KEY_P)
	assert(not g.walking and not g.overhead and not g.tops.visible)
	g.key(KEY_P)
	assert(g.camera.transform==pose and g.camera.fov==zoom)
	g.key(KEY_B)
	g.key(KEY_R)
	assert(not g.magnified and not g.overhead and g.camera.transform==pose)
	g.key(KEY_L)
	assert(g.low and not g.tops.visible and not g.context.visible)
	g.key(KEY_B)
	assert(g.tops.visible and g.overhead and not g.turf.visible)
	g.key(KEY_ESCAPE)
	assert(not g.overhead and not g.tops.visible and g.camera.transform==pose)
	g.key(KEY_L)
	assert(g.tops.visible and not g.low and g.turf.visible)
	g.key(KEY_R)
	print("PASS: four aerial views, fixed poses, blocked logging, map and exact walking return")

func verify_upper_pixels(g) -> void:
	g.reset()
	var foot:Transform3D=g.camera.transform
	g.key(KEY_B)
	var ref:Transform3D=g.camera.transform
	var rgb:=await sample_pixels(g)
	g.key(KEY_T)
	var thermal:=await sample_pixels(g)
	assert(rgb!=thermal and ref==g.camera.transform and g.upper.get_shader_parameter("thermal"))
	g.key(KEY_B)
	assert(g.camera.transform==foot)
	g.key(KEY_T)
	g.key(KEY_V)
	g.key(KEY_B)
	g.key(KEY_T)
	var unlit:=await sample_pixels(g)
	assert(ref==g.camera.transform and thermal==unlit)
	print("PASS: aerial pixels distinct, thermal unchanged by RGB lighting, exact return")

func check_expansion(g) -> void:
	g.reset()
	var first:Transform3D=g.camera.transform
	assert(g.meta.revision=="Pilot08" and g.atlas_thermal.get_size()==Vector2(1105,1105))
	assert(g.allowed(g.location()) and g.supported(g.location()))
	var paths=JSON.parse_string(FileAccess.get_file_as_string(g.folder.path_join("walk_test.json")))
	assert(paths.size()==4)
	for side in paths:
		g.reset()
		for q in paths[side]:
			var p:=Vector2(q[0],q[1])
			var stride:Vector2=p-g.location()
			g.advance(stride)
			assert(g.location().distance_to(p)<.005 and g.allowed(g.location()))
		var foot:Vector2=g.location()
		assert(not g.inside(foot) and not g.supported(foot))
		var before:Transform3D=g.camera.transform
		g.key(KEY_T)
		assert(g.hud.no_signal_here() and g.camera.transform==before)
		g.key(KEY_E)
		assert(not g.visits.has(true) and g.toast.begins_with("No thermal data"))
		g.key(KEY_P)
		assert(g.camera.size>280. and g.location()==foot)
		g.key(KEY_P)
		assert(g.camera.transform==before)
		g.key(KEY_B)
		g.key(KEY_B)
		assert(g.camera.transform==before)
		var outward:Vector2={"west":Vector2.LEFT,"east":Vector2.RIGHT,"north":Vector2.UP,"south":Vector2.DOWN}[side]
		g.advance(outward*2.)
		assert(g.allowed(g.location()) and g.location().distance_to(foot)<.2)
		assert(not g.allowed(foot+outward))
		print("PASS: continuous route to ",side," edge and no data")
	g.reset()
	assert(g.camera.transform==first)
	print("PASS: expanded walk, four outer edges, no-data state, unchanged reset")
	for side in paths:
		g.reset()
		var end=paths[side][-1]
		g.key(KEY_P)
		assert(not g.navigator.select(g,g.LIMIT))
		var goal:=Vector2(end[0],end[1])
		assert(g.navigator.select(g,goal))
		assert(g.navigator.remaining>0.0 and g.navigator.path.size()>=2)
		g.key(KEY_P)
		assert(g.camera.transform==first)
		for point in g.navigator.path:
			g.advance(point-g.location())
			assert(g.location().distance_to(point)<.017 and g.allowed(g.location()))
		g.navigator.tick(g,1.)
		assert(g.navigator.arrived and not g.navigator.active() and g.location().distance_to(goal)<.017)
		assert(g.navigator.select(g,g.sites[0]))
		g.key(KEY_BACKSPACE)
		assert(not g.navigator.active())
	g.reset()
	assert(g.camera.transform==first)
	print("PASS: selected map routes to all four edges, no teleport, unsupported target rejection, arrival and clear")

