"""
GNU License or generic module header.
Author: Nick Hobar
Creation date: 08/23/2026
Description: Render the facts a graphical client must know as source that
             client can read, so Python stays the single owner of every one.

             THE PROBLEM. A client cannot import Python. Every channel name,
             asset kind and item family therefore gets retyped in the client's
             own language, and nothing checks the copy. The Godot client
             restates a dozen-plus names in GDScript -- one copy of each fact,
             but still a copy, and still worth generating rather than trusting.

             This has already cost something, and with more than one client to
             boot. `ROOM_KIND_COLORS` named a room kind no map declares, so
             every client hand-typing that table quietly rendered the fallback
             hue -- and the dead key had been copied from one client into the
             other before anyone noticed. The two-client era that produced that
             incident is over (the three.js/GoldenLayout webclient is retired;
             see archive/webclient-js/), but the lesson survives it: a fact
             that CAN be generated should be, so there is nothing left to copy
             wrong. See tests/test_client_constants.py, which guards the tables
             that CANNOT be generated because they mix a server fact (which
             room kinds exist) with a client one (what colour each should be).

             THIS MODULE IS THE OTHER HALF: the facts that are purely the
             server's, emitted rather than guarded. A generated constant cannot
             drift, because there is nothing to keep in step.

             WHAT BELONGS HERE, and the line is worth stating precisely because
             the temptation is to move too much:

                 Python owns what is TRUE about the game.
                 The client owns what it LOOKS like.

             Channel names, asset kinds, item families and the tick are true
             about the game. Colours, mesh shapes, camera angles and the model
             registry are not, and generating them would move authorship of the
             game's appearance into a language that cannot see it.

             PURE. Rendering touches no file and no database -- it returns a
             string. Writing that string out is the caller's business, which is
             what lets the whole thing be tested without a filesystem and keeps
             this module safe to import from anywhere.

             _SYNTAX_BY_LANGUAGE stays a table, not a single hardcoded
             renderer, even with one language in it now: a future client is a
             row here, not a rewrite of this module.
"""

import os as _os

from systems.core.tick import constants as tick_const
from systems.core.tilegrid import constants as tile_const
from systems.gameplay.augmentation import constants as aug_const
from systems.gameplay.movement import constants as walk_const
from systems.interface.popups import constants as popup_const
from world import areas as area_table
from world import decor_kinds as decor_table
from world import floor_types as floor_table
from world import object_kinds as kind_table
from world import table_file
from world import tile_checks
from world import wall_styles as wall_table

from . import constants as const


# ─── Private constant definitions ────────────────────────────────────────────

# The banner every generated file carries. `%s` is the renderer's own name for
# the command that rebuilds it.
#
# Phrased for whoever opens the file to edit it, because they will: a generated
# file that does not say so is a file someone fixes by hand, and then the fix
# vanishes on the next render.
_HEADER_LINES: tuple = (
    "GENERATED FILE -- DO NOT EDIT.",
    "",
    "Rendered from systems/interface/statefeed/constants.py by",
    "systems/interface/statefeed/clientexport.py. Change the Python and re-run:",
    "",
    "    python scripts/export_client_constants.py",
    "",
    "Every name below is a fact the SERVER owns. Presentation -- colours,",
    "meshes, camera, the model registry -- is the client's own and is",
    "deliberately not generated; see the module docstring in clientexport.py.",
    "",
    "A test asserts the committed copy of this file matches a fresh render,",
    "so an edit here fails the suite rather than surviving quietly.",
)

# What each language spells the pieces of a constant declaration with.
#
# A table rather than a single hardcoded renderer, so a second client is a row
# here rather than a second copy of this whole module. There was a JS entry
# too, for the three.js/GoldenLayout webclient -- see archive/webclient-js/ --
# removed when that client was retired in favour of Godot as the sole client.
_GD_SYNTAX: dict = {
    "comment": "#",
    "open": "",
    "close": "",
    "indent": "",
    "declare": "const %s := %s",
    "publish": "",
    "list_open": "[",
    "list_close": "]",
    "map_open": "{",
    "map_close": "}",
    "pair": "%s: %s",
}

# The order channel constants are emitted in. Explicit rather than sorted,
# because the grouping carries meaning the alphabet would destroy -- the
# standard GMCP vocabulary first, then Blackout's own extensions, matching how
# constants.py itself is laid out.
_CHANNEL_EXPORTS: tuple = (
    ("CH_ROOM_INFO", const.CHANNEL_ROOM_INFO),
    ("CH_ROOM_PLAYERS", const.CHANNEL_ROOM_PLAYERS),
    ("CH_ROOM_PLAYERS_DELTA", const.CHANNEL_ROOM_PLAYERS_DELTA),
    ("CH_PLAYER_ADD", const.CHANNEL_ROOM_PLAYER_ADD),
    ("CH_PLAYER_REMOVE", const.CHANNEL_ROOM_PLAYER_REMOVE),
    ("CH_CHAR_AVATAR", const.CHANNEL_CHAR_AVATAR),
    ("CH_CHAR_VITALS", const.CHANNEL_CHAR_VITALS),
    ("CH_CHAR_STATUS", const.CHANNEL_CHAR_STATUS),
    ("CH_CHAR_SUMMARY", const.CHANNEL_CHAR_SUMMARY),
    ("CH_CHAR_ITEMS", const.CHANNEL_CHAR_ITEMS),
    ("CH_CHAR_QUESTS", const.CHANNEL_CHAR_QUESTS),
    ("CH_CHAR_SKILLS", const.CHANNEL_CHAR_SKILLS),
    ("CH_CHAR_COMBAT", const.CHANNEL_CHAR_COMBAT),
    ("CH_CHAR_POPUP", const.CHANNEL_CHAR_POPUP),
    ("CH_CHAR_CHAT", const.CHANNEL_CHAR_CHAT),
    ("CH_CHAR_ABILITIES", const.CHANNEL_CHAR_ABILITIES),
    ("CH_CHAR_MUSIC", const.CHANNEL_CHAR_MUSIC),
    ("CH_COMBAT", const.CHANNEL_COMBAT),
    ("CH_FACE", const.CHANNEL_FACE),
    ("CH_AURA", const.CHANNEL_AURA),
    ("CH_XP_DROP", const.CHANNEL_XP_DROP),
    ("CH_TILE_CHUNK", const.CHANNEL_TILE_CHUNK),
    ("CH_WALK", const.CHANNEL_WALK),
    ("CH_WORLD_MAP", const.CHANNEL_WORLD_MAP),
    ("CH_WORLD_MAP_CHUNK", const.CHANNEL_WORLD_MAP_CHUNK),
    ("CH_MOMENT", const.CHANNEL_MOMENT),
    ("CH_TICK_PERF", const.CHANNEL_TICK_PERF),
    ("CH_SUBSCRIBED", const.CHANNEL_SUBSCRIBED_ACK),
    ("CH_LOGIN_TOKEN", const.CHANNEL_LOGIN_TOKEN),
)

