class_name TerrainView
extends Node3D
## The ground of the tile world: one mesh for each chunk that the client holds,
## on every plane.
##
## DESIGN-0011 section 6.6, Phase 5. The chunks come from [WorldState], which
## keeps the block around the player. This node only draws them. It builds a
## mesh for a new chunk, builds it again when the server sends a chunk again
## (after a resync), and frees the mesh of a chunk that left the block.
##
## [ChunkMeshBuilder] draws the ground, the same class that the terrain editor
## uses. Thus, what an author sees in the editor is what a player sees.
##
## The material is the one of the editor ([TerrainMaterial]): vertex colour
## from the floor type, and a rough surface. The flat shading comes from the
## mesh, which gives each triangle its own normal (DESIGN-0011 section 6.8).
##
## ## The lamp light (10/18/2026)
##
## Each build bakes the lamps that reach the chunk into its ground, its
## walls, and its props ([TileLights]). A lamp may stand in a neighbour
## chunk, so [method sync] keeps the signature of the lamps beside each
## built mesh. A chunk builds again when a neighbour arrives with a lamp
## that reaches it. The few real lights go to the figures ([FigureLights]).
##
## ## Planes (Phase 7b)
##
## Each plane stores its own absolute heights, so a plane-1 chunk draws at its
## own heights with no offset. A void tile has no triangle, so the plane below
## shows through it.
##
## ## Hide roofs (DESIGN-0013 decision 4)
##
## With "Hide roofs" on (the default, [ClientSettings]), the planes above the
## plane of the player hide only while the player is under a roof: some plane
## above has a floor that is not void on the tile of the player. A player
## outside a house sees its roof and its upper level. A player who walks in
## sees into the room. RS3 calls this rule "Selectively". The client holds
## every streamed plane, so the rule needs no server data.
##
## A plane below 0 is under the ground (11/28/2026). The ground of plane 0
## is the roof of a tunnel on plane -1. There the planes above hide with the
## setting on or off: see [method _plane_shows].
##
## A hidden plane keeps its shadow (Nick, 10/20/2026). Its meshes cast
## [constant GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]. The
## camera does not draw them, and the sun still does. Thus a room keeps the
## shade of its roof, and a player who walks in does not step into sunlight.
## When its plane shows again, each mesh of a chunk tree goes back to
## [constant GeometryInstance3D.SHADOW_CASTING_SETTING_ON]. Thus no mesh here
## may use a third setting.
##
## A chunk with a water tile also gets a "Water" child: the flat surface of
## [WaterMeshBuilder]. A chunk with a wall flag gets a "Walls" child: the slabs
## of [WallMeshBuilder]. A wall under a floor of the plane above meets that
## floor, so a chunk builds again when the chunk above it comes, goes, or
## changes. A chunk with a ladder, stairs, or a hatch gets a
## "Props" child: the plain shapes of [PropMeshBuilder], until they get art.
##
## ## Scenery
##
## A chunk object whose kind stands nothing up on the server is not an entity,
## so no `room_players` row draws it. The server names a model for such a kind
## through [method TileTables.scenery_of], and this node stands that model on the
## tile, in a "Scenery" child. The transition pad is the first. The pick
## ignores scenery, as it ignores the ground mesh: a click on the pad is a
## click on its tile.
##
## Scenery takes the policy of [method MeshResolver.resolve_scenery]: no art,
## no model. The first ask starts a fetch, and [signal MeshResolver.refreshed]
## stands the model when it arrives.
##
## ## One build for each frame
##
## One chunk mesh costs about 18 ms. Nine chunks on each of fifteen planes would
## stop the client for more than one second. Thus [method sync] only queues
## the builds, and each frame builds [constant BUILDS_PER_FRAME] of them. The
## chunk under the player builds first: its own plane first, then the nearest
## chunk. [method flush] builds the whole queue at once, for a test.

## Chunk meshes built in one frame.
const BUILDS_PER_FRAME := 1

## How much of a tile a scenery model covers. The same value as the tile props
## of the xyzgrid maps: the transition pad reads as a pad only when it reaches
## the edges of its tile.
const SCENERY_SCALE := 0.9

## The name of the scenery child of a chunk node.
const SCENERY_NODE := "Scenery"

## The name of the child that draws the primitive scenery of a chunk.
const PROPS_NODE := "Props"

const _Const := preload("res://autoload/blackout_constants.gd")

