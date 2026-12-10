"""
GNU License or generic module header.
Author: Nick Hobar
Creation date: 09/24/2026
Description: The chunk file: read it, check it, and write it in the one
             canonical layout.

DESIGN-0011 section 6.2. One file holds every fact about one chunk on one
plane. The Godot editor (Phase 3) writes it, and the server reads it. Nothing
copies it. `godot/world/terrain/chunk_file.gd` is the GDScript twin of this
module, and the parity test holds the two to the same answers.

The layout, format 1
--------------------
A JSON object with these keys, in this order::

    format       1
    chunk        [cx, cy], global chunk coordinates
    plane        PLANE_MIN to PLANE_MAX. Plane 0 is the ground
    size         CHUNK_SIZE
    floor_names  the floor types. `floors` holds indexes into this list
    area_names   the areas. `areas` holds indexes into this list
    heights      CORNERS_PER_SIDE rows of CORNERS_PER_SIDE corner heights
    floors       CHUNK_SIZE rows of CHUNK_SIZE floor indexes
    flags        CHUNK_SIZE rows of CHUNK_SIZE walk flag ints
    areas        CHUNK_SIZE rows of CHUNK_SIZE area indexes
    objects      [{"kind", "x", "y", "rotation"}, ...]. An object may also
                 have "text": the words of a signpost (09/27/2026). It may
                 also have "look": the variant, the scale, the tilt, and
                 the nudge of that one placement (10/16/2026). It may also
                 have "spawn": the item of an item spawn (10/21/2026)

An object without text writes the same bytes as before the text key, so no
file of format 1 needed a rewrite. The text follows CHUNK_TEXT_PATTERN, so no
text needs a JSON escape, as for a name.

The look (10/16/2026)
---------------------
A `look` is a table with at most the keys of LOOK_KEYS, in that order::

    variant   "*", or the asset key of a variant of the model of the kind
    scale     an int in LOOK_SCALE_MIN..LOOK_SCALE_MAX, percent. Not 100
    turn      [x, y, z] ints in degrees, each in -LOOK_TURN_MAX..LOOK_TURN_MAX.
              Not all zero
    offset    [x, y, z] ints in hundredths of a tile, each in
              -LOOK_OFFSET_MAX..LOOK_OFFSET_MAX. Not all zero

The reader refuses an empty look, a key at its default, and an unknown key.
Thus, each object has one text, as with the text key. `look_problem` holds
the rule. The statefeed asks it before it sends a look. The server reads no
value of a look for a rule. It stores the look. The tile sync gives it to
the entity that the object stands up.

The spawn (10/21/2026)
----------------------
A `spawn` is a table with the keys of SPAWN_KEYS, in that order::

    item      the ItemDef key of the item that lies on the tile. Required
    quantity  [low, high] ints, in SPAWN_QUANTITY_UNIT..SPAWN_QUANTITY_MAX,
              low first. Not [1, 1]. Each new item rolls in the range
    respawn   an int in SPAWN_RESPAWN_MIN..SPAWN_RESPAWN_MAX: the ticks from
              the time the item leaves the tile to the next item. Required

The reader refuses an unknown key, a missing key, and a quantity at its
default, as for a look. `spawn_problem` holds the rule. The reader does not
know the items. `world/tile_checks.py` checks that the item exists, and that
a range of more than one is on an item that stacks. The writer writes the
spawn key last.

Format 2: the wall styles (10/09/2026)
--------------------------------------
Format 2 adds two keys after `areas` (DESIGN-0013 section 6.4)::

    wall_names   the wall styles. `walls` holds indexes into this list
    walls        CHUNK_SIZE rows of CHUNK_SIZE wall style indexes

A reader accepts format 1 and format 2. A format 1 file reads as
DEFAULT_WALL_STYLE on every tile. The writer writes format 1 when every tile
has DEFAULT_WALL_STYLE. It writes format 2 when one tile has another style.
Thus, no file of format 1 needed a rewrite. A reader refuses a format 2 file
whose every tile has DEFAULT_WALL_STYLE. Thus, each chunk has one canonical
text.

Row 0 is the south edge (y = 0), and item 0 of a row is the west edge. That is
the order of the lists in memory, so no reader flips an axis. An object stands
at LOCAL coordinates, 0 to CHUNK_SIZE - 1, as an OSRS object does in its map
square. Thus, a chunk that moves keeps its objects in place.

The canonical layout
--------------------
`to_text` writes one row on each line, so a git diff shows the rows that an
author changed. The GDScript writer writes the same bytes, and a test in each
language reads each fixture and writes it back byte for byte. Names are
limited to CHUNK_NAME_PATTERN, so no name needs an escape.

Strict on purpose
-----------------
A reader refuses an unknown key, a missing key, a flag bit that no reader
knows, and an index past the end of its name list. A chunk file that one
reader accepts and the other refuses is the bug that the parity test exists
for. A strict rule is easy to make the same in two languages.

An integral float, for example 3.0, counts as an int. GDScript's JSON parser
returns every number as a float, so it cannot tell 3 from 3.0. The Python
reader accepts both, so that the two readers agree.
"""

import hashlib
import json
import os
import re
from dataclasses import dataclass, field

from . import constants as const
from .grid import Chunk, TileGrid


# ─── Public constant definitions ─────────────────────────────────────────────

# The keys of a chunk file of format 2, in the order that the writer writes
# them.
CHUNK_FILE_KEYS: tuple = ("format", "chunk", "plane", "size", "floor_names",
                          "area_names", "heights", "floors", "flags", "areas",
                          "wall_names", "walls", "objects")

