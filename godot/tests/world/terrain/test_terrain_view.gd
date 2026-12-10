extends Node
## Unit tests for TerrainView: the ground of the tile world follows the chunk
## set of [WorldState].
##
##     godot --headless --path godot res://tests/world/terrain/test_terrain_view.tscn
##
## Exits 0 when every case passes, 1 on the first failure.

const _Const := preload("res://autoload/blackout_constants.gd")

var _failures := 0


## A resolver with art for every key, and no fetch. The real one needs the
## served manifest.
class _FakeResolver extends MeshResolver:
	## Keys with no art yet. [method resolve_scenery] answers null for them.
	var pending := {}

	func _init() -> void:
		super(ModelRegistry.new(), "")

	func resolve_scenery(asset_key: String, _look: Dictionary = {},
			_seed: String = "") -> Node3D:
		if asset_key.is_empty() or pending.has(asset_key):
			return null

		var model := MeshInstance3D.new()
		var box := BoxMesh.new()

		box.size = Vector3(1.0, 0.2, 1.0)
		model.mesh = box
		model.name = asset_key

		return model


func _ready() -> void:
	_each_chunk_gets_one_mesh()
	_a_chunk_sent_again_is_built_again()
	_a_freed_chunk_loses_its_mesh()
	_the_mesh_is_the_mesh_of_the_builder()
	_each_plane_gets_its_own_mesh()
	_roofs_hide_the_planes_above_the_player()
	_a_player_outside_sees_the_roof()
	_walking_under_a_roof_hides_it()
	_a_hidden_roof_keeps_its_shadow()
	_the_ground_always_hides_over_a_tunnel()
	_a_climb_shows_the_plane_it_reaches()
	_the_chunk_under_the_player_builds_first()
	_a_chunk_with_walls_gets_a_walls_layer()
	_a_climb_draws_a_primitive_and_asks_for_no_model()
	_a_transition_gets_the_teleporter()
	_a_kind_with_no_scenery_stands_nothing()
	_scenery_stands_when_its_art_arrives()
	_a_model_yaw_faces_the_way_a_step_faces()

	if _failures > 0:
		printerr("FAIL: %d case(s)" % _failures)
		get_tree().quit(1)
		return

	print("PASS: terrain_view")
	get_tree().quit(0)


# ─── Cases ───────────────────────────────────────────────────────────────────

func _each_chunk_gets_one_mesh() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]

	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(1, 0)))
	view.flush()

	_expect(view.chunk_count() == 2, "two chunks give two meshes")
	view.queue_free()


func _a_chunk_sent_again_is_built_again() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]

	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	view.flush()

	var first: Node = view.get_child(0)

	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	view.flush()

	_expect(view.chunk_count() == 1, "a chunk sent again is still one mesh")
	_expect(view.get_child(0) != first, "and that mesh is new")
	view.queue_free()


func _a_freed_chunk_loses_its_mesh() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var far := Vector2i(_Const.CHUNK_STREAM_RADIUS + 2, 0)

	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(far.x, far.y)))
	view.flush()
	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})

	_expect(view.chunk_count() == 1, "a chunk past the block loses its mesh")
	view.queue_free()


func _the_mesh_is_the_mesh_of_the_builder() -> void:
	# What the author sees in the editor is what the player sees: one class
	# draws both.
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var chunk := ChunkFile.blank(0, 0)

	state.ingest(_Const.CH_TILE_CHUNK, _payload(chunk))
	view.flush()

	var node: MeshInstance3D = view.get_child(0)
	var drawn_mesh: ArrayMesh = node.mesh
	var drawn: int = drawn_mesh.surface_get_array_len(0)
	var built: int = ChunkMeshBuilder.build(chunk).surface_get_array_len(0)

	_expect(drawn == built, "the drawn ground has the vertices of the builder")
	view.queue_free()


func _each_plane_gets_its_own_mesh() -> void:
	# Phase 7b. Two chunks at one (cx, cy) on two planes are two meshes. The
	# plane-1 chunk does not replace the plane-0 chunk.
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]

	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0, 1)))
	view.flush()

	_expect(view.chunk_count() == 2, "two planes over one chunk give two meshes")
	_expect(view.chunk_node(Vector2i.ZERO, 0) != view.chunk_node(Vector2i.ZERO, 1),
		"each plane has its own node")
	view.queue_free()


func _roofs_hide_the_planes_above_the_player() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0, 1)))
	view.flush()

	_expect(_drawn(view.chunk_node(Vector2i.ZERO, 0)), "the plane of the player shows")
	_expect(not _drawn(view.chunk_node(Vector2i.ZERO, 1)),
		"the plane above hides by default")

	view.set_hide_roofs(false)

	_expect(_drawn(view.chunk_node(Vector2i.ZERO, 1)),
		"with Hide roofs off, the plane above shows")
	view.queue_free()


