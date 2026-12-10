class_name ClientSettings
extends RefCounted
## What the player has chosen about how the client looks, saved between runs.
##
## Backed by [ConfigFile] under `user://`, which is Godot's own settings format
## and its own per-platform writable location — including the web export, where
## `user://` is IndexedDB and persists across page loads. Nothing here needed
## inventing; the webclient's equivalent was a plugin plus a server round trip.
##
## ## Only what is genuinely the player's
##
## Font size, UI scale, how bright the world draws, which panes are shown, how
## big the player made a box and where they put it, where a clicked skill's
## detail is shown, and how loud sound effects play — and
## deliberately nothing else. Everything the client draws from the feed belongs to the
## server, and a setting that duplicated one would be a second owner of it. The
## line is the same one the whole client is built on: the server says what is
## true, the player says how it looks. Hiding a pane does not unsubscribe from
## a channel or change a single fact; it decides what is drawn, which is why it
## belongs here and not in a message to the server.
##
## ## Every value is clamped on the way in
##
## A hand-edited config, or one written by an older build, must not be able to
## produce a font of size 0 or a UI scaled to 40x — both of which render a
## client the player cannot use to fix the setting that broke it. Clamping on
## READ rather than only on write is what makes that unreachable.

## Where the file lives. `user://` resolves per platform, and on web it is
## backed by IndexedDB rather than a filesystem.
const DEFAULT_PATH := "user://client.cfg"

const SECTION := "display"

## Sound gets its own section: a volume is not a display setting, and a file
## read by hand should say which is which.
const AUDIO_SECTION := "audio"

const KEY_FONT_SIZE := "font_size"
const KEY_UI_SCALE := "ui_scale"
const KEY_SHOW_WORLD := "show_world"
const KEY_SHOW_INVENTORY := "show_inventory"
const KEY_SKILL_DETAIL := "skill_detail"
const KEY_SFX_VOLUME := "sfx_volume"
const KEY_MUSIC_VOLUME := "music_volume"
const KEY_MUSIC_MODE := "music_mode"
const KEY_MUSIC_TRACK := "music_track"
const KEY_SHOW_XP_DROPS := "show_xp_drops"
const KEY_SHOW_SKILL_RATES := "show_skill_rates"
const KEY_SMOOTH_MOVEMENT := "smooth_movement"
const KEY_CAMERA_RELATIVE_KEYS := "camera_relative_keys"
const KEY_CTRL_CLICK_SWAPS_RUN := "ctrl_click_swaps_run"
const KEY_HIDE_ROOFS := "hide_roofs"
const KEY_AMOUNT_SIZE := "amount_size"
const KEY_POPUP_RECT := "popup_rect"
const KEY_MINIMAP_RADIUS := "minimap_radius"
const KEY_SHOW_WALK_PATH := "show_walk_path"
const KEY_SHOW_COORDINATES := "show_coordinates"
const KEY_MINIMAP_ROTATES := "minimap_rotates"
const KEY_SHOW_PERFORMANCE := "show_performance"
const KEY_SHIFT_CLICK_DROP := "shift_click_drop"
const KEY_BRIGHTNESS := "brightness"

## The chat interface gets its own section: which mode a typed line goes to,
## and which tabs the player hid from All. See [ChatModes] and [ChatTabs].
const CHAT_SECTION := "chat"
const KEY_CHAT_MODE := "mode"
const KEY_CHAT_HIDDEN := "hidden_from_all"

## The world map gets its own section. It keeps the rect of the box, the
## legend toggle, and the hidden map icons. See [WorldMapView].
const WORLD_MAP_SECTION := "world_map"
const KEY_WORLD_MAP_RECT := "rect"
const KEY_WORLD_MAP_LEGEND := "legend"
const KEY_WORLD_MAP_HIDDEN := "hidden_icons"

## The HUD layout gets its own section. See [HudLayout].
const LAYOUT_SECTION := "layout"
const KEY_LAYOUT := "current"
const KEY_LAYOUT_PRESETS := "presets"

## The dock sizes that builds before 09/29/2026 saved, by the HUD element that
## takes each one now. [method load_from_disk] reads them one time, into the
## layout. The next save writes a new file without them.
const LEGACY_DOCK_SIZES := {
	HudElements.PANEL: "panel_size",
	HudElements.LOG: "console_size",
}

## The most layout presets that the player can keep, and the longest name.
const MAX_LAYOUT_PRESETS := 20
const MAX_PRESET_NAME := 32

const DEFAULT_FONT_SIZE := 14
const MIN_FONT_SIZE := 9
const MAX_FONT_SIZE := 28

## Whole-interface zoom, the native answer to what browser zoom did for free.
## `Window.content_scale_factor` scales layout as well as glyphs, so it is a
## real zoom rather than a font change.
const DEFAULT_UI_SCALE := 1.0
const MIN_UI_SCALE := 0.75
const MAX_UI_SCALE := 2.0

## The screen density at a scale of 1, in dots per inch. The scale before the
## player picks one is the DPI of the screen over this. See
## [method ui_scale_for_dpi].
const REFERENCE_DPI := 96.0

## The step of a scale from the screen, so a first run gives 125% and not 127%.
const SCREEN_SCALE_STEP := 0.25

## How bright the world pane draws (10/29/2026). 1.0 draws the world as the
## area looks made it. A value above 1.0 lifts the dark tones the most, so a
## player can see into a dark room. A value below 1.0 makes the world darker.
##
## A LOOK, and it stops at the world pane. The HUD, the minimap, and the item
## icons keep their colours. The area looks and the Look tab of the terrain
## editor do not see it, so an author tunes a look at 1.0 for every player.
## [WorldBrightness] turns the value into pixels.
##
## The range is a pick (10/29/2026), not a rule from the vault. Past 1.75 the
## darkest tones turn into visible steps.
const DEFAULT_BRIGHTNESS := 1.0
const MIN_BRIGHTNESS := 0.50
const MAX_BRIGHTNESS := 1.75