# The two keys of the wall style layer. A file of format 1 has neither.
WALL_STYLE_KEYS: tuple = ("wall_names", "walls")

# The keys of a chunk file of format 1.
PLAIN_WALL_FILE_KEYS: tuple = tuple(key for key in CHUNK_FILE_KEYS
                                    if key not in WALL_STYLE_KEYS)

# The keys of one object, in the order that the writer writes them.
OBJECT_KEYS: tuple = ("kind", "x", "y", "rotation")

# The key of the optional text of an object. The writer writes it after the
# four keys, and only when the text is not empty.
OBJECT_TEXT_KEY: str = "text"

# The key of the optional look of an object. The writer writes it last, and
# only when the look holds a key. The name lives in the constants, because
# the client reads it off the statefeed too.
OBJECT_LOOK_KEY: str = const.OBJECT_LOOK_KEY

# The key of the optional spawn of an object. The writer writes it last, and
# only for an object with a spawn.
OBJECT_SPAWN_KEY: str = const.OBJECT_SPAWN_KEY

# The three optional keys of an object, in the order that the writer writes
# them.
OBJECT_OPTIONAL_KEYS: tuple = (OBJECT_TEXT_KEY, OBJECT_LOOK_KEY,
                               OBJECT_SPAWN_KEY)


# ─── Private constant definitions ────────────────────────────────────────────

# Use `fullmatch` with these, never `match`. A `$` also matches before a last
# "\n". Thus, `match` takes "sand\n". The writer then puts a raw line break
# in a JSON string. `ChunkFile._whole_match` is the GDScript twin.
_NAME_RE = re.compile(const.CHUNK_NAME_PATTERN)
_TEXT_RE = re.compile(const.CHUNK_TEXT_PATTERN)

# The file name, as a pattern, for `load_directory`. The plane takes a minus
# sign, as the chunk coordinates do: `chunk_0_0_p-1.json` is plane -1.
_FILE_NAME_RE = re.compile(r"^chunk_(-?\d+)_(-?\d+)_p(-?\d+)\.json$")

_INDENT = "  "
_ROW_INDENT = "    "


# ─── Public classes ──────────────────────────────────────────────────────────

class ChunkFileError(ValueError):
    """A chunk file that follows neither format 1 nor format 2."""


@dataclass
class ChunkObject:
    """
    One placed object, at local tile coordinates. The `text` is the words of
    a signpost, or "" for an object that carries none. The `look` is the
    table of the module docstring, or {} for an object that draws the base
    model as it comes. The `spawn` is the spawn table of an item spawn, or
    {} for every other object.
    """

    kind: str
    x: int
    y: int
    rotation: int = 0
    text: str = ""
    look: dict = field(default_factory=dict)
    spawn: dict = field(default_factory=dict)


@dataclass
class ChunkFile:
    """
    Every fact in one chunk file. The grids are flat lists, row 0 first, in
    the same order as `grid.Chunk`.

    The wall style layer comes last, after `objects`, and has a default:
    DEFAULT_WALL_STYLE on every tile. Thus, a caller that builds a chunk with
    no wall style gets a file of format 1.
    """

    cx: int
    cy: int
    plane: int
    floor_names: list
    area_names: list
    heights: list
    floors: list
    flags: list
    areas: list
    objects: list = field(default_factory=list)
    wall_names: list = field(
        default_factory=lambda: [const.DEFAULT_WALL_STYLE])
    walls: list = field(
        default_factory=lambda: [0] * (const.CHUNK_SIZE * const.CHUNK_SIZE))

    def to_chunk(self) -> Chunk:
        """Return the grid.Chunk of this file. The lists are copied."""
        return Chunk(self.cx, self.cy, heights=list(self.heights),
                     floors=list(self.floors), flags=list(self.flags))

    def corner_heights(self, lx: int, ly: int) -> tuple:
        """Return (southwest, southeast, northwest, northeast) of a tile."""
        side = const.CORNERS_PER_SIDE
        south = ly * side + lx
        north = south + side
        heights = self.heights

        return (heights[south], heights[south + 1],
                heights[north], heights[north + 1])

    def tile_height(self, lx: int, ly: int) -> int:
        """Return the gameplay height of a tile: its lowest corner."""
        corners = self.corner_heights(lx, ly)
        lowest = min(corners)

        return lowest

    def floor_name(self, lx: int, ly: int) -> str:
        """Return the floor type name of a local tile."""
        index = self.floors[ly * const.CHUNK_SIZE + lx]

        return self.floor_names[index]

    def area_name(self, lx: int, ly: int) -> str:
        """Return the area name of a local tile."""
        index = self.areas[ly * const.CHUNK_SIZE + lx]

        return self.area_names[index]

    def wall_style_name(self, lx: int, ly: int) -> str:
        """Return the wall style name of a local tile."""
        index = self.walls[ly * const.CHUNK_SIZE + lx]

        return self.wall_names[index]

    def has_wall_styles(self) -> bool:
        """
        Return True if a tile has a wall style other than DEFAULT_WALL_STYLE.
        The writer then writes format 2.
        """
        used = {self.wall_names[index] for index in set(self.walls)}
        used.discard(const.DEFAULT_WALL_STYLE)

        return bool(used)

    def global_objects(self) -> list:
        """
        Return (kind, x, y, rotation) of each object, at world tiles. The
        text is not in the tuple. `global_texts` gives it.
        """
        origin_x = self.cx * const.CHUNK_SIZE
        origin_y = self.cy * const.CHUNK_SIZE
        placed = []

        for thing in self.objects:
            placed.append((thing.kind, origin_x + thing.x, origin_y + thing.y,
                           thing.rotation))

        return placed

    def global_texts(self) -> list:
        """Return (kind, x, y, text) of each object, at world tiles."""
        origin_x = self.cx * const.CHUNK_SIZE
        origin_y = self.cy * const.CHUNK_SIZE
        placed = []

        for thing in self.objects:
            placed.append((thing.kind, origin_x + thing.x, origin_y + thing.y,
                           thing.text))

        return placed

    def global_spawns(self) -> list:
        """Return (kind, x, y, spawn) of each object, at world tiles."""
        origin_x = self.cx * const.CHUNK_SIZE
        origin_y = self.cy * const.CHUNK_SIZE
        placed = []

        for thing in self.objects:
            placed.append((thing.kind, origin_x + thing.x, origin_y + thing.y,
                           thing.spawn))

        return placed

    def file_name(self) -> str:
        """Return the file name that this chunk must have."""
        return chunk_file_name(self.cx, self.cy, self.plane)