## DESIGN-0013 decision 4. The tile of the player is void on plane 1, so no
## roof covers the player, and the plane above shows.
func _a_player_outside_sees_the_roof() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(_roof_over(Vector2i(20, 20))))
	view.flush()

	_expect(not view.under_roof(), "a player on a void tile of plane 1 is outside")
	_expect(_drawn(view.chunk_node(Vector2i.ZERO, 1)),
		"a player outside sees the plane above")
	view.queue_free()


## A step under the roof hides the plane above. A step out shows it again.
func _walking_under_a_roof_hides_it() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var roofed := Vector2i(20, 20)

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(_roof_over(roofed)))
	view.flush()
	state.ingest(_Const.CH_ROOM_INFO, {"coords": [float(roofed.x), float(roofed.y),
		_Const.TILE_WORLD_Z]})

	_expect(view.under_roof(), "a player under the roof tile is under a roof")
	_expect(not _drawn(view.chunk_node(Vector2i.ZERO, 1)),
		"a player under a roof does not see the plane above")

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})

	_expect(_drawn(view.chunk_node(Vector2i.ZERO, 1)),
		"a step out from under the roof shows the plane above again")
	view.queue_free()


## Nick, 10/20/2026. The camera does not draw a hidden plane, but the sun
## does. Thus the room under it keeps the shade of its roof. The layers and
## the scenery of the plane cast with it, and so does art that arrives while
## it hides.
func _a_hidden_roof_keeps_its_shadow() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var resolver := _FakeResolver.new()
	var roofed := Vector2i(20, 20)
	var roof := _roof_over(roofed)
	var kind := _a_scenery_kind()
	var asset_key: String = _Const.OBJECT_KIND_SCENERY[kind]

	roof.flags[roofed.y * _Const.CHUNK_SIZE + roofed.x] |= _Const.TILE_FLAG_WALL_NORTH
	roof.objects.append({"kind": kind, "x": 2, "y": 2, "rotation": 0})
	resolver.pending[asset_key] = true
	view.bind_meshes(resolver)
	state.ingest(_Const.CH_ROOM_INFO, {"coords": [float(roofed.x), float(roofed.y),
		_Const.TILE_WORLD_Z]})
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(roof))
	view.flush()

	var upper := view.chunk_node(Vector2i.ZERO, 1)
	var walls: GeometryInstance3D = upper.get_node("Walls")

	_expect(upper.visible, "a hidden plane stays in the scene")
	_expect(_shadow_only(upper), "the ground of a hidden plane casts its shadow only")
	_expect(_shadow_only(walls), "and its walls cast their shadow only")

	resolver.pending.clear()
	resolver.refreshed.emit(asset_key)

	var scenery := view.scenery_of(Vector2i.ZERO, 1)

	_expect(scenery.size() == 1 and _shadow_only(scenery[0]),
		"art that arrives while the plane hides casts its shadow only")

	view.set_hide_roofs(false)

	_expect(_drawn(upper) and _drawn(walls) and _drawn(scenery[0]),
		"with Hide roofs off, the plane draws in full again")
	view.queue_free()
	resolver.free()


## A plane below 0 is under the ground (11/28/2026). The ground over a
## tunnel hides with "Hide roofs" on or off, or no camera shows the player.
## Under an open stairwell, a void tile of the ground, the ground shows.
func _the_ground_always_hides_over_a_tunnel() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var lower: int = _Const.TILE_GROUND_PLANE - 1
	var lower_z := WorldState.plane_z(lower)
	var well := Vector2i(20, 20)
	var ground := ChunkFile.blank(0, 0)

	ground.floor_names.append(_Const.TILE_VOID_FLOOR)
	ground.floors[well.y * _Const.CHUNK_SIZE + well.x] = 1
	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, lower_z]})
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ground))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0, lower)))
	view.flush()

	var tunnel := view.chunk_node(Vector2i.ZERO, lower)
	var surface := view.chunk_node(Vector2i.ZERO, _Const.TILE_GROUND_PLANE)

	_expect(view.under_roof(), "the ground is the roof of a tunnel")
	_expect(_drawn(tunnel), "the plane under the ground shows")
	_expect(_shadow_only(surface), "the ground over the player casts its shadow only")

	view.set_hide_roofs(false)

	_expect(_shadow_only(surface),
		"with Hide roofs off, the ground over a tunnel still hides")

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [float(well.x), float(well.y), lower_z]})

	_expect(not view.under_roof(), "a player under a void tile of the ground is in the open")
	_expect(_drawn(surface), "and the ground shows around the stairwell")

	view.set_hide_roofs(true)
	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})

	_expect(_drawn(tunnel) and _drawn(surface),
		"a player on the ground draws the plane under it too")
	view.queue_free()