# Asset kinds, as the client's `family` vocabulary. world_view.gd needs
# FAMILY_CHARACTER on its own behalf -- it asks for the local player's mesh
# rather than passing a payload's key through -- and the rest are here so the
# set is complete rather than "the one that was needed first".
#
# FAMILY_CORPSE is ONE constant covering two server names. ASSET_KIND_CORPSE
# and ITEM_FAMILY_CORPSE are the same string, deliberately: a corpse on the
# ground reports the kind and the same corpse in a bag reports the item family,
# and _mesh_family sends whichever applies in the one `family` field. Exporting
# it twice under two names would let a client hold two constants that must
# never differ, which is the drift this generated file exists to remove.
_KIND_EXPORTS: tuple = (
    ("FAMILY_ITEM", const.ASSET_KIND_ITEM),
    ("FAMILY_NPC", const.ASSET_KIND_NPC),
    ("FAMILY_CHARACTER", const.ASSET_KIND_CHARACTER),
    ("FAMILY_ROOM", const.ASSET_KIND_ROOM),
    ("FAMILY_STATION", const.ASSET_KIND_STATION),
    ("FAMILY_GATHERABLE", const.ASSET_KIND_GATHERABLE),
    ("FAMILY_CORPSE", const.ASSET_KIND_CORPSE),
    ("FAMILY_SIGN", const.ASSET_KIND_SIGN),
    ("FAMILY_GENERIC", const.ASSET_KEY_GENERIC),
)

# What sort of text a `label` on an entity row is, for a client deciding how to
# draw it.
#
# Exported for the reason the message types are, and the hazard is the one
# CLAUDE.md names: the client keys a COLOUR table on these, and a table keyed
# by a typed literal is one spelling away from drawing every developer's note
# as though it were signage a player should believe.
#
# Generating them is also what spares that table a guard test. A client is free
# to colour fewer kinds than are listed -- its fallback is documented -- and it
# CANNOT name one that does not exist, because a kind renamed or dropped here
# breaks the generated file the client's keys are read from. The same argument
# family_shapes.gd's MODELS table makes for having only its values checked.
_LABEL_KIND_EXPORTS: tuple = (
    ("LABEL_KIND_SIGN", const.LABEL_KIND_SIGN),
    ("LABEL_KIND_MARKER", const.LABEL_KIND_MARKER),
    ("LABEL_KIND_GRAFFITI", const.LABEL_KIND_GRAFFITI),
)

# Item families, in the order family_shapes.gd builds procedural meshes for
# them, so the generated list reads alongside the file that consumes it.
#
# FOOD is here for the same reason every other name is, and the reason is
# worth stating because it has no procedural mesh: the client keys a family's
# STAND-IN MODEL on the constant too (`FamilyShapes.MODELS`), and a family
# with art but no exported name is one whose entry has to be typed as a string
# literal -- the "Metalsmith" versus "Metalsmithing" hazard CLAUDE.md names,
# on a table where the symptom is every meal in the game silently drawing a
# grey box.
_ITEM_FAMILY_EXPORTS: tuple = (
    ("ITEM_FAMILY_WEAPON", const.ITEM_FAMILY_WEAPON),
    ("ITEM_FAMILY_ARMOR", const.ITEM_FAMILY_ARMOR),
    ("ITEM_FAMILY_JEWELLERY", const.ITEM_FAMILY_JEWELLERY),
    ("ITEM_FAMILY_MATERIAL", const.ITEM_FAMILY_MATERIAL),
    ("ITEM_FAMILY_TOOL", const.ITEM_FAMILY_TOOL),
    ("ITEM_FAMILY_CURRENCY", const.ITEM_FAMILY_CURRENCY),
    ("ITEM_FAMILY_FOOD", const.ITEM_FAMILY_FOOD),
    ("ITEM_FAMILY_GENERIC", const.ITEM_FAMILY_GENERIC),
)

# What a tile action's `kind` can be. The client branches on these -- they
# decide whether a click starts, ends or ignores a tracked walk -- so they are
# the last thing that should be four string literals in a pane.
#
# Four, not five. KIND_NONE went with the wall markers on 08/28/2026; see the
# tile-affordance section of constants.py for why nothing says "no" by kind any
# more. A tile that affords nothing is one no client was told about.
_TILE_KIND_EXPORTS: tuple = (
    ("KIND_STEP", const.TILE_ACTION_KIND_STEP),
    ("KIND_WALK", const.TILE_ACTION_KIND_WALK),
    ("KIND_LOOK", const.TILE_ACTION_KIND_LOOK),
    ("KIND_CANCEL", const.TILE_ACTION_KIND_CANCEL),
)

# The game moments on CHANNEL_MOMENT. The sound wizard (assets/audio) reads
# them from the generated file, because it runs with no Django. The cue
# table of the client keys on plain strings, so test_cue_table.py checks each
# one against const.MOMENTS. One row for each name in const.MOMENTS.
# test_client_constants.py fails when the two sets differ.
_MOMENT_EXPORTS: tuple = (
    ("MOMENT_TASK_COMPLETE", const.MOMENT_TASK_COMPLETE),
    ("MOMENT_CUT_ATTEMPT", const.MOMENT_CUT_ATTEMPT),
    ("MOMENT_BUTCHER_ATTEMPT", const.MOMENT_BUTCHER_ATTEMPT),
    ("MOMENT_METALSMITH_CRAFT", const.MOMENT_METALSMITH_CRAFT),
    ("MOMENT_FOUNDRY_CRAFT", const.MOMENT_FOUNDRY_CRAFT),
    ("MOMENT_TRANSITION", const.MOMENT_TRANSITION),
    ("MOMENT_GUNS_SHOT", const.MOMENT_GUNS_SHOT),
    ("MOMENT_MELEE_SWING", const.MOMENT_MELEE_SWING),
    ("MOMENT_SHOP_BUY", const.MOMENT_SHOP_BUY),
    ("MOMENT_SHOP_SELL", const.MOMENT_SHOP_SELL),
    ("MOMENT_AMPLIFY", const.MOMENT_AMPLIFY),
    ("MOMENT_GRAFT", const.MOMENT_GRAFT),
)