# ─── Private helper routines ─────────────────────────────────────────────────

def _fail(message: str, *args) -> None:
    raise ChunkFileError(message % args)


def _as_int(value, what: str) -> int:
    """Return `value` as an int, or refuse it. An integral float counts."""
    if isinstance(value, bool):
        _fail("%s must be an integer, not %r", what, value)

    if isinstance(value, float) and value.is_integer():
        return int(value)

    if not isinstance(value, int):
        _fail("%s must be an integer, not %r", what, value)

    return value


def _int_in(value, low: int, high: int, what: str) -> int:
    """Return `value` as an int in low..high, or refuse it."""
    number = _as_int(value, what)

    if number < low or number > high:
        _fail("%s is %d, outside %d..%d", what, number, low, high)

    return number


def _names(value, what: str) -> list:
    """Return a checked list of unique names, or refuse it."""
    if not isinstance(value, list) or not value:
        _fail("%s must be a list with at least one name", what)

    for name in value:
        if not isinstance(name, str) or not _NAME_RE.fullmatch(name):
            _fail("%s holds %r, which does not match %s", what, name,
                  const.CHUNK_NAME_PATTERN)

    if len(set(value)) != len(value):
        _fail("%s holds a name two times", what)

    return list(value)


def _grid(value, side: int, low: int, high: int, what: str) -> list:
    """Return `side` rows of `side` ints in low..high as one flat list."""
    if not isinstance(value, list) or len(value) != side:
        _fail("%s must hold %d rows", what, side)

    flat = []

    for row_index, row in enumerate(value):
        if not isinstance(row, list) or len(row) != side:
            _fail("%s row %d must hold %d values", what, row_index, side)

        for column, item in enumerate(row):
            label = "%s[%d][%d]" % (what, row_index, column)
            flat.append(_int_in(item, low, high, label))

    return flat


def _flags(value) -> list:
    """Return the flag grid, and refuse a bit that no reader knows."""
    size = const.CHUNK_SIZE
    flat = _grid(value, size, 0, const.FLAGS_ALL, "flags")

    for index, bits in enumerate(flat):
        if bits & ~const.FLAGS_ALL:
            _fail("flags tile %d holds an unknown bit", index)

    return flat


def _objects(value) -> list:
    """Return the checked objects, or refuse them."""
    if not isinstance(value, list):
        _fail("objects must be a list")

    last = const.CHUNK_SIZE - 1
    found = []

    for index, item in enumerate(value):
        if not isinstance(item, dict) or not _has_object_keys(item):
            _fail("object %d must have exactly the keys %s, and may have %s",
                  index, ", ".join(OBJECT_KEYS),
                  " and ".join(OBJECT_OPTIONAL_KEYS))

        kind = item["kind"]

        if not isinstance(kind, str) or not _NAME_RE.fullmatch(kind):
            _fail("object %d has the kind %r", index, kind)

        found.append(ChunkObject(
            kind=kind,
            x=_int_in(item["x"], 0, last, "object %d x" % index),
            y=_int_in(item["y"], 0, last, "object %d y" % index),
            rotation=_int_in(item["rotation"], 0, const.ROTATION_COUNT - 1,
                             "object %d rotation" % index),
            text=_object_text_value(item, index),
            look=_object_look_value(item, index),
            spawn=_object_spawn_value(item, index)))

    return found


def _has_object_keys(item: dict) -> bool:
    """
    Return True if an object has OBJECT_KEYS, and at most the optional keys
    too.
    """
    keys = set(item) - set(OBJECT_OPTIONAL_KEYS)

    return keys == set(OBJECT_KEYS)


def _object_look_value(item: dict, index: int) -> dict:
    """
    Return the look of an object, or {}. A look key that is present must
    pass `look_problem`. The GDScript `_object_look` has the same rule.
    """
    if OBJECT_LOOK_KEY not in item:
        return {}

    problem = look_problem(item[OBJECT_LOOK_KEY])

    if problem:
        _fail("object %d look: %s", index, problem)

    return normal_look(item[OBJECT_LOOK_KEY])