## Whether the 3D world and inventory panes are drawn at all.
##
## On by default: they are the reason this client exists. Off is the text-only
## mode the webclient had for free — GoldenLayout let a player close the 3D
## pane, and `blackout3d.js` states in its own header that closing it changes
## nothing about play, because the text channel is the authoritative view and
## the panes only mirror it. Godot's layout is authored rather than dockable, so
## that escape hatch has to be built; this is it.
##
## Honest limit: this covers a player who does not WANT the panes, or whose
## machine struggles with them. It is not a recovery from a renderer that
## refuses to start, because Godot itself will not boot without a working
## context — there is no client left at that point to read a setting.
const DEFAULT_SHOW_WORLD := true

## Whether the carried grid and the paper doll are drawn.
##
## SEPARATE from show_world, and it was one bool until 08/28/2026. Hiding
## "the 3D panes" hid the world and the bag together, so a player who wanted
## their inventory without the diorama -- the common case on a slow machine,
## since the world pane redraws every tile every frame and the bag redraws when
## the bag changes -- had no setting at all. Two facts, two bools.
const DEFAULT_SHOW_INVENTORY := true

## Where a clicked skill's detail is shown: in the pane, in the game log, or
## both.
##
## THIS IS A PRESENTATION CHOICE, WHICH IS WHY IT IS HERE. The two destinations
## show the same facts from the same server description — the pane draws the
## structured `char_skills` row, the log prints the `skills <skill>` sheet the
## server renders. Neither is a different truth, so choosing between them is
## the player saying how it looks, which is the line every setting in this file
## sits on.
##
## Both by default. A player who has never opened Options should discover both
## halves exist; someone who finds the log noisy turns it off, and someone who
## reads mostly text turns the pane off. The middle case — a player who wants
## neither — is not offered, because a click that does nothing is a broken
## grid rather than a preference.
##
## `pane` SENDS NOTHING, and it has to be that way rather than "send anyway and
## draw the sheet too". The server cannot be asked for a skill quietly: the
## command that produces the sheet produces it IN THE LOG, which is the thing
## `pane` exists to avoid. So the mode is not "where is the answer shown" but
## "which answer is asked for", and each mode asks for exactly what it will
## show.
##
## The honest cost is that `pane` draws from the last `char_skills` snapshot,
## so its XP figures are as current as the last level change, resync or
## `skills`. That is affordable only because the server ships each row COMPLETE
## -- levels, curve and the whole unlock ladder -- which is the same reason a
## click needs no round trip at all. A mode that had to fetch would be a mode
## that could show a spinner.
const SKILL_DETAIL_PANE := "pane"
const SKILL_DETAIL_LOG := "log"
const SKILL_DETAIL_BOTH := "both"

## Every legal value, in the order Options offers them. A value outside this is
## clamped to the default on read; see [method _clamp_skill_detail].
const SKILL_DETAIL_MODES: Array[String] = [
	SKILL_DETAIL_BOTH, SKILL_DETAIL_PANE, SKILL_DETAIL_LOG]

const DEFAULT_SKILL_DETAIL := SKILL_DETAIL_BOTH

## How loud every sound effect plays, LINEAR from silent (0.0) to as mixed (1.0).
##
## Linear and not decibels, because a slider in decibels crowds every audible
## change into its last quarter. Turning this into a bus level is
## [method SoundCues.apply_volume]'s job, not this file's -- this stores what
## the player chose, the bus owner decides what that means to the mixer.
##
## Capped at 1.0 rather than allowing a boost: above the authored mix is where
## clips start to clip, and a louder game is the operating system's slider.
const DEFAULT_SFX_VOLUME := 0.8
const MIN_SFX_VOLUME := 0.0
const MAX_SFX_VOLUME := 1.0

## How loud the music plays, LINEAR, on the same scale as the sound effects
## (DESIGN-0016). Under the effects by default, so a hit still reads over
## the track. The bounds are the ones of the effects, and so is the clamp.
const DEFAULT_MUSIC_VOLUME := 0.6

## The modes of the music player, and the chosen track of Single mode. The
## mode is the DEVICE's, as the volume is: a laptop with no speakers wants
## silence, and the same account on a desktop wants the area. Thus, nothing
## here reaches the server. The server owns the list of the tracks, and the
## client owns the play. See [MusicPlayer].
##
## Area plays a track of the area that the character stands in. Shuffle
## plays any unlocked track. Single loops one chosen track. The names are
## this client's own, and no server constant spells them.
const MUSIC_MODE_AREA := "area"
const MUSIC_MODE_SHUFFLE := "shuffle"
const MUSIC_MODE_SINGLE := "single"

## Every legal mode, in the order the Music tab offers them. A value outside
## this is clamped to the default on read.
const MUSIC_MODES: Array[String] = [
	MUSIC_MODE_AREA, MUSIC_MODE_SHUFFLE, MUSIC_MODE_SINGLE]

const DEFAULT_MUSIC_MODE := MUSIC_MODE_AREA

## The track key of Single mode. Empty in the two other modes, and empty
## when the player never chose one. A key the server no longer sends is
## not an error here: the player treats it as silence.
const DEFAULT_MUSIC_TRACK := ""

## Whether XP drops, the session tracker and the progress bar are drawn over the
## world.
##
## On by default, as OSRS ships its drops: a player should see what an action
## earned without first finding a setting. Hiding it unsubscribes from nothing --
## the tracker keeps counting, so turning it back on shows the session so far
## rather than one that restarted.
const DEFAULT_SHOW_XP_DROPS := true

## Whether the performance view is drawn over the world: the frame rate and
## the frame time of this client, and the interval and the work of each
## server tick, each as a graph.
##
## Off by default. It is a tool for a player with a stutter to report, and
## for Nick. Turning it on also asks the server for `blackout_tick_perf`,
## which is the one channel that costs a message on every tick. Thus, this
## is the one display setting that the console turns into a subscription.
## See [method Console._sync_performance_subscription].
const DEFAULT_SHOW_PERFORMANCE := false

## Whether the tracker lists XP per hour for each skill trained this session.
##
## Off by default. The session rate answers "is this worth my time"; a row per
## skill is for a player comparing methods, and on a fight that trains three
## skills it is three more lines over the world.
const DEFAULT_SHOW_SKILL_RATES := false

