extends SceneTree
# Exercise the release scripts off-tree. No tile, map or fake survey is loaded.
const WALK = preload("res://inspect.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        push_error(message)
        failures += 1

func _init() -> void:
    var g := WALK.new()
    # These two draw nodes are normally constructed by the tile loader.
    g.stems = MeshInstance3D.new()
    g.turf = MultiMeshInstance3D.new()
    var original_camera := g.camera
    var transform_at_start := original_camera.transform
    for zoom in [false, true]:
        g.set_lens(zoom)
        var lens := original_camera.fov
        for enabled in [true, false]:
            g.show_view(enabled)
            check(g.thermal == enabled, "Layer state did not switch")
            check(g.camera == original_camera, "Camera instance changed")
            check(g.camera.transform == transform_at_start, "Camera pose changed")
            check(g.camera.fov == lens, "Zoom changed")
            if enabled:
                check(not g.turf.visible and not g.stems.visible, "RGB geometry remained visible")
    # Standard colour constants exercise display logic only.
    check(g.compare(Color.WHITE, Color.BLACK) == 0, "First brighter")
    check(g.compare(Color.BLACK, Color.WHITE) == 1, "Second brighter")
    check(g.compare(Color.GRAY, Color.GRAY) == -1, "Equal brightness")
    check(g.compare(Color.TRANSPARENT, Color.WHITE) == -2, "Missing first colour")
    check(g.compare(Color.WHITE, Color.TRANSPARENT) == -2, "Missing second colour")
    for child in [g.camera, g.context, g.extension, g.surround, g.hud, g.tops, g.stems, g.turf]:
        child.free()
    g.free()
    if failures == 0:
        print("PASS: camera, zoom, layer state, display comparisons and missing colours")
    quit(0 if failures == 0 else 1)