## A plane-1 chunk of void and Blocked, with one roof tile at `tile`.
func _roof_over(tile: Vector2i) -> ChunkFile:
	var chunk := ChunkFile.blank(0, 0, 1)
	var size: int = _Const.CHUNK_SIZE

	chunk.floor_names = PackedStringArray([_Const.TILE_VOID_FLOOR,
		_Const.TILE_ROOF_FLOOR_TYPES[0]])
	chunk.flags.fill(_Const.TILE_FLAG_BLOCKED)
	chunk.floors[tile.y * size + tile.x] = 1

	return chunk


func _a_climb_shows_the_plane_it_reaches() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var upper_z := WorldState.plane_z(1)

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, _Const.TILE_WORLD_Z]})
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0)))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(0, 0, 1)))
	view.flush()
	state.ingest(_Const.CH_ROOM_INFO, {"coords": [5.0, 5.0, upper_z]})

	_expect(_drawn(view.chunk_node(Vector2i.ZERO, 1)), "a climb shows plane 1")
	_expect(_drawn(view.chunk_node(Vector2i.ZERO, 0)), "and the ground below")
	view.queue_free()


func _the_chunk_under_the_player_builds_first() -> void:
	# One build for each frame. The chunk under the player, on its plane,
	# must not wait behind the other planes.
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var home := Vector2i(1, 1) * _Const.CHUNK_SIZE + Vector2i(5, 5)

	state.ingest(_Const.CH_ROOM_INFO, {"coords": [float(home.x), float(home.y),
		WorldState.plane_z(1)]})

	for plane: int in [0, 1]:
		for coord: Vector2i in WorldState.block_of(home):
			state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(coord.x,
				coord.y, plane)))

	_expect(view.chunk_count() == 0, "nothing builds before a frame")

	view._process(0.0)

	_expect(view.chunk_count() == TerrainView.BUILDS_PER_FRAME,
		"one frame builds one chunk")
	_expect(view.chunk_node(Vector2i(1, 1), 1) != null,
		"the first is the chunk under the player, on its plane")
	view.queue_free()


func _a_chunk_with_walls_gets_a_walls_layer() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var walled := ChunkFile.blank(0, 0)

	walled.flags[3] = _Const.TILE_FLAG_WALL_NORTH
	state.ingest(_Const.CH_TILE_CHUNK, _payload(walled))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(1, 0)))
	view.flush()

	_expect(view.chunk_node(Vector2i(0, 0), 0).has_node("Walls"),
		"a chunk with a wall flag draws its walls")

	# DESIGN-0013 section 6.3: the walls meet the floor above. A chunk above
	# that arrives later builds the chunk under it again.
	var first: Node = view.chunk_node(Vector2i(0, 0), 0)
	var above := ChunkFile.blank(0, 0, 1)

	state.ingest(_Const.CH_TILE_CHUNK, _payload(above))
	view.flush()

	_expect(view.chunk_node(Vector2i(0, 0), 0) != first,
		"the chunk above builds the walls under it again")
	_expect(not view.chunk_node(Vector2i(1, 0), 0).has_node("Walls"),
		"a chunk with no wall has no walls layer")
	view.queue_free()


func _a_climb_draws_a_primitive_and_asks_for_no_model() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var resolver := _FakeResolver.new()
	var climbing := ChunkFile.blank(0, 0)

	climbing.objects.append({"kind": _a_primitive_kind(), "x": 3, "y": 3,
		"rotation": 2})
	view.bind_meshes(resolver)
	state.ingest(_Const.CH_TILE_CHUNK, _payload(climbing))
	state.ingest(_Const.CH_TILE_CHUNK, _payload(ChunkFile.blank(1, 0)))
	view.flush()

	_expect(view.chunk_node(Vector2i(0, 0), 0).has_node(TerrainView.PROPS_NODE),
		"a chunk with a climb draws its primitive")
	_expect(not view.chunk_node(Vector2i(1, 0), 0).has_node(TerrainView.PROPS_NODE),
		"a chunk with no primitive has no props layer")
	# The fake resolver has art for every key. A model here would draw the
	# climb two times.
	_expect(view.scenery_of(Vector2i.ZERO, 0).is_empty(),
		"a primitive asks the resolver for no model")
	view.queue_free()
	resolver.free()