## Whether a figure SLIDES between tiles instead of appearing on each one.
##
## On by default. A step per tick drawn as a jump per tick is what the client
## did until 09/20/2026, and it reads as teleporting rather than as walking.
##
## ## Why this is one setting and not two
##
## The animation draws a figure away from the square the server has it on, and
## every command a player gives is resolved against that square. So the client
## marks the true tile for as long as a figure is off it -- see [TrueTileMark].
## The mark is not separately switchable, and that is deliberate: it exists to
## repay what the animation costs, so a player who could keep the animation and
## drop the mark would be choosing to be told less than the server says. With
## the animation off there is nothing to repay, and no mark is drawn.
##
## It is a LOOK, which is why it lives here. The server sends one tile per
## tick either way, this client asks for nothing extra, and a player who turns
## it off sees exactly the same facts one frame sooner.
const DEFAULT_SMOOTH_MOVEMENT := true

## Turn the movement keys with the camera: W walks where the camera looks,
## not to the north. Off by default, so W is north, as on the website and in
## the help. The server gets a plain direction word either way
## ([method MovementKeys.steered]).
const DEFAULT_CAMERA_RELATIVE_KEYS := false

## Whether Ctrl + left click walks with run on, and runs with run off
## (10/20/2026). OSRS does the same on a Ctrl + click.
##
## On by default, as in OSRS. The click changes the pace of one walk only,
## and nothing is lost when a player presses Ctrl by mistake. With it off, a
## Ctrl + left click is a plain click.
##
## A GESTURE, not a fact. The server spells the paced walk
## ([code]TILE_PACED_WALK_TEMPLATE[/code]), and the click fills in the pace
## that is not the run toggle ([method WorldState.swapped_pace]). The setting
## stays on this machine.
const DEFAULT_CTRL_CLICK_SWAPS_RUN := true

## Hide every plane above the plane of the player (DESIGN-0011 Phase 7b), as
## the OSRS "Hide roofs" setting does. On by default (Nick, 09/26/2026): with
## it off, the floor above hides a player who stands indoors.
##
## A hidden plane keeps its shadow (Nick, 10/20/2026). Thus a room keeps the
## light that its roof gives it. [TerrainView] owns the hide.
##
## The setting does not count under the ground (11/28/2026). The ground over
## a tunnel always hides, or no camera shows the player.
##
## A LOOK, like [constant DEFAULT_SMOOTH_MOVEMENT]. The server sends every
## plane either way.
const DEFAULT_HIDE_ROOFS := true

## How many tiles the minimap shows on each side of the player: its zoom.
##
## A LOOK. The steps are [constant MinimapView.ZOOM_RADII], and the pane owns
## them. This file keeps the step the player left and clamps a hand-edited
## number into the range of the steps. The pane then snaps it to the nearest
## step. 20 is the window that the minimap had before it could zoom.
const DEFAULT_MINIMAP_RADIUS := 20

## Whether the minimap and the world map draw the walk path (09/28/2026).
##
## Off by default. The destination marker always shows, as in OSRS. The path is
## the extra that Nick asked for as a toggle. The server sends the path either
## way, so the toggle hides a line and changes no fact.
const DEFAULT_SHOW_WALK_PATH := false

## Whether the minimap and the world map show the position readout
## (10/21/2026). The readout gives the tile and the plane of the player.
##
## Off by default, so the corner of the minimap stays clear. The XY button on
## each map turns it on or off. Both buttons write this one setting, as both
## maps read [member show_walk_path]. Thus, the two buttons cannot disagree. The server sends the position either way, so the toggle hides
## text and changes no fact.
const DEFAULT_SHOW_COORDINATES := false

## Whether the minimap turns with the camera (10/27/2026). With it off, the
## minimap keeps north at the top. With it on, the way the camera looks is at
## the top. The ground turns under the player as the camera orbits.
##
## Off by default, so a player who learned the map with north up sees no
## change. The world map never turns. The server sends the same chunks either
## way, so the toggle changes a look and no fact.
const DEFAULT_MINIMAP_ROTATES := false

## Whether Shift + left click on a carried item drops it (10/20/2026). The
## OSRS setting "Shift click to drop items" does the same.
##
## Off by default, as in OSRS. With it on, one slip of the hand puts an item
## on the floor. With it off, a Shift + left click is a plain click.
##
## A GESTURE, not a fact. Each row carries its Drop action under
## [code]INVENTORY_DROP_KEY[/code]. The cell sends that action, and the
## setting stays on this machine.
const DEFAULT_SHIFT_CLICK_DROP := false

## How big the player made the amount box, in pixels, or zero on either axis
## before they sized one.
##
## ## Why zero is the default and not a number
##
## The box asks one question with one spin box, and [AcceptDialog] wraps its
## controls: with no remembered size it opens at exactly the size of its own
## contents. A shipped default would be a number somebody picked, and every
## title makes the box a different width. Zero says "let it wrap", which is
## the first-run look the client already had.
##
## ## Why ONE size for every amount box
##
## Deposit X, Withdraw X, Sell X and the pop-up's X button all draw the same
## box with a different title. A size for each verb is a setting the player
## has to find four times to get one look, and none of the four boxes differs
## in what it holds.
##
## The size is read when the box CLOSES, one write for one box. A size read
## from the resize gesture would be a file write for each frame of the drag,
## which is the trap the dividers already document.
const DEFAULT_AMOUNT_SIZE := Vector2i.ZERO

## Where the player put the pop-up box, in the world pane's pixels, or an empty
## rect before the first drag.
##
## The rect survived a close and a reopen, and it died with the client. A player
## who moved the bank off their minimap set it again on every run.
##
## ## Pixels, not a part of the pane
##
## [method FloatingBox._place_box] already clamps a rect into the pane it has, and
## a rect saved by a wider window comes back too large for a narrow one. That
## clamp is therefore the ONE owner of "the box stays on screen", and it needs
## no help: it runs on every open, on every drag, and whenever the pane is
## resized. A rect stored as a fraction would be a second rule about the same
## thing, and the two would disagree the first time the minimum box size won.
##
## So the bounds below are not that rule. They only keep a hand-edited number
## sane.
const DEFAULT_POPUP_RECT := Rect2()

## Where the player put the world map box, as [constant DEFAULT_POPUP_RECT]
## is for the pop-up (10/19/2026). Each box keeps its own rect: a bank and a
## map that shared one rect would move each other.
const DEFAULT_WORLD_MAP_RECT := Rect2()

