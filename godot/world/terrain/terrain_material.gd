class_name TerrainMaterial
extends RefCounted
## The material of the tile world, and the mesh format that it reads.
##
## The client ([TerrainView]) and the terrain editor ([TerrainWorld]) both
## draw the ground, the walls, the water, and the props with one shader,
## `terrain.gdshader`. The vertex colour is the albedo. The CUSTOM0 array of
## a mesh is its baked lamp light ([TileLights]), and the shader sends it
## out as emission. Thus a lamp lights the ground in a dark area, where the
## sun gives the albedo nothing.
##
## Until 10/18/2026, both drew with a StandardMaterial3D that took the vertex
## colour as the albedo. A StandardMaterial3D has no emission from a vertex
## array, so the lamp light needed a shader.
##
## ## Why a bake
##
## The project runs the Compatibility renderer, for the web export. There,
## at most 8 omni lights can light one mesh, and the ground of one chunk is
## one mesh of 64 by 64 tiles. Thus a street of 20 lamps gets light from 8
## of them. The bake has no limit, and it costs nothing at runtime. The few
## real lights go to the figures alone ([FigureLights]).
##
## ## The depth yield (12/18/2026)
##
## The CUSTOM1 array of a mesh is the depth yield of each vertex: 1 for a face
## that gives way to a face in its own plane, else 0. The shader moves a
## yielding vertex a little away from the camera, on its own view ray.
## `depth_yield.gdshaderinc` gives the reason and the rule. Only
## [WallMeshBuilder] writes the array, for a wall under a floor. A mesh with
## no CUSTOM1 array reads zeros.

const SHADER := preload("res://world/terrain/terrain.gdshader")

## The format flag of a mesh with a lamp array: three floats for each
## vertex, in CUSTOM0.
const LAMP_FORMAT := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

## The format flag of a mesh with a depth yield array: one float for each
## vertex, in CUSTOM1.
const YIELD_FORMAT := Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT

## The depth yield of a vertex that gives way to a face in its own plane.
const YIELD := 1.0

## The name of the tint uniform of the shader.
const TINT := "tint"


## A new material of the tile world. The game draws with the white tint.
## The editor tints a ghost plane.
static func make(tint := Color.WHITE) -> ShaderMaterial:
	var material := ShaderMaterial.new()

	material.shader = SHADER
	set_tint(material, tint)

	return material


## Change the tint of a material of [method make].
static func set_tint(material: ShaderMaterial, tint: Color) -> void:
	material.set_shader_parameter(TINT, tint)


## Add one triangle surface with a lamp array to `mesh`. `arrays` has the
## vertices, the normals, the colours, the lamp array in
## [constant Mesh.ARRAY_CUSTOM0], and maybe the depth yield array in
## [constant Mesh.ARRAY_CUSTOM1]. A surface with no vertex is not added,
## because Godot refuses an empty surface.
static func add_surface(mesh: ArrayMesh, arrays: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var format := LAMP_FORMAT

	if vertices.is_empty():
		return

	if arrays[Mesh.ARRAY_CUSTOM1] != null:
		format |= YIELD_FORMAT

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)


## The surface arrays of a mesh under construction, in the shape that
## [method add_surface] takes. `yields` is the depth yield of each vertex.
## Empty gives no CUSTOM1 array, and then no vertex yields.
static func arrays_of(vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, lamp: PackedFloat32Array,
		yields := PackedFloat32Array()) -> Array:
	var arrays := []

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = lamp

	if not yields.is_empty():
		arrays[Mesh.ARRAY_CUSTOM1] = yields

	return arrays


## The lamp colour of vertex `index` of a surface, from its arrays. For a
## test.
static func lamp_at(arrays: Array, index: int) -> Color:
	var lamp: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var at := index * 3

	return Color(lamp[at], lamp[at + 1], lamp[at + 2], 1.0)
