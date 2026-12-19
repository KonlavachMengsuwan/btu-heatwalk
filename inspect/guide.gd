extends RefCounted
# Optional navigation. The grid is built only if someone requests directions.
# All legal sample centres and solid runs come from the same verified walk mask.
var grid:AStarGrid2D
var path:=PackedVector2Array()
var goal:=Vector2.ZERO
var remaining:=0.0
var cooldown:=0.0
var last:=Vector2.ZERO
var arrived:=false

func active() -> bool:
	return path.size()>=2

func clear() -> void:
	path.clear()
	remaining=0.
	arrived=false

func cell(g,p:Vector2) -> Vector2i:
	return Vector2i(((p-g.EDGE)/g.STEP).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(g.EXT_N-1))

func prepare(g) -> void:
	if grid:return
	grid=AStarGrid2D.new()
	grid.region=Rect2i(0,0,g.EXT_N,g.EXT_N)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.jumping_enabled=true
	grid.update()
	var runs:=FileAccess.get_file_as_bytes(g.folder.path_join("blocked07.bin")).to_int32_array()
	for k in range(0,runs.size(),3):
		grid.fill_solid_region(Rect2i(runs[k],runs[k+1],runs[k+2],1),true)

func select(g,p:Vector2) -> bool:
	if not g.allowed(p):
		g.hint("Select a point on open ground")
		return false
	prepare(g)
	goal=g.EDGE+(Vector2(cell(g,p))+Vector2.ONE*.5)*g.STEP
	arrived=false
	rebuild(g)
	if active():
		g.hint("Route set   /   P to walk")
		return true
	if arrived:g.hint("Already at this point")
	else:g.hint("Route unavailable")
	return false

func rebuild(g) -> void:
	last=g.location()
	cooldown=.55
	path.clear()
	remaining=0.
	if last.distance_to(goal)<1.15:
		arrived=true
		return
	var cells:=grid.get_id_path(cell(g,last),cell(g,goal))
	if cells.size()<2:return
	# Keep every turn. Remove intermediate collinear vertices on straight sections.
	var dir:=Vector2i.ZERO
	for i in cells.size():
		var p:Vector2=g.EDGE+(Vector2(cells[i])+Vector2.ONE*.5)*g.STEP
		if i>0:
			var diff:Vector2i=cells[i]-cells[i-1]
			var next_dir:=diff.sign()
			remaining+=Vector2(diff).length()*g.STEP
			if next_dir==dir:path.remove_at(path.size()-1)
			dir=next_dir
		path.append(p)

func tick(g,delta:float) -> void:
	if not active():return
	cooldown-=delta
	var p:Vector2=g.location()
	if p.distance_to(goal)<1.15:
		clear()
		arrived=true
		g.hint("Destination reached")
	elif cooldown<=0 and p.distance_to(last)>1.3:rebuild(g)

func ahead(p:Vector2) -> Vector2:
	for q in path:
		if p.distance_to(q)>2.0:return q
	return goal