## Whether the world map shows its legend (10/19/2026). On by default, so a
## player who opens the map the first time sees what each icon means.
const DEFAULT_WORLD_MAP_LEGEND := true

## The longest category key of a hidden map icon that the file may keep. A
## fence around a text read from a file, as [constant MAX_CHAT_MODE_KEY] is.
const MAX_MAP_ICON_KEY := 64

## The largest pixel figure a saved box may carry, on any axis.
##
## Not a limit on a box the player can make -- the pane is that -- but a fence
## around a number read from a file. A width of 1e9 is a layout pass that
## allocates a rect no monitor can hold.
const MAX_BOX_PIXELS := 4000

## The key of the chat mode that the player picked. Empty is Command, the line
## sent as it is. A LOOK of the input and not a fact: the server sends the
## modes, and [ChatModes] gives Command until the kept mode exists.
const DEFAULT_CHAT_MODE := ""

## The longest chat mode key that the file may keep. A fence around a number
## read from a file, as [constant MAX_BOX_PIXELS] is.
const MAX_CHAT_MODE_KEY := 64

## The layout that the player gave the HUD: element key -> entry. Empty
## before the first edit. Each entry is partial. See [HudLayout].
##
## The layout editor writes it, and [HudArranger] reads it. Nothing else reads
## it, so a change of layout does not rebuild a pane.
const DEFAULT_LAYOUT := {}

## Emitted after any change, so every consumer redraws from one place.
signal changed

## Emitted when the layout changes from outside the arranger: a load, a
## reset, or a preset. [HudArranger] reads the layout again. It does not
## follow [signal changed], because it WRITES the layout, and a pane that is
## pushed the setting it writes is how a slider came to collapse its own pane.
signal layout_replaced

var font_size := DEFAULT_FONT_SIZE
var ui_scale := DEFAULT_UI_SCALE

## The scale before the player picks one, and the scale that Reset gives. See
## [method set_shipped_ui_scale].
var shipped_ui_scale := DEFAULT_UI_SCALE
var brightness := DEFAULT_BRIGHTNESS
var show_world := DEFAULT_SHOW_WORLD
var show_inventory := DEFAULT_SHOW_INVENTORY
var skill_detail := DEFAULT_SKILL_DETAIL
var sfx_volume := DEFAULT_SFX_VOLUME
var music_volume := DEFAULT_MUSIC_VOLUME
var music_mode := DEFAULT_MUSIC_MODE
var music_track := DEFAULT_MUSIC_TRACK
var show_xp_drops := DEFAULT_SHOW_XP_DROPS
var show_skill_rates := DEFAULT_SHOW_SKILL_RATES
var smooth_movement := DEFAULT_SMOOTH_MOVEMENT
var camera_relative_keys := DEFAULT_CAMERA_RELATIVE_KEYS
var ctrl_click_swaps_run := DEFAULT_CTRL_CLICK_SWAPS_RUN
var hide_roofs := DEFAULT_HIDE_ROOFS
var minimap_radius := DEFAULT_MINIMAP_RADIUS
var show_walk_path := DEFAULT_SHOW_WALK_PATH
var show_coordinates := DEFAULT_SHOW_COORDINATES
var minimap_rotates := DEFAULT_MINIMAP_ROTATES
var show_performance := DEFAULT_SHOW_PERFORMANCE
var shift_click_drop := DEFAULT_SHIFT_CLICK_DROP
var amount_size := DEFAULT_AMOUNT_SIZE
var popup_rect := DEFAULT_POPUP_RECT
var world_map_rect := DEFAULT_WORLD_MAP_RECT
var world_map_legend := DEFAULT_WORLD_MAP_LEGEND

## The categories of the map icons that the world map does not draw. None by
## default. A click on a row of the legend adds or removes one.
var world_map_hidden_icons := PackedStringArray()
var layout := DEFAULT_LAYOUT.duplicate()
var chat_mode := DEFAULT_CHAT_MODE

## The keys of the chat tabs whose lines All does not show. None by default,
## so All shows everything, as in OSRS.
var chat_hidden_from_all := PackedStringArray()

## The layouts that the player saved by name: name -> layout.
var layout_presets := {}

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	# Injectable so a test can write somewhere disposable rather than into the
	# real profile.
	_path = path