# Single-value exports that are neither a channel nor a vocabulary.
#
# SUBSCRIBE_ALL is what the handshake sends; ASSET_KEY_CHARACTER is the model
# key the player's own avatar is registered against, and the one string that
# has to agree with the server or every character in the game loses its art.
_SCALAR_EXPORTS: tuple = (
    ("SUBSCRIBE_ALL", const.SUBSCRIBE_ALL),
    ("ASSET_KEY_CHARACTER", const.ASSET_KEY_CHARACTER),
    ("INVENTORY_SWAP_TEMPLATE", const.INVENTORY_SWAP_TEMPLATE),
    # The key of the Drop action on a carried row. Shift + left click
    # sends it.
    ("INVENTORY_DROP_KEY", const.INVENTORY_DROP_KEY),
    ("TILE_KEY_TEMPLATE", const.TILE_KEY_TEMPLATE),
    ("ENTITY_APPROACH_TEMPLATE", const.ENTITY_APPROACH_TEMPLATE),
    # The Inspect row of every entity. The server spells it, and the client
    # fills in the dbref, as for the approach above.
    ("ENTITY_INSPECT_TEMPLATE", const.ENTITY_INSPECT_TEMPLATE),
    # The walk to a far tile of the tile world. The server spells it, and the
    # client fills in the tile, as for the approach above. A chunk has 4,096
    # tiles, so no feed can stamp an action on each one.
    ("TILE_WALK_TEMPLATE", const.TILE_COMMAND_GOTO_TEMPLATE),
    # The run toggle. The Run button and its hotkey send it.
    ("RUN_TOGGLE_COMMAND", const.COMMAND_RUN_TOGGLE),
    # The pace of one walk. A Ctrl + left click fills `{pace}` of the paced
    # templates with the word that is not the run toggle.
    ("GOTO_PACE_WALK", const.GOTO_PACE_WALK),
    ("GOTO_PACE_RUN", const.GOTO_PACE_RUN),
    ("TILE_PACED_WALK_TEMPLATE", const.TILE_COMMAND_GOTO_PACED_TEMPLATE),
    ("ENTITY_PACED_APPROACH_TEMPLATE", const.ENTITY_APPROACH_PACED_TEMPLATE),
    ("TILE_ACTION_PACED_KEY", const.TILE_ACTION_PACED_KEY),
    # The ability rows of char_abilities: the states, the kinds, and the
    # keys of the tip block that every row with a tip carries.
    ("ABILITY_STATE_READY", const.ABILITY_STATE_READY),
    ("ABILITY_STATE_ACTIVE", const.ABILITY_STATE_ACTIVE),
    ("ABILITY_STATE_LOCKED", const.ABILITY_STATE_LOCKED),
    ("ABILITY_KIND_TOGGLE", const.ABILITY_KIND_TOGGLE),
    ("ABILITY_KIND_SET", const.ABILITY_KIND_SET),
    ("ABILITY_POWER_LEVEL_KEY", const.ABILITY_POWER_LEVEL_KEY),
    ("ABILITY_POWER_LEVELS_KEY", const.ABILITY_POWER_LEVELS_KEY),
    ("ABILITY_POWER_LEVEL_COMMAND_KEY", const.ABILITY_POWER_LEVEL_COMMAND_KEY),
    ("ABILITY_POWER_LEVEL_COMMANDS_KEY", const.ABILITY_POWER_LEVEL_COMMANDS_KEY),
    ("ABILITY_NOTE_KEY", const.ABILITY_NOTE_KEY),
    ("TIP_KEY", const.TIP_KEY),
    ("TIP_TITLE_KEY", const.TIP_TITLE_KEY),
    ("TIP_LINES_KEY", const.TIP_LINES_KEY),
    # The music snapshot of char_music (DESIGN-0016). Its two keys, the
    # keys of a track row, and the states of a row. No mode name is here.
    # The modes belong to the client.
    ("MUSIC_AREA_KEY", const.MUSIC_AREA_KEY),
    ("MUSIC_ROWS_KEY", const.MUSIC_ROWS_KEY),
    ("MUSIC_ROW_KEY", const.MUSIC_ROW_KEY),
    ("MUSIC_ROW_NAME", const.MUSIC_ROW_NAME),
    ("MUSIC_ROW_AREA", const.MUSIC_ROW_AREA),
    ("MUSIC_ROW_STATE", const.MUSIC_ROW_STATE),
    ("MUSIC_ROW_HINT", const.MUSIC_ROW_HINT),
    ("MUSIC_STATE_LOCKED", const.MUSIC_STATE_LOCKED),
    ("MUSIC_STATE_UNLOCKED", const.MUSIC_STATE_UNLOCKED),
    # The key a client reads to draw a node it has already stripped. Exported
    # for the same reason every other payload key is: a client that retyped
    # it would be free to disagree with the server about the spelling, and
    # the symptom is a stump that never appears.
    ("ENTITY_SPENT_KEY", const.ENTITY_SPENT_KEY),
    # The key a client reads to turn the model of an entity.
    ("ENTITY_FACING_KEY", const.ENTITY_FACING_KEY),
    # The key a client reads to apply the look of a chunk object to the
    # model of an entity.
    ("ENTITY_LOOK_KEY", const.ENTITY_LOOK_KEY),
    # The keys a client reads to build the figure of a player character.
    ("ENTITY_BODY_TYPE_KEY", const.ENTITY_BODY_TYPE_KEY),
    ("ENTITY_FIGURE_COLORS_KEY", const.ENTITY_FIGURE_COLORS_KEY),
    ("ENTITY_WORN_KEY", const.ENTITY_WORN_KEY),
    ("ENTITY_AUGMENTS_KEY", const.ENTITY_AUGMENTS_KEY),
    # The token a prompted action's `template` carries where the client's
    # answer goes, and the kind of box to open for it. These two are exported
    # and the templates are NOT: a template arrives per action, but the
    # substitution has to have one owner or two clients hold two spellings of
    # the same placeholder.
    ("ACTION_AMOUNT_PLACEHOLDER", const.ACTION_AMOUNT_PLACEHOLDER),
    ("ACTION_INPUT_KIND_QUANTITY", const.ACTION_INPUT_KIND_QUANTITY),
    ("ACTION_INPUT_KIND_KEY", const.ACTION_INPUT_KIND_KEY),
    ("ACTION_INPUT_MIN_KEY", const.ACTION_INPUT_MIN_KEY),
    ("ACTION_INPUT_MAX_KEY", const.ACTION_INPUT_MAX_KEY),
    ("ACTION_INPUT_LABEL_KEY", const.ACTION_INPUT_LABEL_KEY),
    # The text prompt: a bank tab name. The same rule as the amount above.
    ("ACTION_TEXT_PLACEHOLDER", const.ACTION_TEXT_PLACEHOLDER),
    ("ACTION_INPUT_KIND_TEXT", const.ACTION_INPUT_KIND_TEXT),
    # The tokens of a drag template: the inventory swap and the bank vault.
    ("DRAG_SOURCE_TOKEN", const.DRAG_SOURCE_TOKEN),
    ("DRAG_TARGET_TOKEN", const.DRAG_TARGET_TOKEN),
    # The socket ceiling. Exported rather than typed into the client because
    # the SERVER is what decides how big a message gets -- see the constant's
    # own comment, and PERF-0002.
    ("CLIENT_INBOUND_BUFFER_BYTES", const.CLIENT_INBOUND_BUFFER_BYTES),
    # The characters of a world map summary. The client decodes each tile
    # with the same string, so the two cannot disagree about a floor.
    ("WORLD_MAP_ALPHABET", const.WORLD_MAP_ALPHABET),
    ("WORLD_MAP_COMMAND", const.WORLD_MAP_COMMAND),
    # The rig of the player (DESIGN-0015). The Rig button under the paper
    # doll sends it, and the server opens the rig pop-up. The augmentation
    # constants own the key, so the export reads it there.
    ("RIG_COMMAND", aug_const.RIG_COMMAND_KEY),
    # The layout key of the rig sockets grid. The client keys its body doll
    # table on it, so a rename on the server is a parse error in the client.
    ("POPUP_LAYOUT_RIG", popup_const.POPUP_LAYOUT_RIG),
    # The saved login. The client keeps the token from the channel under
    # these keys, and it sends these commands. The server spells all five.
    ("LOGIN_ACCOUNT_KEY", const.LOGIN_ACCOUNT_KEY),
    ("LOGIN_TOKEN_KEY", const.LOGIN_TOKEN_KEY),
    ("LOGIN_RESUME_TEMPLATE", const.LOGIN_RESUME_TEMPLATE),
    ("REMEMBER_COMMAND", const.COMMAND_REMEMBER),
    ("FORGET_COMMAND", const.COMMAND_FORGET),
)

