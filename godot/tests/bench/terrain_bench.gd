extends Node3D
## The cost of the terrain of the tile world: the chunk builds and the frames.
##
##     godot --path godot --rendering-driver opengl3 --resolution 1280x800 res://tests/bench/terrain_bench.tscn -- out=<path>
##
## It needs a renderer, so it opens a window, as `figure_crowd_bench` does.
## It reads each chunk file of the world ([method ChunkFile.world_directory]).
## It builds each chunk as [TerrainView] builds it, with the lamps that
## reach the chunk. The layers are the ground, the water, the walls with the
## chunk above, and the props. Then it stands every chunk at once, with a sun
## and its shadow. It measures the frames from fixed camera spots.
##
## Each case prints one `TERRAIN_BENCH` line of JSON. The `build` case gives
## the build time of each layer for the whole world, in milliseconds, the
## mean of [constant BUILD_PASSES] passes. It also gives the wall vertices and
## the bytes of their CUSTOM1 array, if the walls have one. Each `frame` case
## gives the mean, the median, and the worst frame time in milliseconds. It
## also gives the GPU time where the driver gives one, the draw calls, and
## the primitives.
## `out=<path>` also writes the lines to a file.
##
## The bench calls no method that the terrain code of 11/28/2026 lacks. Thus
## the same bench measures an older copy of those files, for a comparison.

const _Const := preload("res://autoload/blackout_constants.gd")

## The passes of the build case after one warm pass.
const BUILD_PASSES := 3

const WARM_FRAMES := 60
const SAMPLE_FRAMES := 300

## The tile at the middle of the house of chunk (0, 5), with its stairs to
## plane -1 and its roof on plane 1.
const HOUSE_TILE := Vector2i(54, 376)

## The orbit camera of the game: the start distance, the far limit, and the
## start pitch ([OrbitCamera]).
const START_DISTANCE := 14.0
const FAR_DISTANCE := 60.0
const START_PITCH := 0.63
const START_YAW := 0.6

## The pitch of the camera that looks down on the whole world.
const WORLD_PITCH := 1.2

## The layers of a chunk, in the order of [TerrainView].
const LAYERS := ["ground", "water", "walls", "props"]

var _camera: Camera3D
var _material: ShaderMaterial
var _chunks := {}
var _sets := {}
var _lines := PackedStringArray()


func _ready() -> void:
	var options := _options()

	# The frame time of the work, not of the screen: no vsync, no frame cap.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_material = TerrainMaterial.make()
	_build_stage()
	_read_world()
	_report("driver", {"name": RenderingServer.get_current_rendering_driver_name(),
		"method": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"chunks": _chunks.size(), "label": options.get("label", "")})
	_report("build", _measure_builds())
	_stand_world()

	var house := _world_point(HOUSE_TILE)

	_report("frame", await _measure_spot("house, start zoom", house, START_DISTANCE,
		START_PITCH))
	_report("frame", await _measure_spot("house, far zoom", house, FAR_DISTANCE,
		START_PITCH))
	_report("frame", await _measure_spot("whole world", _world_middle(),
		_world_span() * 0.9, WORLD_PITCH))
	_write(options)
	get_tree().quit(0)


## `key=value` arguments after `--`.
func _options() -> Dictionary:
	var found := {}

	for argument: String in OS.get_cmdline_user_args():
		var pair := argument.split("=", true, 1)

		if pair.size() == 2:
			found[pair[0]] = pair[1]

	return found


## Read every chunk file of the world into [member _chunks], keyed by
## (cx, cy, plane), and one [ChunkSet] for each plane into [member _sets].
func _read_world() -> void:
	var directory := ChunkFile.world_directory()

	for file_name: String in DirAccess.get_files_at(directory):
		if not ChunkFile.is_chunk_file_name(file_name):
			continue

		var chunk := ChunkFile.read_file(directory.path_join(file_name))

		if chunk.error != "":
			printerr("SKIP %s: %s" % [file_name, chunk.error])
			continue

		_chunks[Vector3i(chunk.cx, chunk.cy, chunk.plane)] = chunk

		if not _sets.has(chunk.plane):
			_sets[chunk.plane] = ChunkSet.new()

		_sets[chunk.plane].add(chunk)


## The lamps that reach the chunk of `key`, as [TerrainView] collects them.
func _lights_for(key: Vector3i) -> Array:
	return TileLights.collect(_sets[key.z], Vector2i(key.x, key.y))


## Build the meshes of one chunk: a Dictionary of layer name -> ArrayMesh.
## `times` gets the microseconds of each layer added to it.
func _build_chunk(key: Vector3i, times: Dictionary) -> Dictionary:
	var chunk: ChunkFile = _chunks[key]
	var above: ChunkFile = _chunks.get(key + Vector3i(0, 0, 1))
	var lights := _lights_for(key)
	var meshes := {}
	var start := Time.get_ticks_usec()

	meshes["ground"] = ChunkMeshBuilder.build(chunk, lights)
	_lap(times, "ground", start)
	start = Time.get_ticks_usec()
	meshes["water"] = WaterMeshBuilder.build(chunk)
	_lap(times, "water", start)
	start = Time.get_ticks_usec()
	meshes["walls"] = WallMeshBuilder.build(chunk, above, false, lights)
	_lap(times, "walls", start)
	start = Time.get_ticks_usec()
	meshes["props"] = PropMeshBuilder.build(chunk, lights)
	_lap(times, "props", start)

	return meshes