def _object_spawn_value(item: dict, index: int) -> dict:
    """
    Return the spawn of an object, or {}. A spawn key that is present must
    pass `spawn_problem`. The GDScript `_object_spawn` has the same rule.
    """
    if OBJECT_SPAWN_KEY not in item:
        return {}

    problem = spawn_problem(item[OBJECT_SPAWN_KEY])

    if problem:
        _fail("object %d spawn: %s", index, problem)

    return normal_spawn(item[OBJECT_SPAWN_KEY])


def _int_or_none(value):
    """Return `value` as an int, as `_as_int` does, or None."""
    try:
        return _as_int(value, "look")
    except ChunkFileError:
        return None


def _quantity_problem(value) -> str:
    """
    Return why `value` is no quantity of a spawn, or "". A quantity is
    [low, high] in SPAWN_QUANTITY_UNIT..SPAWN_QUANTITY_MAX, low first. One
    unit is the default, and the default is refused.
    """
    if not isinstance(value, list) or len(value) != const.SPAWN_QUANTITY_BOUNDS:
        return "the quantity must be [low, high]"

    numbers = [_int_or_none(item) for item in value]

    if any(number is None for number in numbers):
        return "the quantity must hold two integers"

    low, high = numbers

    if low < const.SPAWN_QUANTITY_UNIT or high > const.SPAWN_QUANTITY_MAX \
            or low > high:
        return "the quantity must stay in %d..%d, low first" % (
            const.SPAWN_QUANTITY_UNIT, const.SPAWN_QUANTITY_MAX)

    if high == const.SPAWN_QUANTITY_UNIT:
        return "a quantity of one is the default. Leave the key out"

    return ""


def _respawn_problem(value) -> str:
    """Return why `value` is no respawn of a spawn, or ""."""
    number = _int_or_none(value)

    if number is None:
        return "the respawn must be an integer"

    if number < const.SPAWN_RESPAWN_MIN or number > const.SPAWN_RESPAWN_MAX:
        return "the respawn must stay in %d..%d ticks" % (
            const.SPAWN_RESPAWN_MIN, const.SPAWN_RESPAWN_MAX)

    return ""


def _axes_problem(value, limit: int, what: str) -> str:
    """
    Return why `value` is no [x, y, z] of ints in -limit..limit, or "". All
    zeros is the default, and the default is refused.
    """
    if not isinstance(value, list) or len(value) != const.LOOK_AXES:
        return "%s must be [x, y, z]" % what

    numbers = [_int_or_none(item) for item in value]

    if any(number is None for number in numbers):
        return "%s must hold three integers" % what

    if any(abs(number) > limit for number in numbers):
        return "%s must stay in -%d..%d" % (what, limit, limit)

    if not any(numbers):
        return "%s of zeros is the default. Leave the key out" % what

    return ""


def _variant_problem(value) -> str:
    """Return why `value` is no variant of a look, or ""."""
    if not isinstance(value, str):
        return "the variant must be a string"

    if value == const.LOOK_VARIANT_ANY or _NAME_RE.fullmatch(value):
        return ""

    return "the variant %r is neither %s nor a name" % (
        value, const.LOOK_VARIANT_ANY)


def _scale_problem(value) -> str:
    """Return why `value` is no scale of a look, or ""."""
    number = _int_or_none(value)

    if number is None:
        return "the scale must be an integer"

    if number < const.LOOK_SCALE_MIN or number > const.LOOK_SCALE_MAX:
        return "the scale must stay in %d..%d" % (const.LOOK_SCALE_MIN,
                                                  const.LOOK_SCALE_MAX)

    if number == const.LOOK_SCALE_UNIT:
        return "a scale of %d is the default. Leave the key out" % number

    return ""


def _object_text_value(item: dict, index: int) -> str:
    """
    Return the text of an object, or "". A text key that is present must
    hold one line that matches CHUNK_TEXT_PATTERN, at most
    CHUNK_TEXT_MAX_CHARS long. An empty text is refused, so each object has
    one canonical form: no key.
    """
    if OBJECT_TEXT_KEY not in item:
        return ""

    text = item[OBJECT_TEXT_KEY]

    if not isinstance(text, str) or not _TEXT_RE.fullmatch(text):
        _fail("object %d has the text %r, which does not match %s", index,
              text, const.CHUNK_TEXT_PATTERN)

    if len(text) > const.CHUNK_TEXT_MAX_CHARS:
        _fail("object %d text is %d characters, more than %d", index,
              len(text), const.CHUNK_TEXT_MAX_CHARS)

    return text


def _expected_keys(data: dict) -> set:
    """
    Return the keys that `data` must have. A file of CHUNK_FORMAT_VERSION
    must have the keys of format 2. Any other file must have the keys of
    format 1, and a file with another format then fails the format check.
    """
    if data.get("format") == const.CHUNK_FORMAT_VERSION:
        return set(CHUNK_FILE_KEYS)

    return set(PLAIN_WALL_FILE_KEYS)


def _header(data: dict) -> tuple:
    """
    Check the keys and the scalar fields. Return (cx, cy, plane, format).
    """
    if not isinstance(data, dict):
        _fail("a chunk file must hold one JSON object")

    keys = set(data)
    expected = _expected_keys(data)

    if keys != expected:
        missing = sorted(expected - keys)
        unknown = sorted(keys - expected)
        _fail("keys wrong: missing %s, unknown %s", missing, unknown)

    version = _as_int(data["format"], "format")

    if version not in (const.CHUNK_FORMAT_PLAIN_WALLS,
                       const.CHUNK_FORMAT_VERSION):
        _fail("format %d is not %d or %d", version,
              const.CHUNK_FORMAT_PLAIN_WALLS, const.CHUNK_FORMAT_VERSION)

    size = _as_int(data["size"], "size")

    if size != const.CHUNK_SIZE:
        _fail("size %d is not %d", size, const.CHUNK_SIZE)

    chunk = data["chunk"]

    if not isinstance(chunk, list) or len(chunk) != 2:
        _fail("chunk must be [cx, cy]")

    cx = _as_int(chunk[0], "chunk x")
    cy = _as_int(chunk[1], "chunk y")
    plane = _int_in(data["plane"], const.PLANE_MIN, const.PLANE_MAX, "plane")

    return cx, cy, plane, version