func _a_transition_gets_the_teleporter() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var resolver := _FakeResolver.new()
	var chunk := ChunkFile.blank(0, 0)
	var kind := _a_scenery_kind()

	chunk.objects.append({"kind": kind, "x": 4, "y": 6, "rotation": 1})
	view.bind_meshes(resolver)
	state.ingest(_Const.CH_TILE_CHUNK, _payload(chunk))
	view.flush()

	var scenery := view.scenery_of(Vector2i.ZERO, 0)

	_expect(scenery.size() == 1, "a transition stands one scenery model")

	if scenery.size() == 1:
		var model: Node3D = scenery[0]

		_expect(model.name == _Const.OBJECT_KIND_SCENERY[kind],
			"the model is the one that the server names")
		_expect(is_equal_approx(model.position.x, 4.0)
				and is_equal_approx(model.position.z, -6.0),
			"it stands on the centre of its tile")
		_expect(model.position.y > 0.0, "it rests on the ground, not through it")
		_expect(is_equal_approx(model.rotation.y, TerrainView.model_yaw(1)),
			"it turns by the rotation of its object")

	view.queue_free()
	resolver.free()


func _a_kind_with_no_scenery_stands_nothing() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var resolver := _FakeResolver.new()
	var chunk := ChunkFile.blank(0, 0)

	chunk.objects.append({"kind": "respawn_point", "x": 1, "y": 1, "rotation": 0})
	view.bind_meshes(resolver)
	state.ingest(_Const.CH_TILE_CHUNK, _payload(chunk))
	view.flush()

	_expect(view.scenery_of(Vector2i.ZERO, 0).is_empty(),
		"a kind with no scenery row stands nothing")
	view.queue_free()
	resolver.free()


func _scenery_stands_when_its_art_arrives() -> void:
	var fixture := _bound()
	var state: WorldState = fixture[0]
	var view: TerrainView = fixture[1]
	var resolver := _FakeResolver.new()
	var chunk := ChunkFile.blank(0, 0)
	var kind := _a_scenery_kind()
	var asset_key: String = _Const.OBJECT_KIND_SCENERY[kind]

	resolver.pending[asset_key] = true
	chunk.objects.append({"kind": kind, "x": 2, "y": 2, "rotation": 0})
	view.bind_meshes(resolver)
	state.ingest(_Const.CH_TILE_CHUNK, _payload(chunk))
	view.flush()

	_expect(view.scenery_of(Vector2i.ZERO, 0).is_empty(),
		"no art yet, no model")

	resolver.pending.clear()
	resolver.refreshed.emit(asset_key)

	_expect(view.scenery_of(Vector2i.ZERO, 0).size() == 1,
		"the model stands when its art arrives")
	view.queue_free()
	resolver.free()


# ─── Private helpers ─────────────────────────────────────────────────────────

## The first kind whose scenery is a primitive.
func _a_primitive_kind() -> String:
	for kind: String in _Const.OBJECT_KIND_SCENERY:
		if _Const.OBJECT_KIND_SCENERY[kind] in _Const.SCENERY_PRIMITIVES:
			return kind

	_expect(false, "some kind shows a primitive")

	return ""


## The first transition kind that names a scenery model.
func _a_scenery_kind() -> String:
	for kind: String in _Const.OBJECT_KIND_SCENERY:
		if _Const.OBJECT_KINDS[kind] == _Const.OBJECT_CATEGORY_TRANSITION:
			return kind

	return ""

## A new state and a view bound to it, in the tree.
func _bound() -> Array:
	var state := WorldState.new()
	var view := TerrainView.new()

	add_child(view)
	view.bind(state)

	return [state, view]


## True when the camera draws `node`. A hidden plane stays in the scene and
## casts its shadow only.
func _drawn(node: GeometryInstance3D) -> bool:
	return node.visible and not _shadow_only(node)


func _shadow_only(node: GeometryInstance3D) -> bool:
	return node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _payload(chunk: ChunkFile) -> Dictionary:
	return {"chunk_file": JSON.parse_string(chunk.to_text())}


func _expect(passed: bool, what: String) -> void:
	if passed:
		print("  ok   %s" % what)
		return

	_failures += 1
	printerr("  FAIL %s" % what)


## Rotation 0 faces north, and each quarter turn goes clockwise from above. A
## served model faces +Z, as a walking figure does, so each rotation must give
## the yaw of a step in its direction.
func _a_model_yaw_faces_the_way_a_step_faces() -> void:
	var steps := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]

	for rotation: int in _Const.CHUNK_ROTATION_COUNT:
		var step_yaw := WorldView.yaw_towards(Vector2i.ZERO, steps[rotation], 0.0)

		_expect(is_equal_approx(TerrainView.model_yaw(rotation), step_yaw),
			"rotation %d faces the way a step %s faces" % [rotation, steps[rotation]])