## Read the file, falling back to defaults for anything missing or unusable.
##
## A missing file is the normal first-run case and is not an error. A CORRUPT
## file is also not an error: the player gets defaults and can set them again,
## which is a better outcome than a client that refuses to start because of a
## font size.
func load_from_disk() -> void:
	var config := ConfigFile.new()

	if config.load(_path) != OK:
		return

	font_size = _clamp_font(int(config.get_value(
		SECTION, KEY_FONT_SIZE, DEFAULT_FONT_SIZE)))
	ui_scale = _clamp_scale(float(config.get_value(
		SECTION, KEY_UI_SCALE, shipped_ui_scale)))
	brightness = _clamp_brightness(float(config.get_value(
		SECTION, KEY_BRIGHTNESS, DEFAULT_BRIGHTNESS)))
	show_world = bool(config.get_value(
		SECTION, KEY_SHOW_WORLD, DEFAULT_SHOW_WORLD))
	show_inventory = bool(config.get_value(
		SECTION, KEY_SHOW_INVENTORY, DEFAULT_SHOW_INVENTORY))
	skill_detail = _clamp_skill_detail(str(config.get_value(
		SECTION, KEY_SKILL_DETAIL, DEFAULT_SKILL_DETAIL)))
	sfx_volume = _clamp_volume(float(config.get_value(
		AUDIO_SECTION, KEY_SFX_VOLUME, DEFAULT_SFX_VOLUME)))
	music_volume = _clamp_volume(float(config.get_value(
		AUDIO_SECTION, KEY_MUSIC_VOLUME, DEFAULT_MUSIC_VOLUME)))
	music_mode = _clamp_music_mode(str(config.get_value(
		AUDIO_SECTION, KEY_MUSIC_MODE, DEFAULT_MUSIC_MODE)))
	music_track = str(config.get_value(
		AUDIO_SECTION, KEY_MUSIC_TRACK, DEFAULT_MUSIC_TRACK))
	show_xp_drops = bool(config.get_value(
		SECTION, KEY_SHOW_XP_DROPS, DEFAULT_SHOW_XP_DROPS))
	show_skill_rates = bool(config.get_value(
		SECTION, KEY_SHOW_SKILL_RATES, DEFAULT_SHOW_SKILL_RATES))
	smooth_movement = bool(config.get_value(
		SECTION, KEY_SMOOTH_MOVEMENT, DEFAULT_SMOOTH_MOVEMENT))
	camera_relative_keys = bool(config.get_value(
		SECTION, KEY_CAMERA_RELATIVE_KEYS, DEFAULT_CAMERA_RELATIVE_KEYS))
	ctrl_click_swaps_run = bool(config.get_value(
		SECTION, KEY_CTRL_CLICK_SWAPS_RUN, DEFAULT_CTRL_CLICK_SWAPS_RUN))
	hide_roofs = bool(config.get_value(
		SECTION, KEY_HIDE_ROOFS, DEFAULT_HIDE_ROOFS))
	minimap_radius = _clamp_minimap_radius(int(config.get_value(
		SECTION, KEY_MINIMAP_RADIUS, DEFAULT_MINIMAP_RADIUS)))
	show_walk_path = bool(config.get_value(
		SECTION, KEY_SHOW_WALK_PATH, DEFAULT_SHOW_WALK_PATH))
	show_coordinates = bool(config.get_value(
		SECTION, KEY_SHOW_COORDINATES, DEFAULT_SHOW_COORDINATES))
	minimap_rotates = bool(config.get_value(
		SECTION, KEY_MINIMAP_ROTATES, DEFAULT_MINIMAP_ROTATES))
	show_performance = bool(config.get_value(
		SECTION, KEY_SHOW_PERFORMANCE, DEFAULT_SHOW_PERFORMANCE))
	shift_click_drop = bool(config.get_value(
		SECTION, KEY_SHIFT_CLICK_DROP, DEFAULT_SHIFT_CLICK_DROP))
	amount_size = _clamp_box_size(config.get_value(
		SECTION, KEY_AMOUNT_SIZE, DEFAULT_AMOUNT_SIZE))
	popup_rect = _clamp_box_rect(config.get_value(
		SECTION, KEY_POPUP_RECT, DEFAULT_POPUP_RECT))
	world_map_rect = _clamp_box_rect(config.get_value(
		WORLD_MAP_SECTION, KEY_WORLD_MAP_RECT, DEFAULT_WORLD_MAP_RECT))
	world_map_legend = bool(config.get_value(
		WORLD_MAP_SECTION, KEY_WORLD_MAP_LEGEND, DEFAULT_WORLD_MAP_LEGEND))
	world_map_hidden_icons = _clamp_key_list(config.get_value(
		WORLD_MAP_SECTION, KEY_WORLD_MAP_HIDDEN, PackedStringArray()),
		MAX_MAP_ICON_KEY)
	layout = HudLayout.sanitize(config.get_value(
		LAYOUT_SECTION, KEY_LAYOUT, DEFAULT_LAYOUT))
	layout_presets = _sanitize_presets(config.get_value(
		LAYOUT_SECTION, KEY_LAYOUT_PRESETS, {}))
	_take_legacy_dock_sizes(config)
	chat_mode = _clamp_chat_mode(config.get_value(
		CHAT_SECTION, KEY_CHAT_MODE, DEFAULT_CHAT_MODE))
	chat_hidden_from_all = _clamp_key_list(config.get_value(
		CHAT_SECTION, KEY_CHAT_HIDDEN, PackedStringArray()), MAX_CHAT_MODE_KEY)

	changed.emit()
	layout_replaced.emit()


## Write the file. Returns the Error, so a caller can report a failure.
##
## Never raises on a read-only location: a client that cannot save a preference
## should still run with it for this session.
func save_to_disk() -> Error:
	var config := ConfigFile.new()
	config.set_value(SECTION, KEY_FONT_SIZE, font_size)
	config.set_value(SECTION, KEY_UI_SCALE, ui_scale)
	config.set_value(SECTION, KEY_BRIGHTNESS, brightness)
	config.set_value(SECTION, KEY_SHOW_WORLD, show_world)
	config.set_value(SECTION, KEY_SHOW_INVENTORY, show_inventory)
	config.set_value(SECTION, KEY_SKILL_DETAIL, skill_detail)
	config.set_value(AUDIO_SECTION, KEY_SFX_VOLUME, sfx_volume)
	config.set_value(AUDIO_SECTION, KEY_MUSIC_VOLUME, music_volume)
	config.set_value(AUDIO_SECTION, KEY_MUSIC_MODE, music_mode)
	config.set_value(AUDIO_SECTION, KEY_MUSIC_TRACK, music_track)
	config.set_value(SECTION, KEY_SHOW_XP_DROPS, show_xp_drops)
	config.set_value(SECTION, KEY_SHOW_SKILL_RATES, show_skill_rates)
	config.set_value(SECTION, KEY_SMOOTH_MOVEMENT, smooth_movement)
	config.set_value(SECTION, KEY_CAMERA_RELATIVE_KEYS, camera_relative_keys)
	config.set_value(SECTION, KEY_CTRL_CLICK_SWAPS_RUN, ctrl_click_swaps_run)
	config.set_value(SECTION, KEY_HIDE_ROOFS, hide_roofs)
	config.set_value(SECTION, KEY_MINIMAP_RADIUS, minimap_radius)
	config.set_value(SECTION, KEY_SHOW_WALK_PATH, show_walk_path)
	config.set_value(SECTION, KEY_SHOW_COORDINATES, show_coordinates)
	config.set_value(SECTION, KEY_MINIMAP_ROTATES, minimap_rotates)
	config.set_value(SECTION, KEY_SHOW_PERFORMANCE, show_performance)
	config.set_value(SECTION, KEY_SHIFT_CLICK_DROP, shift_click_drop)
	config.set_value(SECTION, KEY_AMOUNT_SIZE, amount_size)
	config.set_value(SECTION, KEY_POPUP_RECT, popup_rect)
	config.set_value(WORLD_MAP_SECTION, KEY_WORLD_MAP_RECT, world_map_rect)
	config.set_value(WORLD_MAP_SECTION, KEY_WORLD_MAP_LEGEND, world_map_legend)
	config.set_value(WORLD_MAP_SECTION, KEY_WORLD_MAP_HIDDEN, world_map_hidden_icons)
	config.set_value(LAYOUT_SECTION, KEY_LAYOUT, layout)
	config.set_value(LAYOUT_SECTION, KEY_LAYOUT_PRESETS, layout_presets)
	config.set_value(CHAT_SECTION, KEY_CHAT_MODE, chat_mode)
	config.set_value(CHAT_SECTION, KEY_CHAT_HIDDEN, chat_hidden_from_all)

	return config.save(_path)


