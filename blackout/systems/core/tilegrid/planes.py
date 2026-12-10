"""
GNU License or generic module header.
Author: Nick Hobar
Creation date: 09/26/2026
Description: The room Z of each plane of the tile world, and the plane of a
             room Z.

Why a Z for each plane
----------------------
DESIGN-0011 Phase 7. A tile room carries the three xyzgrid tags. The Z tag of
plane 0 is the world name, `tile_world`, as it was before planes. Each other
plane p gets `tile_world_p<p>`. A plane under the ground has a minus sign in
its Z: plane -1 gets `tile_world_p-1` (11/28/2026). Thus:

- No room of plane 0 needed a migration.
- A different plane is a different Z. Reach and sight already refuse a
  different Z, so no shot crosses planes.
- Each plane has its own pool, `<plane Z>_pool`, which no plane Z matches.

This module holds no Evennia import, so any reader of a Z can use it.
"""

from . import constants as const


# ─── Private module globals ──────────────────────────────────────────────────

# World name -> {room Z -> plane}, for `plane_of_z`. Filled on the first ask.
_PLANE_OF_Z: dict = {}


# ─── Public routines ─────────────────────────────────────────────────────────

def all_planes() -> range:
    """Return every plane number, the lowest first: PLANE_MIN to PLANE_MAX."""
    return range(const.PLANE_MIN, const.PLANE_MAX + 1)


def is_plane(plane) -> bool:
    """Return True if `plane` is a plane number of the tile world."""
    return const.PLANE_MIN <= plane <= const.PLANE_MAX


def plane_z(plane: int, world_z: str = const.WORLD_Z) -> str:
    """Return the room Z of a plane of the world."""
    if plane == const.GROUND_PLANE:
        return world_z

    return const.PLANE_Z_TEMPLATE.format(world=world_z, plane=plane)


def plane_of_z(z, world_z: str = const.WORLD_Z):
    """
    Purpose: Return the plane of a room Z, or None for a Z that is not a
             plane of this world.

    Entry:
        z       - a room Z tag value. Any value, None too.
        world_z - the name of the world.

    Exit/Returns:
        An int from PLANE_MIN to PLANE_MAX, or None. A pool Z gives None:
        a pooled room is on no plane.

    Module Globals:
        _PLANE_OF_Z read and filled.

    Methodology:
        Read the Z in a table of the Z of each plane. The table cannot
        accept a Z that plane_z never makes, as a parse can. Each world name
        gets its table one time, because the statefeed asks for each entity
        that it draws.

    Notes/References:
        `world/tile_travel.on_tile_world` and every reader of `room.xyz`
        on the tile world call this.

    Author: Nick Hobar
    Creation date: 09/26/2026
    """
    table = _PLANE_OF_Z.get(world_z)

    if table is None:
        table = {plane_z(plane, world_z): plane for plane in all_planes()}
        _PLANE_OF_Z[world_z] = table

    # A Z that does not hash is the Z of no plane.
    if not isinstance(z, str):
        return None

    return table.get(z)