def _wall_layer(data: dict, version: int) -> tuple:
    """
    Return (wall_names, walls) of a checked file. A file of format 1 gives
    DEFAULT_WALL_STYLE on every tile. A file of format 2 must give one tile
    another style, so each chunk has one canonical text.
    """
    size = const.CHUNK_SIZE

    if version == const.CHUNK_FORMAT_PLAIN_WALLS:
        return [const.DEFAULT_WALL_STYLE], [0] * (size * size)

    wall_names = _names(data["wall_names"], "wall_names")
    walls = _grid(data["walls"], size, 0, len(wall_names) - 1, "walls")
    used = {wall_names[index] for index in set(walls)}

    if used == {const.DEFAULT_WALL_STYLE}:
        _fail("every tile has the wall style %s, so the file must be format %d",
              const.DEFAULT_WALL_STYLE, const.CHUNK_FORMAT_PLAIN_WALLS)

    return wall_names, walls


def _row_text(row: list) -> str:
    """Return one row as `[a,b,c]`, with no spaces."""
    return "[" + ",".join(str(value) for value in row) + "]"


def _grid_lines(key: str, flat: list, side: int, last: bool) -> list:
    """Return the lines of one grid key, one row on each line."""
    lines = ['%s"%s": [' % (_INDENT, key)]

    for row_index in range(side):
        row = flat[row_index * side:(row_index + 1) * side]
        comma = "," if row_index < side - 1 else ""
        lines.append(_ROW_INDENT + _row_text(row) + comma)

    lines.append(_INDENT + "]" + ("" if last else ","))

    return lines


def _name_list_text(names: list) -> str:
    return "[" + ",".join('"%s"' % name for name in names) + "]"


def _object_text(thing: ChunkObject) -> str:
    """
    Return one object as one line. The text key comes after the four keys,
    then the look key, then the spawn key. Each one is there only when the
    object has it.
    """
    words = ""

    if thing.text:
        words = ',"%s":"%s"' % (OBJECT_TEXT_KEY, thing.text)

    if thing.look:
        words += ',"%s":%s' % (OBJECT_LOOK_KEY, look_text(thing.look))

    if thing.spawn:
        words += ',"%s":%s' % (OBJECT_SPAWN_KEY, spawn_text(thing.spawn))

    return '{"kind":"%s","x":%d,"y":%d,"rotation":%d%s}' % (
        thing.kind, thing.x, thing.y, thing.rotation, words)


def _axes_text(values: list) -> str:
    """Return [x, y, z] as the writer writes it: no spaces."""
    return "[" + ",".join("%d" % number for number in values) + "]"


# ─── Public routines ─────────────────────────────────────────────────────────

def look_problem(value) -> str:
    """
    Purpose: Say why `value` is no look of a chunk object.

    Entry:
        value - anything. A look is a dict with at most the keys of
                LOOK_KEYS, as the module docstring gives them.

    Exit/Returns:
        A reason, or "" for a look. An integral float counts as an int, as
        in the rest of the reader.

    Module Globals:
        const.LOOK_KEYS and the look ranges read.

    Methodology:
        One test for each key, in the order of LOOK_KEYS. The first problem
        wins. A key at its default is a problem, so each look has one text.

    Notes/References:
        The reader refuses what this refuses. The statefeed sends no look
        that this refuses, so a bad attribute never reaches a client.
        `ChunkFile.look_problem` in `chunk_file.gd` is the GDScript twin.

    Author: Nick Hobar
    Creation date: 10/16/2026
    """
    if not isinstance(value, dict):
        return "a look must be a table"

    if not value:
        return "a look must hold a key. Leave an empty look out"

    unknown = sorted(set(value) - set(const.LOOK_KEYS))

    if unknown:
        return "the key %s is not one of %s" % (unknown[0],
                                               ", ".join(const.LOOK_KEYS))

    problem = ""

    if const.LOOK_VARIANT_KEY in value:
        problem = _variant_problem(value[const.LOOK_VARIANT_KEY])

    if not problem and const.LOOK_SCALE_KEY in value:
        problem = _scale_problem(value[const.LOOK_SCALE_KEY])

    if not problem and const.LOOK_TURN_KEY in value:
        problem = _axes_problem(value[const.LOOK_TURN_KEY],
                                const.LOOK_TURN_MAX, "the turn")

    if not problem and const.LOOK_OFFSET_KEY in value:
        problem = _axes_problem(value[const.LOOK_OFFSET_KEY],
                                const.LOOK_OFFSET_MAX, "the offset")

    return problem


def normal_look(value: dict) -> dict:
    """
    Return a look that `look_problem` accepts with each number as an int,
    and its keys in the order of LOOK_KEYS. The reader stores this form.
    """
    look = {}

    for key in const.LOOK_KEYS:
        if key not in value:
            continue

        item = value[key]

        if isinstance(item, list):
            look[key] = [_as_int(number, key) for number in item]
        elif isinstance(item, str):
            look[key] = item
        else:
            look[key] = _as_int(item, key)

    return look