# What a line of game TEXT is about. Generated for the same reason the channel
# names are: a client that retyped these would be free to disagree with the
# server about what a tab contains, and nothing would check the copy.
#
# The KEY is exported too. A client reads `kwargs[MESSAGE_TYPE_KEY]`, and the
# one string that has to agree with Evennia's outputfunc convention is the last
# one worth typing twice.
_MESSAGE_TYPE_EXPORTS: tuple = (
    ("MESSAGE_TYPE_KEY", const.MESSAGE_TYPE_KEY),
    ("MSG_GENERAL", const.MESSAGE_TYPE_GENERAL),
    ("MSG_LOOK", const.MESSAGE_TYPE_LOOK),
    ("MSG_POSE", const.MESSAGE_TYPE_POSE),
    ("MSG_SAY", const.MESSAGE_TYPE_SAY),
    ("MSG_WHISPER", const.MESSAGE_TYPE_WHISPER),
    ("MSG_HELP", const.MESSAGE_TYPE_HELP),
    ("MSG_EXAMINE", const.MESSAGE_TYPE_EXAMINE),
    ("MSG_MENU", const.MESSAGE_TYPE_MENU),
    ("MSG_MOVE", const.MESSAGE_TYPE_MOVE),
    ("MSG_TELEPORT", const.MESSAGE_TYPE_TELEPORT),
    ("MSG_ROOM", const.MESSAGE_TYPE_ROOM),
    ("MSG_MAP", const.MESSAGE_TYPE_MAP),
    ("MSG_COMBAT", const.MESSAGE_TYPE_COMBAT),
    ("MSG_VITALS", const.MESSAGE_TYPE_VITALS),
    ("MSG_PROGRESSION", const.MESSAGE_TYPE_PROGRESSION),
    ("MSG_INVENTORY", const.MESSAGE_TYPE_INVENTORY),
    ("MSG_CRAFTING", const.MESSAGE_TYPE_CRAFTING),
    ("MSG_GATHERING", const.MESSAGE_TYPE_GATHERING),
    ("MSG_QUEST", const.MESSAGE_TYPE_QUEST),
    ("MSG_COMMERCE", const.MESSAGE_TYPE_COMMERCE),
    ("MSG_DIALOGUE", const.MESSAGE_TYPE_DIALOGUE),
    ("MSG_CHANNEL", const.MESSAGE_TYPE_CHANNEL),
    ("MSG_PAGE", const.MESSAGE_TYPE_PAGE),
    ("MSG_SYSTEM", const.MESSAGE_TYPE_SYSTEM),
)

# The clock, and it is the one export that does not come from constants.py.
#
# The tick's owner is systems/core/tick/constants.py, and it stays there: the
# engine, the auto-walk, the auras and every item definition express cadence in
# it, so a copy re-declared beside the channel names would be a second owner of
# the game's heartbeat.
#
# IT IS EXPORTED BECAUSE A CLIENT THAT ANIMATES MUST MATCH IT. A walk steps on
# the tick (systems/gameplay/movement/walk.py), so a walk animation that
# takes any other time either arrives early and waits, or falls behind and
# keeps falling. Typing 0.6 into GDScript is the hazard CLAUDE.md names: a
# literal that already had a constant, on a number the server is free to retune.
#
# The speed cap rides with the clock for the same reason (11/14/2026). The
# client slides a move of up to this many tiles in one tick. It snaps a
# longer move. A cap typed into GDScript would snap each step of a Nitro run
# on the day that the server raised it.
_CLOCK_EXPORTS: tuple = (
    ("TICK_SECONDS", tick_const.TICK_SECONDS),
    ("MAX_TILES_PER_TICK", walk_const.MAX_TILES_PER_TICK),
)

