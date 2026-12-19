extends Node2D
# All overlays are independent of sampling and never alter the viewpoint.
var game
const INK:=Color("0a1823f0")
const SOFT:=Color("152936ec")
const FG:=Color("f7fbff")
const DIM:=Color("b1c6d2")
const MINT:=Color("70f2ce")
const GOLD:=Color("ffd088")
const LINE:=Color("95c5d53d")
const CENTRE:=Vector2(640,360)
var font:=ThemeDB.fallback_font
var strong:=FontVariation.new()
var panels:Dictionary={}
var ramp:=GradientTexture1D.new()


func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	strong.base_font=font
	strong.variation_embolden=0.65
	var colors:=PackedColorArray()
	var offsets:=PackedFloat32Array()
	for row in game.meta.colors:
		offsets.append(colors.size()/7.0)
		colors.append(Color8(row[0],row[1],row[2]))
	ramp.gradient=Gradient.new()
	ramp.gradient.colors=colors
	ramp.gradient.offsets=offsets

func txt(x:float,y:float,s:String,n:=16,c:=FG,bold:=false,align:=0) -> void:
	var face:Font=strong if bold else font
	var w:=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	draw_string(face,Vector2(roundf(x-align*w/2),roundf(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,c)

func panel(x:float,y:float,w:float,h:float,col:=INK,r:=11) -> void:
	var id:=str(col)+str(r)
	if not panels.has(id):
		var s:=StyleBoxFlat.new()
		s.bg_color=col
		s.set_corner_radius_all(r)
		s.set_border_width_all(1)
		s.border_color=LINE
		panels[id]=s
	draw_style_box(panels[id],Rect2(x,y,w,h))

func keycap(x:float,y:float,s:String,w:=26) -> void:
	panel(x,y-18,w,24,Color("263e50"),5)
	txt(x+w/2.0,y,s,14,FG,true,1)

func heading() -> void:
	panel(20,18,330,62)
	for i in 5:
		var h:float=[7,16,24,14,6][i]
		draw_line(Vector2(43+i*5,49-h/2),Vector2(43+i*5,49+h/2),MINT,3,true)
	txt(82,46,"HEATWALK",20,FG,true)
	txt(82,65,"BTU COTTBUS    /    221 m WALK",12,DIM,true)
	txt(332,53,"08",22,MINT,true,2)
	panel(951,18,309,62)
	var c:=GOLD if game.thermal else MINT
	draw_circle(Vector2(975,41),5,c)
	txt(990,46,"THERMAL   /   VISUAL ONLY" if game.thermal else "RGB   /   ORTHOMOSAIC",16,c,true)
	txt(973,66,"Approx. alignment   •   No temperatures" if game.thermal else ("LiDAR   •   V   Illustrative daylight" if game.lit and game.walking and not game.low else "Reference colours   •   LiDAR"),13,DIM)
	if game.thermal and not game.minimal and not game.book:
		panel(951,89,309,77)
		txt(969,112,"Lower signal",13)
		txt(1241,112,"Higher signal",13,FG,false,2)
		draw_texture_rect(ramp,Rect2(970,120,271,8),false)
		draw_rect(Rect2(970,139,14,14),Color("3a4552"))
		txt(992,151,"Grey or hatched = no thermal data",13,DIM)
		if no_signal_here():
			panel(951,175,309,39,INK,9)
			txt(1105,200,"NO THERMAL DATA HERE",15,GOLD,true,1)

func no_signal_here() -> bool:
	return game.thermal and game.walking and not game.overhead and not game.supported(game.location())

func task() -> void:
	var done:int=game.visits.count(true)
	panel(20,90,330,174)
	txt(39,118,"The hidden contrast",19,FG,true)
	txt(330,118,"%d / 2"%done,15,MINT,true,2)
	for i in 2:
		var y:=151+i*31
		var col:=MINT if game.visits[i] else GOLD
		draw_circle(Vector2(50,y-5),11,col)
		txt(50,y,"AB"[i],14,INK,true,1)
		txt(75,y,game.labels[i],16)
		if game.visits[i]:
			panel(271,y-17,58,21,game.logged[i],5)
			txt(259,y-1,"Saved",13,DIM,false,2)
		else:txt(330,y,"%.1f m"%game.location().distance_to(game.sites[i]),15,DIM,false,2)
	draw_line(Vector2(40,199),Vector2(330,199),LINE)
	if done==2:
		txt(40,223,game.comparison(),16,MINT,true)
		txt(40,246,"Mask found   /   Free exploration" if game.found_gap else "Bonus   /   Find a grey patch on the map",14,DIM)
	elif game.prediction==-1 and not game.revealed:
		txt(40,222,"Which site will look brighter?",15,GOLD)
		keycap(40,246,"1")
		txt(76,246,game.labels[0],15)
		keycap(187,246,"2")
		txt(223,246,game.labels[1],15)
	else:
		txt(40,222,("Your pick   /   "+game.labels[game.prediction]) if game.prediction>=0 else "Visit the markers in either order",15,GOLD)
		txt(40,246,"Walk to a ring. Press E in thermal view.",14,DIM)

func compass() -> void:
	var degrees:=fposmod(-rad_to_deg(game.camera.rotation.y),360.0)
	var dirs:=["N","NE","E","SE","S","SW","W","NW"]
	panel(528,18,224,45,INK,18)
	for i in range(-4,5):
		var t:=roundi(degrees/10)+i
		var x:=640+(t*10.0-degrees)*2.1
		draw_line(Vector2(x,26),Vector2(x,30 if t%3 else 34),DIM,1)
	txt(640,54,"%s   %03d°"%[dirs[roundi(degrees/45.0)%8],roundi(degrees)%360],14,MINT,true,1)
	draw_colored_polygon(PackedVector2Array([Vector2(636,21),Vector2(644,21),Vector2(640,28)]),MINT)

func player_arrow(q:Vector2,yaw:float) -> void:
	var d:=Vector2.UP.rotated(-yaw)
	draw_circle(q,10,INK)
	draw_colored_polygon(PackedVector2Array([q+d*13,q+d.rotated(2.42)*10,q-d*4,q+d.rotated(-2.42)*10]),MINT)

func trace(origin:Vector2,scale_m:float) -> void:
	if game.route.size()<2:return
	var pts:=PackedVector2Array()
	for p in game.route:pts.append(origin+p*scale_m)
	draw_polyline(pts,Color("0b1528b8"),4,true)
	draw_polyline(pts,MINT,1.65,true)

const GUIDE:=Color("89ccff")
func guide_line(origin:Vector2,s:float,mini:bool) -> void:
	if not game.navigator.active():return
	var pts:=PackedVector2Array()
	for site in game.navigator.path:pts.append(origin+site*s)
	draw_polyline(pts,INK,4. if mini else 6.,true)
	draw_polyline(pts,GUIDE,1.9 if mini else 3.2,true)
	var goal:Vector2=pts[-1]
	draw_circle(goal,6 if mini else 9,INK)
	draw_circle(goal,4 if mini else 6,GUIDE)
	draw_circle(goal,2 if mini else 3,INK)

func guide_direction() -> void:
	if not game.navigator.active():return
	var p:Vector2=game.location()
	var target:Vector2=game.navigator.ahead(p)
	var dir:Vector2=(target-p).normalized().rotated(game.camera.rotation.y)
	var origin:=Vector2(583,91 if not game.magnified else 124)
	panel(551,origin.y-18,178,36,INK,17)
	draw_colored_polygon(PackedVector2Array([origin+dir*11,origin+dir.rotated(2.4)*9,origin-dir*3,origin+dir.rotated(-2.4)*9]),GUIDE)
	txt(655,origin.y+5,"Route   %.0f m"%game.navigator.remaining,15,GUIDE,true,1)

func minimap() -> void:
	panel(20,440,181,203)
	var tl:=Vector2(30,450)
	var s:float=161.0/game.SPAN
	var origin:Vector2=tl-game.EDGE*s
	draw_texture_rect(game.atlas_thermal if game.thermal else game.atlas_rgb,Rect2(tl,Vector2(161,161)),false)
	draw_rect(Rect2(origin,Vector2(40,40)*s),GOLD if game.thermal else MINT,false,1)
	trace(origin,s)
	guide_line(origin,s,true)
	for i in 2:
		var p:Vector2=origin+game.sites[i]*s
		draw_circle(p,8,INK)
		txt(p.x,p.y+4,"AB"[i],11,MINT if game.visits[i] else GOLD,true,1)
	player_arrow(origin+game.location()*s,game.camera.rotation.y)
	txt(33,632,"N   ↑",14,MINT,true)
	txt(187,632,"221 × 221 m",14,DIM,false,2)

func draw_atlas() -> void:
	var scale_m:float=720.0/game.camera.size
	var wh:Vector2=Vector2.ONE*game.SPAN*scale_m
	var tl:=CENTRE-wh*.5
	draw_texture_rect(game.atlas_thermal if game.thermal else game.atlas_rgb,Rect2(tl,wh),false)
	draw_rect(Rect2(tl,wh),LINE,false,2)
	draw_rect(Rect2(tl-game.EDGE*scale_m,Vector2.ONE*game.SIZE*scale_m),GOLD if game.thermal else MINT,false,2)

func map_ui() -> void:
	var scale_m:float=720.0/game.camera.size
	var tl:Vector2=CENTRE-Vector2.ONE*game.SPAN*scale_m*.5
	var orig:Vector2=tl-game.EDGE*scale_m
	trace(orig,scale_m)
	guide_line(orig,scale_m,false)
	player_arrow(orig+game.location()*scale_m,game.saved_walk.basis.get_euler().y)
	panel(951,189,309,222)
	txt(970,217,"CAMPUS    /    221 × 221 m",16,MINT,true)
	txt(970,245,"Outlined   /   40 m mission square",14)
	txt(970,269,"Stripes   /   No thermal data" if game.thermal else "Dimmed   /   Outside walking area",14,DIM)
	txt(970,293,"Mint line   /   Recent route",14,DIM)
	draw_line(Vector2(970,307),Vector2(1239,307),LINE)
	var pos:Vector2=game.map_position()
	if not game.in_world(pos):
		txt(970,334,"Hover over the campus",15)
		txt(970,359,"T   Switch layers in place",15,DIM)
	else:
		txt(970,334,"Walk area" if game.allowed(pos) else "Outside walk area",15,FG,true)
		txt(970,359,"Overview available" if game.supported(pos) else "NO THERMAL DATA",15,GOLD,true)
		draw_arc(orig+pos*scale_m,7,0,TAU,32,FG,2,true)
	txt(970,392,"RGB and overview times unknown",13,DIM)
	panel(20,422,330,103)
	txt(39,449,"WALKING ROUTE",13,GUIDE,true)
	txt(39,476,"Right-click open ground to set a route",15)
	if game.navigator.active():
		txt(39,503,"%.0f m    /    Backspace to clear"%game.navigator.remaining,15,GUIDE,true)
	else:txt(39,503,"Follow the blue line and arrow on foot",15,DIM)
	if not game.visits.has(false):
		panel(951,425,309,69)
		txt(968,453,"N    Choose a new pair",16,MINT,true)
		txt(968,476,"Zoom to the mission square",14,DIM)
	bar_scale(tl)

func bar_scale(tl:Vector2) -> void:
	txt(tl.x,tl.y-21,"MAP   /   NORTH UP",14,DIM,true)
	var length_m:float=10. if game.picking else 50.
	var length_px:float=length_m*720./game.camera.size
	draw_line(Vector2(780,55),Vector2(780+length_px,55),MINT,2)
	for x in [780.,780.+length_px*.5,780.+length_px]:draw_line(Vector2(x,51),Vector2(x,59),MINT,2)
	txt(780+length_px*.5,44,"%d m"%int(length_m),13,FG,true,1)

var first_pin:=Vector2(-5000.,-5000.)
func pin(i:int) -> void:
	var p:Vector2=game.sites[i]
	var cam:Camera3D=game.camera
	var v:=Vector3(p.x,game.ground_height(p)+.035,p.y)
	var d:float=p.distance_to(game.location())
	var col:=MINT if game.visits[i] else GOLD
	var q:=cam.unproject_position(v)
	var dir:=p-Vector2(game.location())
	var angle:=wrapf(atan2(dir.x,-dir.y)+cam.rotation.y,-PI,PI)
	if game.walking and d<=game.RADIUS and cam.is_position_behind(v):return
	if game.walking and (cam.is_position_behind(v) or q.x<74 or q.x>1206):
		var x:=66 if angle<0 else 1214
		var y:=327+i*44
		panel(x-46,y-20,92,36,INK,18)
		var left:="<   " if angle<0 else ""
		var right:="   >" if angle>=0 else ""
		txt(x,y+3,left+"AB"[i]+right,16,col,true,1)
		return
	if game.walking:
		# Project the encounter ring onto the height surface, without touching it.
		var pts:=PackedVector2Array()
		for j in 81:
			var a:Vector2=p+Vector2.RIGHT.rotated(j*TAU/80.0)*game.RADIUS
			var w:=Vector3(a.x,game.ground_height(a)+0.029,a.y)
			if not cam.is_position_behind(w) and cam.to_local(w).z<-.15:
				pts.append(cam.unproject_position(w))
			else:
				if pts.size()>1:draw_polyline(pts,col,2,true)
				pts.clear()
		if pts.size()>1:
			draw_polyline(pts,Color("071f2ca0"),4,true)
			draw_polyline(pts,col,2,true)
		if d<game.RADIUS:return
		q.y=clampf(q.y,136,570)
		if q.x<405:q.y=maxf(q.y,342)
		if q.x<253:q.y=minf(q.y,430)
		if q.x>951:q.y=maxf(q.y,231)
	else:
		var m:float=game.RADIUS*720.0/game.camera.size
		draw_arc(q,m+2.,0,TAU,48,INK,4,true)
		draw_arc(q,m+2.,0,TAU,48,col,1.8,true)
		var pin_label:Vector2=q+Vector2(0,-24 if i==0 else 24)
		panel(pin_label.x-35,pin_label.y-12,70,23,INK,10)
		txt(pin_label.x,pin_label.y+4,"AB"[i]+"  "+("Saved" if game.visits[i] else "%.0f m"%d),12,col,true,1)
		return
	var cc:=q-Vector2(0,52)
	if i==0:first_pin=cc
	elif absf(first_pin.x-cc.x)<108.0 and absf(first_pin.y-cc.y)<40.0:
		cc.y=first_pin.y-42.0 if first_pin.y>160.0 else first_pin.y+42.0
	draw_line(cc+Vector2(0,15),q,col,1.7)
	draw_circle(q,6,INK)
	draw_circle(q,3,col)
	panel(cc.x-51,cc.y-17,102,34,INK,17)
	draw_circle(cc-Vector2(33,0),12,col)
	txt(cc.x-33,cc.y+5,"AB"[i],14,INK,true,1)
	txt(cc.x+12,cc.y+5,"Saved" if game.visits[i] else "%.1f m"%d,15,FG,true,1)

func notebook() -> void:
	draw_rect(Rect2(0,85,1280,635),Color("0614229e"))
	panel(185,97,910,522,INK,18)
	txt(218,141,"Field notebook",28,FG,true)
	txt(1060,138,"TAB   /   CLOSE",14,MINT,true,2)
	txt(218,169,"The hidden contrast    /    "+("Your pick was "+game.labels[game.prediction] if game.prediction>=0 else "No prediction recorded"),16,DIM)
	for i in 2:
		var x:=218+430*i
		var p:Vector2=game.sites[i]
		panel(x,192,412,191,SOFT)
		txt(x+16,220,"AB"[i]+"    "+game.labels[i],17,FG,true)
		for j in 2:
			var r:=Rect2(x+16+194*j,233,184,111)
			if j==1 and not game.visits[i]:
				draw_rect(r,INK)
				txt(r.get_center().x,295,"Awaiting survey",15,DIM,false,1)
			else:
				var t:Texture2D=game.rgb_tex if j==0 else game.ir_tex
				var scale_m:=t.get_width()/40.0
				var size:=Vector2(8,4.83)*scale_m
				draw_texture_rect_region(t,r,Rect2(p*scale_m-size*.5,size))
				draw_arc(r.get_center(),7,0,TAU,24,INK,3,true)
				draw_arc(r.get_center(),7,0,TAU,24,FG,1.4,true)
		txt(x+16,368,"UAV RGB",14,DIM)
		txt(x+211,368,"Overview",14,DIM)
		if game.visits[i]:panel(x+345,352,48,20,game.logged[i],4)
	var both:bool=not game.visits.has(false)
	var result:String=game.comparison() if both else "Log both markers in thermal view"
	txt(218,416,result,21,MINT,true)
	if both and game.prediction>=0 and game.compare(game.logged[0],game.logged[1])>=0:
		txt(1060,416,"Prediction matched" if game.compare(game.logged[0],game.logged[1])==game.prediction else "Prediction differed",16,GOLD,false,2)
	txt(218,446,"Colours describe the overview only. They cannot establish surface or air temperatures.",16)
	draw_line(Vector2(218,466),Vector2(1060,466),LINE)
	txt(218,493,"SOURCES    /    VISUAL ONLY",14,GOLD,true)
	txt(218,518,"UAV RGB and thermal overview capture times unknown. LiDAR time inferred as 16 Aug 2023 UTC.",15,DIM)
	txt(218,542,"Local alignment is approximate. Overview spacing ≈ 22 cm. Coverage applies to the 40 m mission only.",15,DIM)
	txt(218,566,"Grey marks thermal gaps. Lighting is illustrative. LiDAR walls and vegetation are approximate.",15,DIM)
	txt(218,591,"No calibration, degree scale or simultaneous capture is assumed.",15,DIM)

func prompt() -> void:
	var text:String
	var idx:int=game.nearest()
	var near:bool=game.location().distance_to(game.sites[idx])<=game.RADIUS
	if game.life>0:text=game.toast
	elif game.blocked>0:text="Edge of walk area    /    P   Check the map"
	elif not game.walking:
		if not game.visits.has(false) and not game.found_gap:text="Click a grey gap inside the mission square" if game.thermal else "T    Reveal the masked areas"
		else:text="P    Return to your saved viewpoint"
	elif no_signal_here():text="No thermal data here   /   T   Return to RGB"
	elif near and not game.visits[idx]:text="E    Log "+game.labels[idx] if game.thermal else "T    Reveal the overview"
	elif not game.visits.has(false):text="TAB    Review both colours    /    P    Bonus task" if not game.found_gap else "Survey complete    /    TAB    Field notebook"
	elif not game.thermal:text="T    Reveal the thermal overview"
	else:text="Enter a ring    /    E    Save its colour"
	if not game.walking:
		panel(20,303,330,98)
		txt(39,331,"FIELD GUIDE",13,MINT,true)
		var words:=text.split(" ")
		var line:=""
		var y:=358
		for word in words:
			if font.get_string_size(line+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>290:
				txt(39,y,line,15)
				line=""
				y+=23
			line+=(" " if not line.is_empty() else "")+word
		txt(39,y,line,15)
		return
	var width:=strong.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	panel(617-width/2,591,width+46,44,INK,22)
	txt(640,619,text,17,MINT,true,1)

func controls() -> void:
	panel(20,658,1240,47,INK,13)
	var x:=40
	var items: Array=[["WASD","Move"],["Click","Look"],["Esc","Release"],["T","Switch"],["E","Log"],["P","Map"],["B","Aerial"],["Tab","Notes"],["R","Reset"],["L","Detail"],["H","HUD"]]
	if not game.walking:items=[["P","Return"],["T","Switch"],["Click","Inspect"],["Tab","Notes"],["R","Reset"],["H","HUD"]]
	if game.picking:items=[["Click","Set marker"],["N","Cancel"],["R","Reset"]]
	if game.book:items=[["Tab","Close"],["Esc","Release pointer"],["R","Reset"]]
	for item in items:
		var w:=maxi(26,ceili(strong.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+14)
		keycap(x,687,item[0],w)
		txt(x+w+8,687,item[1],15)
		x+=w+ceili(font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+25
	if game.walking and not game.book:txt(1238,687,"F   Zoom    Shift   Faster",13,DIM,false,2)

func pick_ui() -> void:
	panel(20,90,330,190)
	txt(39,120,"Design a new walk",21,FG,true)
	txt(39,154,"Click open ground for marker "+"AB"[game.chosen.size()],16,MINT,true)
	txt(39,184,"Leave space around each ring.",15)
	txt(39,208,"Keep A and B at least 5 m apart.",15)
	txt(39,256,"N   Cancel and keep the current pair",14,DIM)
	var cur:Vector2=game.map_position()
	var s:float=720.0/game.camera.size
	for pos in game.chosen:
		var q:Vector2=CENTRE+(pos-Vector2(20,20))*s
		draw_circle(q,18,INK)
		txt(q.x,q.y+6,"A",16,GOLD,true,1)
	if game.inside(cur):
		var spot:Vector2=CENTRE+(game.centre(cur)-Vector2(20,20))*s
		draw_arc(spot,s*game.RADIUS,0,TAU,48,INK,5,true)
		draw_arc(spot,s*game.RADIUS,0,TAU,48,MINT if game.eligible(cur) else Color("ff674d"),3,true)
	panel(951,105,309,121)
	txt(969,134,"Open ground only",17,FG,true)
	txt(969,163,"Mint ring   /   available",15,MINT)
	txt(969,188,"Red ring   /   too close to a site,",15)
	txt(969,209,"edge or coverage gap",15)
	if game.life>0:
		panel(20,310,330,70)
		txt(39,340,"Choose a different location.",16,GOLD)
		txt(39,363,"Allow a margin around grey areas.",14,DIM)

func _draw() -> void:
	if not game.loaded:return
	if game.scan>0.0:
		var x:float=1280*(1.0-game.scan/0.46)
		draw_line(Vector2(x,0),Vector2(x,720),Color("ecffff94"),2)
		for j in 10:draw_rect(Rect2(x-j*6-6,0,6,720),Color(0.75,0.98,1.0,0.11-j*.011))
	if not game.walking and not game.picking:draw_atlas()
	if game.minimal and not game.book:
		panel(20,18,415,39)
		txt(37,44,"BTU   •   UAV   /   "+("NO THERMAL DATA HERE" if no_signal_here() else ("Thermal overview   •   Visual only" if game.thermal else "RGB   •   LiDAR ground")),15,FG,true)
		return
	if game.overhead:
		overhead_ui()
		return
	if game.picking:
		pick_ui()
	elif game.book:
		notebook()
	else:
		if game.walking:
			compass()
			guide_direction()
			if game.magnified:
				panel(547,73,186,31)
				txt(640,94,"2.5×   /   F   Wide view",15,MINT,true,1)
			draw_circle(CENTRE,3,INK)
			draw_circle(CENTRE,1.6,FG)
		else:map_ui()
		first_pin=Vector2(-5000.,-5000.)
		for i in 2:pin(i)
		if game.walking:minimap()
		task()
		prompt()
	heading()
	controls()

# Project the existing walk, recent trail and comparison sites on the Junction view only.
func aerial_point(site:Vector2) -> Vector2:
	var h:float=game.ground_height(site)
	return game.camera.unproject_position(Vector3(site.x,h+.035,site.y))

func overview_trace() -> void:
	var visible_area:=Rect2(23,99,1234,488)
	var path:=PackedVector2Array()
	for site in game.route:
		var q:=aerial_point(site)
		if visible_area.has_point(q):path.append(q)
		else:
			if path.size()>1:
				draw_polyline(path,INK,4.,true)
				draw_polyline(path,MINT,1.8,true)
			path.clear()
	if path.size()>1:
		draw_polyline(path,INK,4.,true)
		draw_polyline(path,MINT,1.8,true)
	var here:=aerial_point(game.location())
	for j in 2:
		var pin_pos:=aerial_point(game.sites[j])
		if not visible_area.has_point(pin_pos) or pin_pos.distance_to(here)<30.:continue
		if game.thermal and pin_pos.x>930 and pin_pos.y<180:continue
		var col:Color=MINT if game.visits[j] else GOLD
		draw_circle(pin_pos,15,INK)
		draw_arc(pin_pos,13.,0,TAU,32,col,1.7,true)
		txt(pin_pos.x,pin_pos.y+5,"AB"[j],14,col,true,1)
	if visible_area.has_point(here):
		var dir:Vector3=game.on_foot.basis*Vector3.FORWARD
		var projected:=aerial_point(game.location()+Vector2(dir.x,dir.z).normalized())-here
		if projected.length_squared()>.001:
			player_arrow(here,-Vector2.UP.angle_to(projected))
			draw_arc(here,15.,0,TAU,32,MINT,1.,true)

func overhead_ui() -> void:
	if game.view_index==0:overview_trace()
	heading()
	var label:String=game.VIEWS[game.view_index][0]
	panel(466,18,348,62)
	txt(640,40,"VIRTUAL   /   AERIAL VIEW     0%d   OF   04" % (game.view_index+1),12,MINT,true,1)
	txt(640,65,label,20,FG,true,1)
	panel(250,612,780,88)
	txt(640,638,"Only the original 40 m tile has colours. Grey and stripes indicate no thermal data." if game.thermal else ("Mint arrow   /   Walk position     •     A and B   /   Sites     •     Logging paused" if game.view_index==0 else "Aerial photo on laser surfaces    •    Approximate coverage    •    Observation logging paused"),15,DIM,false,1)
	var x:=274
	for item in [["B","Walk"],["A / D","View"],["F","Zoom out" if game.view_zoom else "Zoom in"],["T","Switch"],["P","Map"],["H","HUD"]]:
		var w:=55 if item[0]=="A / D" else 26
		keycap(x,678,item[0],w)
		txt(x+w+8,678,item[1],15)
		x+=w+ceili(font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+49