def look_text(look: dict) -> str:
    """
    Return a look as the writer writes it: one JSON object with its keys in
    the order of LOOK_KEYS, and no spaces. The GDScript `look_text` writes
    the same bytes. The editor matches two objects by this text.
    """
    parts = []

    for key in const.LOOK_KEYS:
        if key not in look:
            continue

        item = look[key]

        if isinstance(item, list):
            parts.append('"%s":%s' % (key, _axes_text(item)))
        elif isinstance(item, str):
            parts.append('"%s":"%s"' % (key, item))
        else:
            parts.append('"%s":%d' % (key, item))

    return "{" + ",".join(parts) + "}"


def spawn_problem(value) -> str:
    """
    Purpose: Say why `value` is no spawn of a chunk object.

    Entry:
        value - anything. A spawn is a dict with the keys of SPAWN_KEYS, as
                the module docstring gives them.

    Exit/Returns:
        A reason, or "" for a spawn. An integral float counts as an int, as
        in the rest of the reader.

    Module Globals:
        const.SPAWN_KEYS, const.SPAWN_REQUIRED_KEYS, and the spawn ranges
        read.

    Methodology:
        1. Refuse a value that is not a table, an unknown key, and a
           missing required key.
        2. Test each key in the order of SPAWN_KEYS. The first problem
           wins. A quantity of one unit is a problem, so each spawn has one
           text.

    Notes/References:
        The reader refuses what this refuses. The rule does not know the
        items: `world/tile_checks.py` checks the item.
        `ChunkFile.spawn_problem` in `chunk_file.gd` is the GDScript twin.

    Author: Nick Hobar
    Creation date: 10/21/2026
    """
    if not isinstance(value, dict):
        return "a spawn must be a table"

    unknown = sorted(set(value) - set(const.SPAWN_KEYS))

    if unknown:
        return "the key %s is not one of %s" % (unknown[0],
                                               ", ".join(const.SPAWN_KEYS))

    for key in const.SPAWN_REQUIRED_KEYS:
        if key not in value:
            return "a spawn must hold the key %s" % key

    item = value[const.SPAWN_ITEM_KEY]

    if not isinstance(item, str) or not _NAME_RE.fullmatch(item):
        return "the item %r is not a name" % (item,)

    problem = ""

    if const.SPAWN_QUANTITY_KEY in value:
        problem = _quantity_problem(value[const.SPAWN_QUANTITY_KEY])

    if not problem:
        problem = _respawn_problem(value[const.SPAWN_RESPAWN_KEY])

    return problem


def normal_spawn(value: dict) -> dict:
    """
    Return a spawn that `spawn_problem` accepts with each number as an int,
    and its keys in the order of SPAWN_KEYS. The reader stores this form.
    """
    spawn = {const.SPAWN_ITEM_KEY: value[const.SPAWN_ITEM_KEY]}

    if const.SPAWN_QUANTITY_KEY in value:
        spawn[const.SPAWN_QUANTITY_KEY] = [
            _as_int(number, const.SPAWN_QUANTITY_KEY)
            for number in value[const.SPAWN_QUANTITY_KEY]]

    spawn[const.SPAWN_RESPAWN_KEY] = _as_int(value[const.SPAWN_RESPAWN_KEY],
                                             const.SPAWN_RESPAWN_KEY)

    return spawn


def spawn_text(spawn: dict) -> str:
    """
    Return a spawn as the writer writes it: one JSON object with its keys in
    the order of SPAWN_KEYS, and no spaces. The GDScript `spawn_text` writes
    the same bytes.
    """
    parts = ['"%s":"%s"' % (const.SPAWN_ITEM_KEY,
                            spawn[const.SPAWN_ITEM_KEY])]

    if const.SPAWN_QUANTITY_KEY in spawn:
        parts.append('"%s":%s' % (const.SPAWN_QUANTITY_KEY,
                                  _axes_text(spawn[const.SPAWN_QUANTITY_KEY])))

    parts.append('"%s":%d' % (const.SPAWN_RESPAWN_KEY,
                              spawn[const.SPAWN_RESPAWN_KEY]))

    return "{" + ",".join(parts) + "}"


def spawn_quantity(spawn: dict) -> tuple:
    """
    Return the (low, high) quantity of a spawn. A spawn with no quantity key
    gives one unit each time.
    """
    unit = const.SPAWN_QUANTITY_UNIT
    low, high = spawn.get(const.SPAWN_QUANTITY_KEY, (unit, unit))

    return (low, high)


def chunk_file_name(cx: int, cy: int, plane: int) -> str:
    """Return the file name of the chunk at (cx, cy) on a plane."""
    return const.CHUNK_FILE_TEMPLATE.format(cx=cx, cy=cy, plane=plane)