# The tile grid and its chunk file (DESIGN-0011 section 6.2). The owner is
# systems/core/tilegrid/constants.py, as the tick's owner is its own package.
#
# Exported because the Godot chunk file reader and the editor must refuse and
# write exactly what the Python reader refuses and reads. A flag bit typed
# twice is two owners of one fact.
_TILE_GRID_EXPORTS: tuple = (
    ("CHUNK_FORMAT_VERSION", tile_const.CHUNK_FORMAT_VERSION),
    ("CHUNK_FORMAT_PLAIN_WALLS", tile_const.CHUNK_FORMAT_PLAIN_WALLS),
    ("CHUNK_SIZE", tile_const.CHUNK_SIZE),
    ("CHUNK_CORNERS_PER_SIDE", tile_const.CORNERS_PER_SIDE),
    ("CHUNK_PLANE_MIN", tile_const.PLANE_MIN),
    ("CHUNK_PLANE_MAX", tile_const.PLANE_MAX),
    ("CHUNK_HEIGHT_MIN", tile_const.HEIGHT_MIN),
    ("CHUNK_HEIGHT_MAX", tile_const.HEIGHT_MAX),
    ("CHUNK_ROTATION_COUNT", tile_const.ROTATION_COUNT),
    ("CHUNK_NAME_PATTERN", tile_const.CHUNK_NAME_PATTERN),
    ("CHUNK_TEXT_PATTERN", tile_const.CHUNK_TEXT_PATTERN),
    ("CHUNK_TEXT_MAX_CHARS", tile_const.CHUNK_TEXT_MAX_CHARS),
    # The look of one chunk object (10/16/2026). Both chunk file readers,
    # the entity pool, the scenery, and the terrain editor read these.
    ("OBJECT_LOOK_KEY", tile_const.OBJECT_LOOK_KEY),
    ("LOOK_VARIANT_KEY", tile_const.LOOK_VARIANT_KEY),
    ("LOOK_SCALE_KEY", tile_const.LOOK_SCALE_KEY),
    ("LOOK_TURN_KEY", tile_const.LOOK_TURN_KEY),
    ("LOOK_OFFSET_KEY", tile_const.LOOK_OFFSET_KEY),
    ("LOOK_VARIANT_ANY", tile_const.LOOK_VARIANT_ANY),
    ("LOOK_SCALE_UNIT", tile_const.LOOK_SCALE_UNIT),
    ("LOOK_SCALE_MIN", tile_const.LOOK_SCALE_MIN),
    ("LOOK_SCALE_MAX", tile_const.LOOK_SCALE_MAX),
    ("LOOK_TURN_MAX", tile_const.LOOK_TURN_MAX),
    ("LOOK_OFFSET_UNIT", tile_const.LOOK_OFFSET_UNIT),
    ("LOOK_OFFSET_MAX", tile_const.LOOK_OFFSET_MAX),
    ("LOOK_AXES", tile_const.LOOK_AXES),
    # The spawn of an item spawn object (10/21/2026). Both chunk file
    # readers and the terrain editor read these.
    ("OBJECT_SPAWN_KEY", tile_const.OBJECT_SPAWN_KEY),
    ("SPAWN_ITEM_KEY", tile_const.SPAWN_ITEM_KEY),
    ("SPAWN_QUANTITY_KEY", tile_const.SPAWN_QUANTITY_KEY),
    ("SPAWN_RESPAWN_KEY", tile_const.SPAWN_RESPAWN_KEY),
    ("SPAWN_QUANTITY_UNIT", tile_const.SPAWN_QUANTITY_UNIT),
    ("SPAWN_QUANTITY_MAX", tile_const.SPAWN_QUANTITY_MAX),
    ("SPAWN_QUANTITY_BOUNDS", tile_const.SPAWN_QUANTITY_BOUNDS),
    ("SPAWN_RESPAWN_MIN", tile_const.SPAWN_RESPAWN_MIN),
    ("SPAWN_RESPAWN_MAX", tile_const.SPAWN_RESPAWN_MAX),
    ("CHUNK_FILE_TEMPLATE", tile_const.CHUNK_FILE_TEMPLATE),
    ("CHUNK_DIRECTORY", tile_const.CHUNK_DIRECTORY),
    ("STRUCTURE_DIRECTORY", tile_const.STRUCTURE_DIRECTORY),
    ("STRUCTURE_FILE_SUFFIX", tile_const.STRUCTURE_FILE_SUFFIX),
    ("STRUCTURE_FORMAT_VERSION", tile_const.STRUCTURE_FORMAT_VERSION),
    # The table files (10/14/2026). The terrain editor reads and writes them.
    ("TILE_TABLE_DIRECTORY", tile_const.TABLE_DIRECTORY),
    ("TILE_TABLE_FILE_SUFFIX", tile_const.TABLE_FILE_SUFFIX),
    ("TILE_TABLE_FORMAT", tile_const.TABLE_FORMAT_VERSION),
    ("TILE_SYNC_STAMP_FILE", tile_const.SYNC_STAMP_FILE),
    # The world versions (10/28/2026). The Versions tab of the terrain
    # editor reads and writes the shelf.
    ("TILE_VERSION_DIRECTORY", tile_const.VERSION_DIRECTORY),
    ("TILE_VERSION_META_FILE", tile_const.VERSION_META_FILE),
    ("TILE_VERSION_FORMAT", tile_const.VERSION_FORMAT_VERSION),
    ("TILE_VERSION_NOTE_MAX_CHARS", tile_const.VERSION_NOTE_MAX_CHARS),
    ("CHUNK_STREAM_RADIUS", tile_const.STREAM_RADIUS_CHUNKS),
    ("TILE_WORLD_Z", tile_const.WORLD_Z),
    # The client draws a triangle steeper than this as a cliff face.
    ("TILE_WALK_LIMIT", tile_const.WALK_LIMIT),
    ("TILE_FLAG_BLOCKED", tile_const.FLAG_BLOCKED),
    ("TILE_FLAG_WATER", tile_const.FLAG_WATER),
    ("TILE_FLAG_WALL_NORTH", tile_const.FLAG_WALL_NORTH),
    ("TILE_FLAG_WALL_EAST", tile_const.FLAG_WALL_EAST),
    ("TILE_FLAG_WALL_SOUTH", tile_const.FLAG_WALL_SOUTH),
    ("TILE_FLAG_WALL_WEST", tile_const.FLAG_WALL_WEST),
    ("TILE_FLAGS_UNWALKABLE", tile_const.FLAGS_UNWALKABLE),
    ("TILE_FLAGS_WALLS", tile_const.FLAGS_WALLS),
    ("TILE_FLAGS_ALL", tile_const.FLAGS_ALL),
    ("OBJECT_CATEGORY_FACILITY", tile_const.OBJECT_CATEGORY_FACILITY),
    ("OBJECT_CATEGORY_GATHERING", tile_const.OBJECT_CATEGORY_GATHERING),
    ("OBJECT_CATEGORY_LANDMARK", tile_const.OBJECT_CATEGORY_LANDMARK),
    ("OBJECT_CATEGORY_NPC", tile_const.OBJECT_CATEGORY_NPC),
    ("OBJECT_CATEGORY_SIGN", tile_const.OBJECT_CATEGORY_SIGN),
    ("OBJECT_CATEGORY_TRANSITION", tile_const.OBJECT_CATEGORY_TRANSITION),
    ("OBJECT_CATEGORY_CLIMB", tile_const.OBJECT_CATEGORY_CLIMB),
    ("OBJECT_CATEGORY_DECOR", tile_const.OBJECT_CATEGORY_DECOR),
    ("OBJECT_CATEGORY_ITEM_SPAWN", tile_const.OBJECT_CATEGORY_ITEM_SPAWN),
    ("OBJECT_TEXT_CATEGORY", tile_const.OBJECT_TEXT_CATEGORY),
    ("OBJECT_SPAWN_CATEGORY", tile_const.OBJECT_SPAWN_CATEGORY),
    ("OBJECT_SIGNPOST_KIND", kind_table.SIGNPOST_KIND),
    ("OBJECT_ITEM_SPAWN_KIND", kind_table.ITEM_SPAWN_KIND),
    ("SCENERY_LADDER", tile_const.SCENERY_LADDER),
    ("SCENERY_STAIRS", tile_const.SCENERY_STAIRS),
    ("SCENERY_HATCH", tile_const.SCENERY_HATCH),
    ("SCENERY_STAIRS_TOP", tile_const.SCENERY_STAIRS_TOP),
    ("SCENERY_CRATE", tile_const.SCENERY_CRATE),
    ("SCENERY_TABLE", tile_const.SCENERY_TABLE),
    ("SCENERY_LAMP_POST", tile_const.SCENERY_LAMP_POST),
    ("SCENERY_OIL_LAMP", tile_const.SCENERY_OIL_LAMP),
    ("SCENERY_TORCH", tile_const.SCENERY_TORCH),
    ("TILE_DEFAULT_FLOOR", floor_table.DEFAULT_FLOOR_TYPE),
    ("TILE_DEFAULT_AREA", area_table.DEFAULT_AREA),
    # The style of each tile of a chunk file of format 1 (DESIGN-0013).
    ("TILE_DEFAULT_WALL_STYLE", tile_const.DEFAULT_WALL_STYLE),
    # Planes (Phase 7). The client reads the plane of the player from the
    # room Z, and draws no triangle on a void tile.
    ("TILE_GROUND_PLANE", tile_const.GROUND_PLANE),
    ("TILE_PLANE_Z_TEMPLATE", tile_const.PLANE_Z_TEMPLATE),
    ("TILE_VOID_FLOOR", floor_table.VOID_FLOOR_TYPE),
    ("TILE_RESPAWN_KIND", kind_table.RESPAWN_KIND),
    ("CLIMB_UP", tile_const.CLIMB_UP),
    ("CLIMB_DOWN", tile_const.CLIMB_DOWN),
    # The rules of world/tile_checks.py. The editor runs the same rules.
    ("TILE_CHECK_UNKNOWN_KIND", tile_checks.RULE_UNKNOWN_KIND),
    ("TILE_CHECK_OBJECT_UNWALKABLE", tile_checks.RULE_OBJECT_UNWALKABLE),
    ("TILE_CHECK_TRANSITION_LANDING", tile_checks.RULE_TRANSITION_LANDING),
    ("TILE_CHECK_CLIMB_LANDING", tile_checks.RULE_CLIMB_LANDING),
    ("TILE_CHECK_VOID_OPEN", tile_checks.RULE_VOID_OPEN),
    ("TILE_CHECK_RESPAWN_COUNT", tile_checks.RULE_RESPAWN_COUNT),
    ("TILE_CHECK_SIGN_TEXT", tile_checks.RULE_SIGN_TEXT),
    ("TILE_CHECK_WALL_ON_VOID", tile_checks.RULE_WALL_ON_VOID),
    ("TILE_CHECK_UNREACHABLE", tile_checks.RULE_UNREACHABLE),
    ("TILE_CHECK_ROOF_WALKABLE", tile_checks.RULE_ROOF_WALKABLE),
    ("TILE_CHECK_SPAWN_TABLE", tile_checks.RULE_SPAWN_TABLE),
    ("TILE_CHECK_SPAWN_ITEM", tile_checks.RULE_SPAWN_ITEM),
)

