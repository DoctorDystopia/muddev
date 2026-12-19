// The depth yield of the tile world (12/18/2026). The game shader and the
// ghost shader of the terrain editor both read this file. Thus both draw a
// wall top under a floor the same way.
//
// Two faces in one plane fight in the depth test. The rounding of the depth
// gives each pixel to one face or the other, and the pick changes as the
// camera moves. The top of a wall under the floor of the plane above lies in
// the plane of that floor. Thus the wall top flickered through the ground
// over a tunnel, and through the edge of a roof.
//
// CUSTOM1.r of a vertex is its yield: 0 draws the vertex as it is, and 1
// gives way to a face in its own plane. A yielding vertex moves away from the
// camera along its own view ray. Thus it covers the same pixels, with a
// little more depth, and the floor wins each pixel. The move grows with the
// distance, as the step of the depth buffer does. A mesh with no CUSTOM1
// array reads zeros, so nothing else moves.
//
// The whole wall yields, not the top alone. The yield scales each depth by
// one factor, so the faces of the walls keep their depth order. A top that
// yields alone lets the end face at each joint of two walls show through.
//
// The geometry does not change. A wall top lowered under the floor lets the
// sides stand above it. Each joint of two walls then shows a dark tick while
// the roof hides.

// How far a yielding vertex moves, as a share of its distance from the
// camera. Take a 24-bit depth buffer with the near plane at 0.05. Its step
// is about 0.002 at 40 units and 0.008 at 80 units. This share moves a
// vertex 0.04 and 0.08 units there: some ten depth steps.
const float DEPTH_YIELD_SHARE = 0.001;

// The clip position of `vertex`, a point of the mesh, moved by `amount` of
// the yield. An orthographic projection has 1.0 in [3][3], and a perspective
// projection has 0.0. The rays of an orthographic camera are parallel, so
// only the depth moves.
vec4 yielded_position(mat4 projection, mat4 modelview, vec3 vertex, float amount) {
	float stretch = 1.0 + amount * DEPTH_YIELD_SHARE;
	vec4 view = modelview * vec4(vertex, 1.0);

	view.xy *= mix(stretch, 1.0, projection[3][3]);
	view.z *= stretch;

	return projection * view;
}