def from_dict(data) -> ChunkFile:
    """
    Purpose: Check a parsed chunk file and return it as a ChunkFile.

    Entry:
        data - what json.loads returned for the file.

    Exit/Returns:
        A ChunkFile. Raises ChunkFileError for a file that follows neither
        format 1 nor format 2.

    Module Globals:
        CHUNK_FILE_KEYS, PLAIN_WALL_FILE_KEYS read.

    Methodology:
        1. Check the keys, the format, the size, the chunk, and the plane.
        2. Check the two name lists.
        3. Check each grid: its shape, its range, and its indexes.
        4. Check the wall style layer of format 2.
        5. Check the objects.

    Notes/References:
        `godot/world/terrain/chunk_file.gd` `from_dict` must refuse the same
        files. `test_chunkfile.INVALID_CASES` names the cases that both check.

    Author: Nick Hobar
    Creation date: 09/24/2026
    """
    cx, cy, plane, version = _header(data)
    floor_names = _names(data["floor_names"], "floor_names")
    area_names = _names(data["area_names"], "area_names")
    size = const.CHUNK_SIZE
    heights = _grid(data["heights"], const.CORNERS_PER_SIDE,
                    const.HEIGHT_MIN, const.HEIGHT_MAX, "heights")
    floors = _grid(data["floors"], size, 0, len(floor_names) - 1, "floors")
    flags = _flags(data["flags"])
    areas = _grid(data["areas"], size, 0, len(area_names) - 1, "areas")
    wall_names, walls = _wall_layer(data, version)

    return ChunkFile(
        cx=cx, cy=cy, plane=plane,
        floor_names=floor_names,
        area_names=area_names,
        heights=heights,
        floors=floors,
        flags=flags,
        areas=areas,
        objects=_objects(data["objects"]),
        wall_names=wall_names,
        walls=walls)


def parse_text(text: str) -> ChunkFile:
    """Parse and check the text of a chunk file. Raises ChunkFileError."""
    try:
        data = json.loads(text)
    except json.JSONDecodeError as error:
        raise ChunkFileError("not JSON: %s" % error) from error

    return from_dict(data)


def to_text(chunk_file: ChunkFile) -> str:
    """
    Purpose: Write a ChunkFile in the canonical layout.

    Entry:
        chunk_file - a ChunkFile whose values follow format 2.

    Exit/Returns:
        The text of the file, "\\n" line ends, with a final "\\n".

    Module Globals:
        _INDENT, _ROW_INDENT read.

    Methodology:
        Each scalar key on one line. Each grid row on one line. Each object
        on one line. The wall style layer, and format 2, only when a tile has
        a style other than DEFAULT_WALL_STYLE. Else the text is format 1. The
        GDScript writer writes the same bytes.

    Notes/References:
        The fixtures in `tests/fixtures/` are in this layout, and a test reads
        each one and writes it back byte for byte.

    Author: Nick Hobar
    Creation date: 09/24/2026
    """
    size = const.CHUNK_SIZE
    styled = chunk_file.has_wall_styles()
    version = (const.CHUNK_FORMAT_VERSION if styled
               else const.CHUNK_FORMAT_PLAIN_WALLS)
    lines = ["{",
             '%s"format": %d,' % (_INDENT, version),
             '%s"chunk": [%d,%d],' % (_INDENT, chunk_file.cx, chunk_file.cy),
             '%s"plane": %d,' % (_INDENT, chunk_file.plane),
             '%s"size": %d,' % (_INDENT, size),
             '%s"floor_names": %s,' % (
                 _INDENT, _name_list_text(chunk_file.floor_names)),
             '%s"area_names": %s,' % (
                 _INDENT, _name_list_text(chunk_file.area_names))]

    lines += _grid_lines("heights", chunk_file.heights,
                         const.CORNERS_PER_SIDE, False)
    lines += _grid_lines("floors", chunk_file.floors, size, False)
    lines += _grid_lines("flags", chunk_file.flags, size, False)
    lines += _grid_lines("areas", chunk_file.areas, size, False)

    if styled:
        lines.append('%s"wall_names": %s,' % (
            _INDENT, _name_list_text(chunk_file.wall_names)))
        lines += _grid_lines("walls", chunk_file.walls, size, False)

    if not chunk_file.objects:
        lines.append('%s"objects": []' % _INDENT)
    else:
        lines.append('%s"objects": [' % _INDENT)
        count = len(chunk_file.objects)

        for index, thing in enumerate(chunk_file.objects):
            comma = "," if index < count - 1 else ""
            lines.append(_ROW_INDENT + _object_text(thing) + comma)

        lines.append(_INDENT + "]")

    lines.append("}")

    return "\n".join(lines) + "\n"


def to_dict(chunk_file: ChunkFile) -> dict:
    """
    Return the chunk file as the JSON value of its canonical text. The
    statefeed sends this dict, so the client reads exactly the file format
    with `ChunkFile.from_dict`, and no second layout exists.
    """
    text = to_text(chunk_file)
    data = json.loads(text)

    return data


def read_file(path: str) -> ChunkFile:
    """Read, parse, and check one chunk file. Raises ChunkFileError."""
    with open(path, "r", encoding="utf-8") as handle:
        text = handle.read()

    return parse_text(text)


def write_file(path: str, chunk_file: ChunkFile) -> None:
    """Write one chunk file in the canonical layout, with "\\n" line ends."""
    text = to_text(chunk_file)

    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def is_chunk_file_name(name: str) -> bool:
    """Return True if `name` has the form `chunk_<cx>_<cy>_p<plane>.json`."""
    return _FILE_NAME_RE.fullmatch(name) is not None