## The weights of [method _rank]. One chunk of distance weighs more than any
## plane gap, and another plane weighs more than any distance in the block.
const _RANK_DISTANCE := 100
const _RANK_OTHER_PLANE := 100000

## The world model, bound by the world pane.
var _state: WorldState

## The mesh source of the scenery, bound by the world pane. Null in a test and
## in the terrain editor: then no scenery draws.
var _meshes: MeshResolver

## Key (Vector3i: cx, cy, plane) -> the MeshInstance3D that draws it.
var _nodes := {}

## Key -> the ChunkFile that its mesh shows. A chunk that the server sends
## again is a new ChunkFile, so a changed object here means "build again".
var _built := {}

## Key -> the ChunkFile of the plane above that its walls meet, or null. A
## wall meets the floor above it (DESIGN-0013 section 6.3), so a new chunk
## above means "build again" too.
var _built_above := {}

## Key -> the signature of the lamps that its meshes bake
## ([method TileLights.signature]). A new lamp in reach means "build again".
var _built_lights := {}

## Keys to build, first key first.
var _queue: Array[Vector3i] = []

## Hide the planes above the player while the player is under a roof. A
## hidden plane keeps its shadow.
var _hide_roofs := true

## True while the player is under a roof. [method _refresh_visibility] sets
## it.
var _covered := false

var _material: ShaderMaterial


func _init() -> void:
	_material = TerrainMaterial.make()


## Draw the chunks of this model, now and each time they change.
func bind(state: WorldState) -> void:
	_state = state
	_state.chunks_changed.connect(sync)
	_state.room_changed.connect(_on_room_changed)
	sync()


## Stand scenery models on the tiles of their objects, now and on each build.
func bind_meshes(resolver: MeshResolver) -> void:
	_meshes = resolver
	_meshes.refreshed.connect(_on_art_arrived)

	for key: Vector3i in _nodes:
		_place_scenery(key)


## Hide or show the planes above the plane of the player. A hidden plane
## keeps its shadow.
func set_hide_roofs(hidden: bool) -> void:
	_hide_roofs = hidden
	_refresh_visibility()


## Make the meshes match the chunk sets: free the meshes of chunks that went,
## and queue a build for each chunk that is new or was sent again.
func sync() -> void:
	if _state == null:
		return

	var present := _present_chunks()

	for key: Vector3i in _nodes.keys():
		if not present.has(key):
			_free(key)

	_queue = _queue.filter(func(key: Vector3i) -> bool: return present.has(key))
	# A chunk above can come or go under the player.
	_refresh_visibility()

	for key: Vector3i in present:
		var above: Variant = present.get(key + Vector3i(0, 0, 1))
		var stale: bool = _built.get(key) != present[key] \
			or _built_above.get(key) != above \
			or _built_lights.get(key) != TileLights.signature(_lights_for(key))

		if stale and not _queue.has(key):
			_queue.append(key)

	_sort_queue()


## The lamps that reach the chunk of `key`, from its plane.
func _lights_for(key: Vector3i) -> Array[TileLights.Light]:
	return TileLights.collect(_state.plane_chunks(key.z), Vector2i(key.x, key.y))


## Build every queued chunk now.
func flush() -> void:
	while not _queue.is_empty():
		_build_next()


## How many chunk meshes this node draws. For a test.
func chunk_count() -> int:
	return _nodes.size()


## True while some plane above the player has a floor that is not void on the
## tile of the player. Off the tile world, false.
func under_roof() -> bool:
	if _state == null or not _state.on_tile_world():
		return false

	var cell := _state.current_cell

	for plane: int in _state.planes_held():
		if plane <= _state.current_plane:
			continue

		var plane_set := _state.plane_chunks(plane)

		if plane_set.has_tile(cell) \
				and plane_set.get_floor(cell) != _Const.TILE_VOID_FLOOR:
			return true

	return false


## The mesh node of one chunk, or null. For a test.
func chunk_node(chunk_coord: Vector2i, plane: int) -> MeshInstance3D:
	return _nodes.get(Vector3i(chunk_coord.x, chunk_coord.y, plane))


## The scenery models of one chunk, or an empty list. For a test.
func scenery_of(chunk_coord: Vector2i, plane: int) -> Array[Node]:
	var node := chunk_node(chunk_coord, plane)

	if node == null or not node.has_node(SCENERY_NODE):
		return []

	return node.get_node(SCENERY_NODE).get_children()


func _process(_delta: float) -> void:
	for _count: int in BUILDS_PER_FRAME:
		if _queue.is_empty():
			return

		_build_next()