## Set the font size, clamped, and persist it.
func set_font_size(value: int) -> void:
	var clamped := _clamp_font(value)

	if clamped == font_size:
		return

	font_size = clamped
	save_to_disk()
	changed.emit()


## The scale for a screen of `dpi` dots per inch, in steps of
## [constant SCREEN_SCALE_STEP] and clamped.
##
## A 4K screen at 150% in Windows reports 144 DPI, and a browser reports 96
## times its device pixel ratio. At a scale of 1, such a screen shows the text
## at half or two thirds of its size on a 1080p screen.
static func ui_scale_for_dpi(dpi: int) -> float:
	var scale := snappedf(dpi / REFERENCE_DPI, SCREEN_SCALE_STEP)

	return clampf(scale, MIN_UI_SCALE, MAX_UI_SCALE)


## Set the scale for a player who has not picked one. Call it before
## [method load_from_disk]: a file with a scale in it wins.
##
## It writes nothing. The screen gives this value on every run, and the file
## keeps only what the player saw.
func set_shipped_ui_scale(value: float) -> void:
	shipped_ui_scale = _clamp_scale(value)
	ui_scale = shipped_ui_scale


## Set the interface scale, clamped, and persist it.
func set_ui_scale(value: float) -> void:
	var clamped := _clamp_scale(value)

	if is_equal_approx(clamped, ui_scale):
		return

	ui_scale = clamped
	save_to_disk()
	changed.emit()


## Set how bright the world pane draws, clamped, and persist it.
func set_brightness(value: float) -> void:
	var clamped := _clamp_brightness(value)

	if is_equal_approx(clamped, brightness):
		return

	brightness = clamped
	save_to_disk()
	changed.emit()


## Show or hide the 3D panes, and persist it.
##
## No clamp, because a bool has nowhere unusable to go — which is the whole
## reason the other two setters have one.
func set_show_world(value: bool) -> void:
	if value == show_world:
		return

	show_world = value
	save_to_disk()
	changed.emit()


## Show or hide the inventory, and persist it.
func set_show_inventory(value: bool) -> void:
	if value == show_inventory:
		return

	show_inventory = value
	save_to_disk()
	changed.emit()


## Keep the layout of the HUD, and persist it.
##
## [HudArranger] calls this after a drag stops. It does not emit
## [signal layout_replaced], because the arranger already holds this layout.
func set_layout(value: Dictionary) -> void:
	var clean := HudLayout.sanitize(value)

	if clean == layout:
		return

	layout = clean
	save_to_disk()
	changed.emit()


## The names of the saved layout presets, in order.
func layout_preset_names() -> Array[String]:
	var names: Array[String] = []

	for preset_name: String in layout_presets:
		names.append(preset_name)

	names.sort()

	return names


## Save `value` as the preset `preset_name`. A preset of that name is replaced.
##
## Returns false for an empty name, and for a new name when the player already
## keeps [constant MAX_LAYOUT_PRESETS] presets.
func save_layout_preset(preset_name: String, value: Dictionary) -> bool:
	var clean_name := _clean_preset_name(preset_name)
	var is_new := not layout_presets.has(clean_name)

	if clean_name.is_empty():
		return false

	if is_new and layout_presets.size() >= MAX_LAYOUT_PRESETS:
		return false

	layout_presets[clean_name] = HudLayout.sanitize(value)
	save_to_disk()
	changed.emit()

	return true


## Make the preset `preset_name` the layout of the HUD. Returns false when no
## preset has that name.
func apply_layout_preset(preset_name: String) -> bool:
	if not layout_presets.has(preset_name):
		return false

	layout = (layout_presets[preset_name] as Dictionary).duplicate(true)
	save_to_disk()
	changed.emit()
	layout_replaced.emit()

	return true


## Forget the preset `preset_name`. The layout of the HUD does not change.
func delete_layout_preset(preset_name: String) -> void:
	if not layout_presets.erase(preset_name):
		return

	save_to_disk()
	changed.emit()


## Choose where a clicked skill's detail is shown, and persist it.
##
## Clamped like the numbers are, and for the same reason: a config written by
## an older build, or by hand, must not be able to leave every click doing
## nothing — which is a grid that looks broken and gives no hint that a setting
## caused it.
func set_skill_detail(value: String) -> void:
	var clamped := _clamp_skill_detail(value)

	if clamped == skill_detail:
		return

	skill_detail = clamped
	save_to_disk()
	changed.emit()


## Set the sound effects volume, clamped, and persist it.
##
## Clamped for the same reason the font is, with a quieter failure: a volume
## saved far above 1.0 would clip every clip, and one below zero is meaningless
## to the mixer.
func set_sfx_volume(value: float) -> void:
	var clamped := _clamp_volume(value)

	if is_equal_approx(clamped, sfx_volume):
		return

	sfx_volume = clamped
	save_to_disk()
	changed.emit()


## Set the music volume, clamped as the effects are, and persist it.
func set_music_volume(value: float) -> void:
	var clamped := _clamp_volume(value)

	if is_equal_approx(clamped, music_volume):
		return

	music_volume = clamped
	save_to_disk()
	changed.emit()


## Set the mode of the music player, with the track of Single mode, and
## persist both.
##
## One setter for the two, because they move together: a click on a track
## row sets Single AND that track. The track is kept in Area and Shuffle
## mode too, so a return to Single plays the last choice. An unknown mode
## falls back to the default, as a skill detail mode does.
func set_music_mode(mode: String, track: String = music_track) -> void:
	var clamped := _clamp_music_mode(mode)

	if clamped == music_mode and track == music_track:
		return

	music_mode = clamped
	music_track = track
	save_to_disk()
	changed.emit()


## Show or hide the XP drops and tracker, and persist it.
func set_show_xp_drops(value: bool) -> void:
	if value == show_xp_drops:
		return

	show_xp_drops = value
	save_to_disk()
	changed.emit()