func _lap(times: Dictionary, layer: String, start: int) -> void:
	var spent := Time.get_ticks_usec() - start

	times[layer] = times.get(layer, 0) + spent
	times[layer + "_worst"] = maxi(times.get(layer + "_worst", 0), spent)


## Build the whole world one warm pass and [constant BUILD_PASSES] timed
## passes, and give the mean of each layer.
func _measure_builds() -> Dictionary:
	var times := {}
	var result := {}

	for key: Vector3i in _chunks:
		_build_chunk(key, {})

	for _pass in BUILD_PASSES:
		for key: Vector3i in _chunks:
			_build_chunk(key, times)

	for layer: String in LAYERS:
		result[layer + "_ms"] = snappedf(times[layer] / 1000.0 / BUILD_PASSES, 0.01)
		result[layer + "_worst_chunk_ms"] = snappedf(times[layer + "_worst"] / 1000.0, 0.01)

	result.merge(_wall_size())

	return result


## The vertices of the walls of the whole world, and the bytes of their
## CUSTOM1 array.
func _wall_size() -> Dictionary:
	var vertices := 0
	var custom1_bytes := 0

	for key: Vector3i in _chunks:
		var mesh: ArrayMesh = _build_chunk(key, {})["walls"]

		if mesh.get_surface_count() == 0:
			continue

		var count := mesh.surface_get_array_len(0)

		vertices += count

		if mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM1:
			custom1_bytes += count * 4

	return {"wall_vertices": vertices, "wall_custom1_bytes": custom1_bytes}


## Stand every chunk of the world, each layer as a child of its ground, as
## [TerrainView] stands them.
func _stand_world() -> void:
	for key: Vector3i in _chunks:
		var meshes := _build_chunk(key, {})
		var node := MeshInstance3D.new()

		node.mesh = meshes["ground"]
		node.material_override = _material

		for layer: String in ["water", "walls", "props"]:
			var mesh: ArrayMesh = meshes[layer]

			if mesh.get_surface_count() == 0:
				continue

			var child := MeshInstance3D.new()

			child.mesh = mesh
			child.material_override = _material
			node.add_child(child)

		add_child(node)


## Aim the camera at `target` from `distance` at `pitch`, and measure the
## frames.
func _measure_spot(spot: String, target: Vector3, distance: float,
		pitch: float) -> Dictionary:
	var back := Vector3(sin(START_YAW) * cos(pitch), sin(pitch),
		cos(START_YAW) * cos(pitch))

	_camera.global_position = target + back * distance
	_camera.look_at(target, Vector3.UP)

	for _frame in WARM_FRAMES:
		await get_tree().process_frame

	var result := await _sample()

	result["spot"] = spot

	return result


func _sample() -> Dictionary:
	var spans := PackedFloat64Array()
	var gpu := 0.0
	var viewport := get_viewport().get_viewport_rid()

	for _frame in SAMPLE_FRAMES:
		var before := Time.get_ticks_usec()

		await get_tree().process_frame
		spans.append((Time.get_ticks_usec() - before) / 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)

	spans.sort()

	var total := 0.0
	@warning_ignore("integer_division")
	var middle := SAMPLE_FRAMES / 2

	for span: float in spans:
		total += span

	return {"frame_ms": snappedf(total / SAMPLE_FRAMES, 0.001),
		"median_ms": snappedf(spans[middle], 0.001),
		"worst_ms": snappedf(spans[SAMPLE_FRAMES - 1], 0.001),
		"gpu_ms": snappedf(gpu / SAMPLE_FRAMES, 0.001),
		"draw_calls": int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))}


func _build_stage() -> void:
	var sun := DirectionalLight3D.new()
	var world := WorldEnvironment.new()
	var environment := Environment.new()

	_camera = Camera3D.new()
	add_child(_camera)
	_camera.make_current()
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.2, 0.22, 0.26)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	world.environment = environment
	add_child(world)


## The world point of the centre of a world tile, at height 0.
static func _world_point(tile: Vector2i) -> Vector3:
	return Vector3(tile.x * ChunkMeshBuilder.TILE_SIZE, 0.0,
		-tile.y * ChunkMeshBuilder.TILE_SIZE)


## The middle of the chunks of the world, at height 0.
func _world_middle() -> Vector3:
	var box := _chunk_box()
	var middle := Vector2(box.position) + Vector2(box.size) * 0.5

	return _world_point(Vector2i(middle * _Const.CHUNK_SIZE))


## The longer side of the chunks of the world, in world units.
func _world_span() -> float:
	var box := _chunk_box()

	return maxi(box.size.x, box.size.y) * _Const.CHUNK_SIZE * ChunkMeshBuilder.TILE_SIZE


## The box of the chunk coordinates of the world.
func _chunk_box() -> Rect2i:
	var box := Rect2i()
	var first := true

	for key: Vector3i in _chunks:
		var cell := Rect2i(key.x, key.y, 1, 1)

		box = cell if first else box.merge(cell)
		first = false

	return box


func _write(options: Dictionary) -> void:
	if not options.has("out"):
		return

	var file := FileAccess.open(options["out"], FileAccess.WRITE)

	file.store_string("\n".join(_lines) + "\n")
	file.close()


func _report(case: String, values: Dictionary) -> void:
	values["case"] = case

	var line := "TERRAIN_BENCH " + JSON.stringify(values)

	print(line)
	_lines.append(line)