## Key -> ChunkFile of every chunk of every plane in the model.
func _present_chunks() -> Dictionary:
	var present := {}

	for plane: int in _state.planes_held():
		var plane_set := _state.plane_chunks(plane)

		for coord: Vector2i in plane_set.chunk_coords():
			present[Vector3i(coord.x, coord.y, plane)] = plane_set.get_chunk(coord)

	return present


## The plane of the player first, then the nearest chunk.
func _sort_queue() -> void:
	var own := _state.current_plane
	var home := ChunkSet.chunk_of_tile(_state.current_cell)

	_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		var a_rank := _rank(a, own, home)
		var b_rank := _rank(b, own, home)

		return a_rank < b_rank)


## The build rank of a chunk: the lowest builds first. The plane of the
## player wins, then the nearest chunk, then the nearest plane. The plane gap
## is less than [constant _RANK_DISTANCE], so no chunk passes a nearer one.
static func _rank(key: Vector3i, own: int, home: Vector2i) -> int:
	var other_plane := 0 if key.z == own else 1
	var distance := maxi(absi(key.x - home.x), absi(key.y - home.y))

	return other_plane * _RANK_OTHER_PLANE + distance * _RANK_DISTANCE + absi(key.z - own)


func _build_next() -> void:
	var key: Vector3i = _queue.pop_front()
	var chunk := _state.plane_chunks(key.z).get_chunk(Vector2i(key.x, key.y))

	if chunk != null:
		_build(key, chunk, _chunk_above(key))


## The chunk over `key` on the plane above, or null.
func _chunk_above(key: Vector3i) -> ChunkFile:
	var above := key + Vector3i(0, 0, 1)

	if not _state.planes_held().has(above.z):
		return null

	return _state.plane_chunks(above.z).get_chunk(Vector2i(above.x, above.y))


func _build(key: Vector3i, chunk: ChunkFile, above: ChunkFile) -> void:
	_free(key)

	var node := MeshInstance3D.new()
	var lights := _lights_for(key)

	node.name = "Chunk_%d_%d_p%d" % [key.x, key.y, key.z]
	node.mesh = ChunkMeshBuilder.build(chunk, lights)
	node.material_override = _material

	# The water and the walls are children. They hide with the roof of their
	# plane, and they keep their shadow with it.
	_add_layer(node, "Water", WaterMeshBuilder.build(chunk))
	_add_layer(node, "Walls", WallMeshBuilder.build(chunk, above, false, lights))
	_add_layer(node, PROPS_NODE, PropMeshBuilder.build(chunk, lights))
	_cast_all(node, _casting(_plane_shows(key.z)))

	add_child(node)
	_nodes[key] = node
	_built[key] = chunk
	_built_above[key] = above
	_built_lights[key] = TileLights.signature(lights)
	_place_scenery(key)


## Add `mesh` as a child of a chunk node, when it has a surface.
func _add_layer(node: MeshInstance3D, layer_name: String, mesh: ArrayMesh) -> void:
	if mesh.get_surface_count() == 0:
		return

	var layer := MeshInstance3D.new()

	layer.name = layer_name
	layer.mesh = mesh
	layer.material_override = _material
	node.add_child(layer)


## Stand the scenery of one built chunk again, in a new "Scenery" child.
func _place_scenery(key: Vector3i) -> void:
	var node: Node = _nodes.get(key)

	if node == null or _meshes == null:
		return

	var old := node.get_node_or_null(SCENERY_NODE)

	if old != null:
		node.remove_child(old)
		old.queue_free()

	var holder := Node3D.new()
	var chunk: ChunkFile = _built[key]

	holder.name = SCENERY_NODE
	node.add_child(holder)

	for thing: Dictionary in chunk.objects:
		var asset_key: String = TileTables.scenery_of(thing["kind"])

		# The "Props" child draws a primitive. No model record has its key.
		if asset_key in _Const.SCENERY_PRIMITIVES:
			continue

		var model := _meshes.resolve_scenery(asset_key, thing.get("look", {}),
			scenery_seed(chunk, thing))

		if model != null:
			holder.add_child(model)
			_stand(model, chunk, thing)

	# Art can arrive while the plane hides.
	_cast_all(holder, _casting(_plane_shows(key.z)))