## Show or hide the performance view, and persist it.
func set_show_performance(value: bool) -> void:
	if value == show_performance:
		return

	show_performance = value
	save_to_disk()
	changed.emit()


## Turn Shift + left click to drop on or off, and persist it.
func set_shift_click_drop(value: bool) -> void:
	if value == shift_click_drop:
		return

	shift_click_drop = value
	save_to_disk()
	changed.emit()


## Show or hide XP per hour for each skill, and persist it.
func set_show_skill_rates(value: bool) -> void:
	if value == show_skill_rates:
		return

	show_skill_rates = value
	save_to_disk()
	changed.emit()


## Slide figures between tiles, or draw each one on its tile, and persist it.
func set_smooth_movement(value: bool) -> void:
	if value == smooth_movement:
		return

	smooth_movement = value
	save_to_disk()
	changed.emit()


## Turn the movement keys with the camera, or keep W at north, and persist it.
func set_camera_relative_keys(value: bool) -> void:
	if value == camera_relative_keys:
		return

	camera_relative_keys = value
	save_to_disk()
	changed.emit()


## Turn Ctrl + left click to swap walk and run on or off, and persist it.
func set_ctrl_click_swaps_run(value: bool) -> void:
	if value == ctrl_click_swaps_run:
		return

	ctrl_click_swaps_run = value
	save_to_disk()
	changed.emit()


## True when a click asks for the pace that is not the run toggle: Ctrl is
## held, and [member ctrl_click_swaps_run] is on. The 3D pane and the
## minimap both ask here, so the two cannot read the gesture differently.
func swaps_pace(click: InputEventWithModifiers) -> bool:
	return ctrl_click_swaps_run and click.ctrl_pressed


## Hide the planes above the player, or show them, and persist it.
func set_hide_roofs(value: bool) -> void:
	if value == hide_roofs:
		return

	hide_roofs = value
	save_to_disk()
	changed.emit()


## Set the zoom of the minimap, clamped, and persist it.
func set_minimap_radius(value: int) -> void:
	var clamped := _clamp_minimap_radius(value)

	if clamped == minimap_radius:
		return

	minimap_radius = clamped
	save_to_disk()
	changed.emit()


## Draw the walk path on the maps, or hide it, and persist it.
func set_show_walk_path(value: bool) -> void:
	if value == show_walk_path:
		return

	show_walk_path = value
	save_to_disk()
	changed.emit()


## Show or hide the position readout on the maps, and persist it.
func set_show_coordinates(value: bool) -> void:
	if value == show_coordinates:
		return

	show_coordinates = value
	save_to_disk()
	changed.emit()


## Turn the minimap with the camera, or keep north up, and persist it.
func set_minimap_rotates(value: bool) -> void:
	if value == minimap_rotates:
		return

	minimap_rotates = value
	save_to_disk()
	changed.emit()


## Remember how big the player made the amount box, and persist it.
##
## Called when the box closes, so a resize drag writes the file one time. A
## zero on either axis clears the memory and gives the next box its wrapped
## size, which is what [method reset] uses.
func set_amount_size(value: Vector2i) -> void:
	var clamped := _clamp_box_size(value)

	if clamped == amount_size:
		return

	amount_size = clamped
	save_to_disk()
	changed.emit()


## Remember where the player put the pop-up box, and persist it.
##
## The caller passes the rect the box ENDED at, after
## [method FloatingBox._place_box] clamped it. The number that the player can
## see is the number to keep.
func set_popup_rect(value: Rect2) -> void:
	var clamped := _clamp_box_rect(value)

	if clamped == popup_rect:
		return

	popup_rect = clamped
	save_to_disk()
	changed.emit()


## Remember where the player put the world map box, and persist it. The
## caller passes the rect the box ended at, as for the pop-up.
func set_world_map_rect(value: Rect2) -> void:
	var clamped := _clamp_box_rect(value)

	if clamped == world_map_rect:
		return

	world_map_rect = clamped
	save_to_disk()
	changed.emit()


## Show or hide the legend of the world map, and persist it.
func set_world_map_legend(value: bool) -> void:
	if value == world_map_legend:
		return

	world_map_legend = value
	save_to_disk()
	changed.emit()


## Keep the categories of the map icons that the world map does not draw,
## and persist them.
func set_world_map_hidden_icons(value: PackedStringArray) -> void:
	var clamped := _clamp_key_list(value, MAX_MAP_ICON_KEY)

	if clamped == world_map_hidden_icons:
		return

	world_map_hidden_icons = clamped
	save_to_disk()
	changed.emit()


## Keep the chat mode that the player picked, and persist it.
func set_chat_mode(value: String) -> void:
	var clamped := _clamp_chat_mode(value)

	if clamped == chat_mode:
		return

	chat_mode = clamped
	save_to_disk()
	changed.emit()


## Keep the chat tabs that the player hid from All, and persist them.
func set_chat_hidden_from_all(value: PackedStringArray) -> void:
	var clamped := _clamp_key_list(value, MAX_CHAT_MODE_KEY)

	if clamped == chat_hidden_from_all:
		return

	chat_hidden_from_all = clamped
	save_to_disk()
	changed.emit()


## True when a clicked skill should open the detail view inside the pane.
##
## Two readers ask this rather than comparing against a mode string, so the
## three-way setting has one interpretation instead of one per call site.
func skill_detail_in_pane() -> bool:
	return skill_detail != SKILL_DETAIL_LOG


## True when a clicked skill should print the server's sheet into the log.
func skill_detail_in_log() -> bool:
	return skill_detail != SKILL_DETAIL_PANE