# The names that the Godot editor paints and places (DESIGN-0011 section 6.3).
# The owners are the three data tables under world/. Each list keeps the order
# of its table, not the alphabet, because the editor lists them in that order.
# The kinds are a map, kind -> category, so the editor can group its markers.
_TILE_GRID_LIST_EXPORTS: tuple = (
    ("TILE_FLOOR_TYPES", tuple(floor_table.FLOOR_TYPES)),
    # The client draws no cliff colour on these (DESIGN-0013 section 6.2).
    ("TILE_ROOF_FLOOR_TYPES", floor_table.ROOF_FLOOR_TYPES),
    ("TILE_AREAS", tuple(area_table.AREAS)),
    ("TILE_WALL_STYLES", tuple(wall_table.WALL_STYLES)),
    ("OBJECT_CATEGORIES", tile_const.OBJECT_CATEGORIES),
    ("TILE_CHECK_RULES", tile_checks.RULES),
    ("TILE_CHECK_NOTE_RULES", tile_checks.NOTE_RULES),
    ("SCENERY_PRIMITIVES", tile_const.SCENERY_PRIMITIVES),
)

# The target of each transition and the ways of each climb let the editor
# draw each link and run the checks of world/tile_checks.py. The scenery of a
# kind is the model or the primitive that the client stands on its tile. A
# kind with no target, no climb, or no scenery has no row in that map.
_TILE_GRID_MAP_EXPORTS: tuple = (
    ("OBJECT_KINDS", tuple((key, kind.category)
                           for key, kind in kind_table.OBJECT_KINDS.items())),
    # The legend of the world map names each map icon with these words.
    ("OBJECT_CATEGORY_LABELS", tuple(tile_const.OBJECT_CATEGORY_LABELS.items())),
    ("OBJECT_KIND_TARGETS", tuple((key, kind.target)
                                  for key, kind in kind_table.OBJECT_KINDS.items()
                                  if kind.target)),
    ("OBJECT_KIND_CLIMBS", tuple((key, kind.climbs)
                                 for key, kind in kind_table.OBJECT_KINDS.items()
                                 if kind.climbs)),
    # The tiles of each flight of stairs. The client draws the flight over
    # them, and the editor finds the landing (Nick, 10/16/2026).
    ("OBJECT_KIND_CLIMB_RUNS", tuple((key, kind.run)
                                     for key, kind in kind_table.OBJECT_KINDS.items()
                                     if kind.run)),
    ("CHUNK_ROTATION_STEPS", tuple(enumerate(tile_const.ROTATION_STEPS))),
    ("OBJECT_KIND_SCENERY", tuple((key, kind.scenery)
                                  for key, kind in kind_table.OBJECT_KINDS.items()
                                  if kind.scenery)),
    # Only the terrain editor reads it, to draw the entity of a kind.
    ("OBJECT_KIND_PREVIEW", tuple((key, kind.preview)
                                  for key, kind in kind_table.OBJECT_KINDS.items()
                                  if kind.preview)),
    ("CLIMB_PLANE_STEPS", tuple(tile_const.CLIMB_PLANE_STEPS.items())),
    # Each table file, and the fields of its rows in the order of the row
    # class. The Tables tab of the terrain editor builds its form from it.
    ("TILE_TABLE_FIELDS", tuple(
        (module.TABLE_NAME, table_file.field_names(row_class))
        for module, row_class in (
            (area_table, area_table.Area),
            (floor_table, floor_table.FloorType),
            (wall_table, wall_table.WallStyle),
            (decor_table, decor_table.DecorKind)))),
)