## The seed of the auto variant of one object: its world tile and its plane.
static func scenery_seed(chunk: ChunkFile, thing: Dictionary) -> String:
	var tile := Vector2i(chunk.cx, chunk.cy) * _Const.CHUNK_SIZE \
		+ Vector2i(thing["x"], thing["y"])

	return ObjectLook.seed_of(tile, chunk.plane)


## Put a scenery model on the ground of its tile, turned as its object. Its
## look scales it, tilts it, and nudges it (10/16/2026).
##
## A normalised model fills the unit box on its LONGEST axis only. The pad is
## far flatter than it is wide. Thus, this measures the scaled copy, to rest
## it ON the ground, not through it.
static func _stand(model: Node3D, chunk: ChunkFile, thing: Dictionary) -> void:
	var lx: int = thing["x"]
	var ly: int = thing["y"]
	var world_x := chunk.cx * _Const.CHUNK_SIZE + lx
	var world_y := chunk.cy * _Const.CHUNK_SIZE + ly
	var ground := ChunkMeshBuilder.surface_height(chunk, lx + 0.5, ly + 0.5) \
		* ChunkMeshBuilder.HEIGHT_STEP
	var look: Dictionary = thing.get("look", {})

	ObjectLook.apply(model, look, SCENERY_SCALE, model_yaw(int(thing["rotation"])))

	model.position = Vector3(world_x * ChunkMeshBuilder.TILE_SIZE,
		ground + ObjectLook.rest_lift(model),
		-world_y * ChunkMeshBuilder.TILE_SIZE) + ObjectLook.offset_of(look)


## The yaw that turns a model to face `quarter_turns`: quarter turns clockwise
## from north, the rotation of a chunk object.
##
## A served model faces +Z as it comes, as a character does (see
## [method WorldView.yaw_towards]). +Z is south, so rotation 0 is a half
## turn. Rotation 1 faces east, the yaw of a step east. A [PropMeshBuilder]
## shape and an editor marker face -Z as built, so they turn by
## `-rotation * PI / 2` and do not use this.
##
## The scenery here and each entity of [EntityPool] with a facing use this
## function. Thus, the two cannot turn a model two ways.
static func model_yaw(quarter_turns: int) -> float:
	return PI - quarter_turns * PI * 0.5


## Art for a scenery key arrived: stand it on every chunk that names it, or
## names a model that it is a variant of.
func _on_art_arrived(asset_key: String) -> void:
	for key: Vector3i in _nodes:
		var chunk: ChunkFile = _built[key]

		for thing: Dictionary in chunk.objects:
			if _meshes.redraws_for(TileTables.scenery_of(thing["kind"]), "", asset_key):
				_place_scenery(key)
				break


func _free(key: Vector3i) -> void:
	var node: Node = _nodes.get(key)

	if node != null:
		remove_child(node)
		node.queue_free()

	_nodes.erase(key)
	_built.erase(key)
	_built_above.erase(key)
	_built_lights.erase(key)


func _on_room_changed() -> void:
	_refresh_visibility()
	_sort_queue()


## Draw each plane that shows, and keep only the shadow of each plane that
## hides.
##
## Each step of the player calls this. The root of a chunk tree has the
## setting of the whole tree. Thus this skips a tree that already has the
## setting.
func _refresh_visibility() -> void:
	_covered = under_roof()

	for key: Vector3i in _nodes:
		var node: MeshInstance3D = _nodes[key]
		var casting := _casting(_plane_shows(key.z))

		if node.cast_shadow != casting:
			_cast_all(node, casting)


## False for a plane above the player while roofs hide and the player is
## under a roof. Off the tile world, every plane shows.
##
## Under the ground, the setting does not count (11/28/2026). The ground
## over a tunnel is a roof that hides the player from every camera angle.
## Thus the planes above a covered player in a tunnel always hide.
func _plane_shows(plane: int) -> bool:
	if not _covered:
		return true

	if not _hide_roofs and not _under_ground():
		return true

	return plane <= _state.current_plane


## True while the player stands on a plane below the ground.
func _under_ground() -> bool:
	return _state.on_tile_world() and _state.current_plane < _Const.TILE_GROUND_PLANE


## The shadow setting of a plane: the full draw when it shows, and the shadow
## only when it hides.
static func _casting(shows: bool) -> GeometryInstance3D.ShadowCastingSetting:
	if shows:
		return GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	return GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Give `casting` to every mesh in the tree of `node`: the chunk ground, its
## layers, and each mesh of each scenery model.
static func _cast_all(node: Node,
		casting: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = casting

	for child: Node in node.get_children():
		_cast_all(child, casting)