def load_directory(directory: str) -> list:
    """
    Purpose: Read every chunk file in a directory.

    Entry:
        directory - a path. A missing directory holds no chunks.

    Exit/Returns:
        A list of ChunkFile, sorted by file name. Raises ChunkFileError for a
        bad file, or for a file whose name does not match its content.

    Module Globals:
        _FILE_NAME_RE read.

    Methodology:
        Only names that match `chunk_<cx>_<cy>_p<plane>.json` are read. The
        name must equal `ChunkFile.file_name()`, so two files cannot hold one
        chunk.

    Notes/References:
        None.

    Author: Nick Hobar
    Creation date: 09/24/2026
    """
    if not os.path.isdir(directory):
        return []

    found = []

    for name in sorted(os.listdir(directory)):
        if not _FILE_NAME_RE.fullmatch(name):
            continue

        path = os.path.join(directory, name)

        try:
            chunk_file = read_file(path)
        except ChunkFileError as error:
            raise ChunkFileError("%s: %s" % (name, error)) from error

        if chunk_file.file_name() != name:
            _fail("%s holds chunk %s", name, chunk_file.file_name())

        found.append(chunk_file)

    return found


def seam_mismatches(chunk_files: list) -> list:
    """
    Purpose: Find each seam where two neighbour chunks disagree on a corner.

    Entry:
        chunk_files - ChunkFile objects, on any planes.

    Exit/Returns:
        A list of (file name, neighbour file name, corner index). Empty when
        every seam matches.

    Module Globals:
        const.CORNERS_PER_SIDE read.

    Methodology:
        A chunk holds its own east and north edge corners. The east chunk
        holds the same corners as its west edge, and the north chunk as its
        south edge. Compare the two copies of each shared corner.

    Notes/References:
        grid.Chunk explains why each chunk holds its own edge corners.

    Author: Nick Hobar
    Creation date: 09/24/2026
    """
    side = const.CORNERS_PER_SIDE
    last = side - 1
    by_key = {(f.cx, f.cy, f.plane): f for f in chunk_files}
    mismatches = []

    for chunk_file in chunk_files:
        east = by_key.get((chunk_file.cx + 1, chunk_file.cy, chunk_file.plane))
        north = by_key.get((chunk_file.cx, chunk_file.cy + 1, chunk_file.plane))

        for index in range(side):
            if east is not None and (chunk_file.heights[index * side + last]
                                     != east.heights[index * side]):
                mismatches.append((chunk_file.file_name(), east.file_name(),
                                   index))

            if north is not None and (chunk_file.heights[last * side + index]
                                      != north.heights[index]):
                mismatches.append((chunk_file.file_name(), north.file_name(),
                                   index))

    return mismatches


def build_grid(chunk_files: list, plane: int = 0) -> TileGrid:
    """Return a TileGrid that holds every chunk file of one plane."""
    grid = TileGrid()

    for chunk_file in chunk_files:
        if chunk_file.plane == plane:
            grid.add_chunk(chunk_file.to_chunk())

    return grid


def semantic_dump(chunk_file: ChunkFile) -> str:
    """
    Purpose: Write what a chunk file MEANS, one fact on each line.

    Entry:
        chunk_file - a checked ChunkFile.

    Exit/Returns:
        Text with "\\n" line ends. The GDScript `semantic_dump` writes the
        same text for the same file.

    Module Globals:
        const.CHUNK_SIZE read.

    Methodology:
        One line for the chunk, one for each name list, one for each tile in
        row order, and one for each object. An object line ends with its
        text, its look, and its spawn, each when it has one. A tile line
        gives its world
        coordinates, its four corners, its tile height, its flags, and its
        floor and area names. A reader that swaps x and y, loses a corner, or
        adds the chunk offset wrong writes a different line.

        A file with wall styles (format 2) adds one line for the wall style
        names, and the wall style name at the end of each tile line. A file
        of format 1 writes the same text as before format 2, so its digest
        did not change.

    Notes/References:
        The parity test compares the SHA-256 of this text with a committed
        digest, in Python and in GDScript.

    Author: Nick Hobar
    Creation date: 09/24/2026
    """
    size = const.CHUNK_SIZE
    origin_x = chunk_file.cx * size
    origin_y = chunk_file.cy * size
    lines = ["chunk %d %d plane %d" % (chunk_file.cx, chunk_file.cy,
                                       chunk_file.plane),
             "floors " + " ".join(chunk_file.floor_names),
             "areas " + " ".join(chunk_file.area_names)]
    styled = chunk_file.has_wall_styles()

    if styled:
        lines.append("walls " + " ".join(chunk_file.wall_names))

    for ly in range(size):
        for lx in range(size):
            corners = chunk_file.corner_heights(lx, ly)
            line = "tile %d %d %d %d %d %d %d %d %s %s" % (
                origin_x + lx, origin_y + ly,
                corners[0], corners[1], corners[2], corners[3],
                chunk_file.tile_height(lx, ly),
                chunk_file.flags[ly * size + lx],
                chunk_file.floor_name(lx, ly),
                chunk_file.area_name(lx, ly))

            if styled:
                line += " " + chunk_file.wall_style_name(lx, ly)

            lines.append(line)

    for thing in chunk_file.objects:
        line = "object %s %d %d %d" % (thing.kind, origin_x + thing.x,
                                       origin_y + thing.y, thing.rotation)

        if thing.text:
            line += " " + thing.text

        if thing.look:
            line += " " + look_text(thing.look)

        if thing.spawn:
            line += " " + spawn_text(thing.spawn)

        lines.append(line)

    return "\n".join(lines) + "\n"


def semantic_digest(chunk_file: ChunkFile) -> str:
    """Return the SHA-256 hex digest of `semantic_dump`."""
    dump = semantic_dump(chunk_file)

    return hashlib.sha256(dump.encode("utf-8")).hexdigest()