_LANGUAGE_GD: str = "gd"

_SYNTAX_BY_LANGUAGE: dict = {
    _LANGUAGE_GD: _GD_SYNTAX,
}

# The game dir (blackout/), three levels up from systems/interface/statefeed/clientexport.py.
_GAME_DIR: str = _os.path.dirname(
    _os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))))

# The repo root. The Godot client is a sibling of the game dir, not inside it.
_REPO_ROOT: str = _os.path.dirname(_GAME_DIR)

# language -> where its rendered module is written.
#
# THIS LIVES HERE, not in scripts/export_client_constants.py, even though the
# script is the only thing that writes them. Two callers need the table -- the
# script, and the test that asserts the committed copy is current -- and
# CLAUDE.md marks blackout/scripts/ import-unsafe, so the test cannot read it
# from there. Putting it in the pure module gives it one owner that both can
# import, and leaves the script genuinely thin.
_OUTPUT_PATHS: dict = {
    _LANGUAGE_GD: _os.path.join(
        _REPO_ROOT, "godot", "autoload", "blackout_constants.gd"),
}


# ─── Private helper routines ─────────────────────────────────────────────────

def _quote(value) -> str:
    """
    Purpose: Render one scalar as a literal both target languages accept.

    Entry:
        value - a str, int or float.

    Exit/Returns:
        The literal as source text.

    Module Globals:
        None

    Methodology:
        Strings are double-quoted with backslashes and quotes escaped; numbers
        are passed through. Every target language agrees on all three forms,
        which is why there is one routine rather than one per language.

        A value this cannot render raises rather than guessing. Everything
        exported today is a plain scalar, and the failure mode of guessing --
        a client constant that is subtly the wrong type -- is worse than a
        loud refusal at render time.

    Notes/References:
        None
    """
    if isinstance(value, bool):
        raise TypeError("booleans are not exported; no client constant needs one")

    if isinstance(value, (int, float)):
        return str(value)

    if isinstance(value, str):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return '"%s"' % escaped

    raise TypeError("cannot render %r as a client literal" % (value,))


def _render_list(values, syntax: dict) -> str:
    """
    Purpose: Render a sequence of scalars as a list literal.

    Entry:
        values - an iterable of scalars.
        syntax - one of the _*_SYNTAX tables.

    Exit/Returns:
        The list literal on one line.

    Module Globals:
        None

    Methodology:
        One line rather than one entry per line. These lists are short and are
        read as a set rather than scanned, so the compact form is easier to
        diff when a channel is added.

    Notes/References:
        None
    """
    rendered = [_quote(value) for value in values]

    return "%s%s%s" % (
        syntax["list_open"], ", ".join(rendered), syntax["list_close"])


def _render_map(pairs, syntax: dict, indent: str) -> str:
    """
    Purpose: Render a sequence of (key, value) pairs as a map literal.

    Entry:
        pairs  - an iterable of (scalar, value) tuples, in the order to write.
                 A value is a scalar, or a tuple of scalars, which renders as
                 a list.
        syntax - one of the _*_SYNTAX tables.
        indent - the leading whitespace of the declaration.

    Exit/Returns:
        The map literal, one pair on each line, with no trailing newline.

    Module Globals:
        None

    Methodology:
        1. Open the map on the declaration line.
        2. Write each pair on its own line, one tab deeper.
        3. Close the map at the indent of the declaration.

    Notes/References:
        One pair on each line, not one line for the map. A map grows one row
        at a time, and then a diff shows the one row.

    Author: Nick Hobar
    Creation date: 09/24/2026
    """
    lines = [syntax["map_open"]]

    for key, value in pairs:
        if isinstance(value, tuple):
            rendered = _render_list(value, syntax)
        else:
            rendered = _quote(value)

        pair = syntax["pair"] % (_quote(key), rendered)

        lines.append("%s\t%s," % (indent, pair))

    lines.append(indent + syntax["map_close"])

    return "\n".join(lines)


def _render_header(syntax: dict) -> str:
    """
    Purpose: Render the do-not-edit banner in the target language's comments.

    Entry:
        syntax - one of the _*_SYNTAX tables.

    Exit/Returns:
        The banner, newline-terminated.

    Module Globals:
        _HEADER_LINES read.

    Methodology:
        Prefix each line with the language's comment marker, trimming the
        trailing space off blank lines so the output carries no whitespace at
        end of line.

    Notes/References:
        None
    """
    marker = syntax["comment"]
    lines = []

    for line in _HEADER_LINES:
        lines.append(("%s %s" % (marker, line)).rstrip())

    return "\n".join(lines) + "\n"