## Put everything back to the shipped defaults.
##
## Worth having as one call rather than leaving the player to remember two
## numbers: this is the escape hatch from a setting that made the UI unusable.
func reset() -> void:
	font_size = DEFAULT_FONT_SIZE
	ui_scale = shipped_ui_scale
	brightness = DEFAULT_BRIGHTNESS
	show_world = DEFAULT_SHOW_WORLD
	show_inventory = DEFAULT_SHOW_INVENTORY
	skill_detail = DEFAULT_SKILL_DETAIL
	sfx_volume = DEFAULT_SFX_VOLUME
	music_volume = DEFAULT_MUSIC_VOLUME
	music_mode = DEFAULT_MUSIC_MODE
	music_track = DEFAULT_MUSIC_TRACK
	show_xp_drops = DEFAULT_SHOW_XP_DROPS
	show_skill_rates = DEFAULT_SHOW_SKILL_RATES
	smooth_movement = DEFAULT_SMOOTH_MOVEMENT
	camera_relative_keys = DEFAULT_CAMERA_RELATIVE_KEYS
	ctrl_click_swaps_run = DEFAULT_CTRL_CLICK_SWAPS_RUN
	hide_roofs = DEFAULT_HIDE_ROOFS
	minimap_radius = DEFAULT_MINIMAP_RADIUS
	show_walk_path = DEFAULT_SHOW_WALK_PATH
	show_coordinates = DEFAULT_SHOW_COORDINATES
	minimap_rotates = DEFAULT_MINIMAP_ROTATES
	show_performance = DEFAULT_SHOW_PERFORMANCE
	shift_click_drop = DEFAULT_SHIFT_CLICK_DROP
	amount_size = DEFAULT_AMOUNT_SIZE
	popup_rect = DEFAULT_POPUP_RECT
	world_map_rect = DEFAULT_WORLD_MAP_RECT
	world_map_legend = DEFAULT_WORLD_MAP_LEGEND
	world_map_hidden_icons = PackedStringArray()
	layout = DEFAULT_LAYOUT.duplicate()
	chat_mode = DEFAULT_CHAT_MODE
	chat_hidden_from_all = PackedStringArray()
	save_to_disk()
	changed.emit()
	layout_replaced.emit()


## A kept chat mode key, or Command when the file holds something else.
func _clamp_chat_mode(value: Variant) -> String:
	if typeof(value) != TYPE_STRING:
		return DEFAULT_CHAT_MODE

	return (value as String).left(MAX_CHAT_MODE_KEY)


## The kept keys of a list: the chat tabs hidden from All, or the hidden map
## icons. The read drops each entry that is not a string, and cuts each one
## at `longest` characters.
func _clamp_key_list(value: Variant, longest: int) -> PackedStringArray:
	var keys := PackedStringArray()

	if typeof(value) != TYPE_PACKED_STRING_ARRAY and typeof(value) != TYPE_ARRAY:
		return keys

	for key: Variant in value:
		if typeof(key) == TYPE_STRING and not keys.has(key):
			keys.append((key as String).left(longest))

	return keys


func _clamp_font(value: int) -> int:
	return clampi(value, MIN_FONT_SIZE, MAX_FONT_SIZE)


func _clamp_skill_detail(value: String) -> String:
	if SKILL_DETAIL_MODES.has(value):
		return value

	return DEFAULT_SKILL_DETAIL


func _clamp_music_mode(value: String) -> String:
	if MUSIC_MODES.has(value):
		return value

	return DEFAULT_MUSIC_MODE


func _clamp_scale(value: float) -> float:
	return clampf(value, MIN_UI_SCALE, MAX_UI_SCALE)


func _clamp_brightness(value: float) -> float:
	return clampf(value, MIN_BRIGHTNESS, MAX_BRIGHTNESS)


func _clamp_volume(value: float) -> float:
	return clampf(value, MIN_SFX_VOLUME, MAX_SFX_VOLUME)


func _clamp_minimap_radius(value: int) -> int:
	var steps := MinimapView.ZOOM_RADII

	return clampi(value, steps[0], steps[steps.size() - 1])


## A saved box size, or zero when the file holds something else.
##
## Typed, because [ConfigFile] gives back whatever Variant it stored and a
## hand-edited line can say anything. A wrong TYPE is the same case as a wrong
## number: the player gets the wrapped box and can size it again.
func _clamp_box_size(value: Variant) -> Vector2i:
	if typeof(value) != TYPE_VECTOR2I:
		return DEFAULT_AMOUNT_SIZE

	var size: Vector2i = value

	return Vector2i(
		clampi(size.x, 0, MAX_BOX_PIXELS), clampi(size.y, 0, MAX_BOX_PIXELS))


## A saved box rect, or an empty one when the file holds something else.
##
## A negative position is legal, and the file keeps it. A floating box clamps
## a rect into its pane on every open. Thus, a box that a wide window saved
## half off the pane comes back inside a narrow one. This read refuses nothing.
func _clamp_box_rect(value: Variant) -> Rect2:
	if typeof(value) != TYPE_RECT2:
		return DEFAULT_POPUP_RECT

	var rect: Rect2 = value

	return Rect2(
		clampf(rect.position.x, -MAX_BOX_PIXELS, MAX_BOX_PIXELS),
		clampf(rect.position.y, -MAX_BOX_PIXELS, MAX_BOX_PIXELS),
		clampf(rect.size.x, 0.0, MAX_BOX_PIXELS),
		clampf(rect.size.y, 0.0, MAX_BOX_PIXELS))


## The presets as the file gave them, with each unusable one dropped.
func _sanitize_presets(value: Variant) -> Dictionary:
	var presets := {}

	if typeof(value) != TYPE_DICTIONARY:
		return presets

	var raw: Dictionary = value

	for preset_name: Variant in raw:
		var clean_name := _clean_preset_name(str(preset_name))

		if clean_name.is_empty() or presets.size() >= MAX_LAYOUT_PRESETS:
			continue

		presets[clean_name] = HudLayout.sanitize(raw[preset_name])

	return presets


## A preset name without the spaces at its ends, and no longer than
## [constant MAX_PRESET_NAME].
func _clean_preset_name(value: String) -> String:
	return value.strip_edges().left(MAX_PRESET_NAME)


## Put the dock sizes of an older build into the layout, as sizes only. The
## docks keep their shipped corners. A layout entry that already has a size
## wins.
func _take_legacy_dock_sizes(config: ConfigFile) -> void:
	for element: String in LEGACY_DOCK_SIZES:
		var old_size := _clamp_box_size(config.get_value(
			SECTION, LEGACY_DOCK_SIZES[element], Vector2i.ZERO))
		var entry: Dictionary = layout.get(element, {})

		if old_size == Vector2i.ZERO or entry.has(HudLayout.KEY_SIZE):
			continue

		entry[HudLayout.KEY_SIZE] = Vector2(old_size)
		layout[element] = entry