def _render_body(syntax: dict, indent: str) -> str:
    """
    Purpose: Render every exported constant, in group order.

    Entry:
        syntax - one of the _*_SYNTAX tables.
        indent - the leading whitespace each declaration carries.

    Exit/Returns:
        The declarations as source text, newline-terminated.

    Module Globals:
        _CHANNEL_EXPORTS, _KIND_EXPORTS, _ITEM_FAMILY_EXPORTS,
        _LABEL_KIND_EXPORTS, _TILE_KIND_EXPORTS, _MOMENT_EXPORTS,
        _MESSAGE_TYPE_EXPORTS, _CLOCK_EXPORTS, _TILE_GRID_EXPORTS, _TILE_GRID_LIST_EXPORTS,
        _TILE_GRID_MAP_EXPORTS, _SCALAR_EXPORTS read.

    Methodology:
        Walk the export tables in the order they are declared above,
        writing a section comment before each so the generated file reads the
        way constants.py does. Three derived lists follow: every subscribable
        channel, every item family and every message type, so a client can
        iterate rather than rebuild the set by hand from the individual names.

    Notes/References:
        The section order mirrors constants.py deliberately; see
        _CHANNEL_EXPORTS.
    """
    marker = syntax["comment"]
    declare = syntax["declare"]
    lines = []

    def section(title, exports):
        lines.append("%s%s %s" % (indent, marker, title))

        for name, value in exports:
            lines.append(indent + declare % (name, _quote(value)))

        lines.append("")

    section("Feed channels.", _CHANNEL_EXPORTS)
    section("Asset kinds -- the client's mesh `family` vocabulary.",
            _KIND_EXPORTS)
    section("Item families.", _ITEM_FAMILY_EXPORTS)
    section("World label kinds -- what sort of text an entity's `label` is.",
            _LABEL_KIND_EXPORTS)
    section("Tile action kinds -- what a click does to a walk in progress.",
            _TILE_KIND_EXPORTS)
    section("Game moments -- what a client can mark with a sound.",
            _MOMENT_EXPORTS)
    section("Text routing -- what a line of game text is ABOUT. Which tab "
            "shows it is the client's own.", _MESSAGE_TYPE_EXPORTS)
    section("The server clock. One tile per tick is walking speed. "
            "MAX_TILES_PER_TICK is the speed cap.", _CLOCK_EXPORTS)
    section("The tile grid and its chunk file. DESIGN-0011 section 6.2.",
            _TILE_GRID_EXPORTS)

    lines.append("%s%s What the terrain editor paints and places. The order is"
                 % (indent, marker))
    lines.append("%s%s the order of each table under world/." % (indent, marker))

    for name, values in _TILE_GRID_LIST_EXPORTS:
        lines.append(indent + declare % (name, _render_list(values, syntax)))

    for name, pairs in _TILE_GRID_MAP_EXPORTS:
        lines.append(indent + declare % (name, _render_map(pairs, syntax, indent)))

    lines.append("")
    section("Everything else.", _SCALAR_EXPORTS)

    lines.append("%s%s Derived sets, so a client can iterate rather than"
                 % (indent, marker))
    lines.append("%s%s rebuild these from the names above." % (indent, marker))
    lines.append(indent + declare % (
        "SUBSCRIBABLE_CHANNELS",
        _render_list(sorted(const.SUBSCRIBABLE_CHANNELS), syntax)))
    lines.append(indent + declare % (
        "ITEM_FAMILIES",
        _render_list(sorted(const.ITEM_FAMILIES), syntax)))
    lines.append(indent + declare % (
        "MESSAGE_TYPES",
        _render_list(sorted(const.MESSAGE_TYPES), syntax)))
    lines.append("")

    return "\n".join(lines)


# ─── Public interface ────────────────────────────────────────────────────────

def render(language: str) -> str:
    """
    Purpose: Render the client constants module for one target language.

    Entry:
        language - "gd".

    Exit/Returns:
        The complete file contents, newline-terminated. Writes nothing.

    Module Globals:
        _SYNTAX_BY_LANGUAGE read.

    Methodology:
        Banner, then the language's module wrapper around the shared body.
        The GDScript form is a bare `const` block, which is what a Godot
        autoload or a preloaded script wants; it has no wrapper to add.

    Notes/References:
        Raises ValueError for an unknown language rather than defaulting, so a
        typo in the export script fails loudly instead of rendering nothing
        useful.
    """
    syntax = _SYNTAX_BY_LANGUAGE.get(language)

    if syntax is None:
        raise ValueError(
            "unknown client language %r; expected one of %s"
            % (language, sorted(_SYNTAX_BY_LANGUAGE)))

    parts = [_render_header(syntax)]

    if syntax["open"]:
        parts.append(syntax["open"])

    parts.append(_render_body(syntax, syntax["indent"]))

    if syntax["close"]:
        parts.append(syntax["close"])

    return "\n".join(parts).rstrip("\n") + "\n"


def languages() -> tuple:
    """
    Purpose: Every language render() accepts.

    Entry:
        None.

    Exit/Returns:
        A tuple of language keys.

    Module Globals:
        _SYNTAX_BY_LANGUAGE read.

    Methodology:
        Sorted for a stable order, so a caller iterating them writes files in
        the same order every run.

    Notes/References:
        The export script and the drift test both iterate this rather than
        naming languages, so adding a client means adding a syntax table and
        an output path and nothing else.
    """
    return tuple(sorted(_SYNTAX_BY_LANGUAGE))


def output_paths() -> dict:
    """
    Purpose: Where each rendered module is written.

    Entry:
        None.

    Exit/Returns:
        A fresh dict of language -> absolute path. A copy, so a caller cannot
        redirect the exporter by mutating what it was handed.

    Module Globals:
        _OUTPUT_PATHS read.

    Methodology:
        Straight copy. The reason the table lives in this module rather than in
        the script that writes the files is documented on _OUTPUT_PATHS.

    Notes/References:
        A language present in languages() and absent here is a client someone
        taught the renderer about without saying where its file goes; the test
        suite asserts the two agree rather than leaving the exporter to skip it.
    """
    return dict(_OUTPUT_PATHS)
