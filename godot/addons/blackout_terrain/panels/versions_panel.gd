@tool
extends VBoxContainer
## The Versions tab of the terrain editor (Nick, 10/28/2026): the shelf of
## saved worlds under `blackout/world/versions/`. A map author saves the
## world as a version, switches the world to another, and comes back, with
## no terminal and no git.
##
## The list shows each version: its key, its chunk count, its save date,
## and its note. A star marks the version that equals the world of now.
## The Sort list sets the order (12/09/2026): newest first, oldest first,
## closest to the world first, or by key. The Closest order also shows the
## number of chunk files that differ. The session file keeps the choice.
## Five buttons act:
##
## - **Save version** saves the world as the version of the Key field, with
##   the Note field. The unsaved chunks of the block save first. A key that
##   exists asks before it is replaced.
## - **Switch to version** makes the selected version the world. The block
##   reads again. When no version holds the world of now, it asks first
##   and counts the files that go.
## - **Rename version** gives the selected version the key of the Key
##   field.
## - **Remove version** deletes the selected version. It asks first.
## - **Read files again** reads the shelf again, after a change outside
##   Godot.
##
## This panel changes no file. It sends a signal, and the plugin confirms,
## then calls [WorldVersions].

## "Save version": save the world as `key`, with `note`.
signal save_requested(key: String, note: String)

## "Switch to version": make `key` the world.
signal switch_requested(key: String)

## "Rename version": give `old` the key `new`.
signal rename_requested(old: String, new: String)

## "Remove version".
signal remove_requested(key: String)

## "Read files again".
signal reload_requested

const _Fields := preload("res://addons/blackout_terrain/panels/terrain_fields.gd")
const _Session := preload("res://addons/blackout_terrain/data/terrain_session.gd")

## The mark of the version that equals the world of now.
const CURRENT_MARK := "* "

## The height of the list, in pixels.
const ROWS_HEIGHT := 160.0

## The text of a version with no save time.
const NO_DATE := "no date"

## The keys of the orders of the list. The session file keeps the key.
const SORT_NEWEST := "newest"
const SORT_OLDEST := "oldest"
const SORT_CLOSEST := "closest"
const SORT_NAME := "name"

## Each order of the list, as `[key, text]`, in the order of the Sort list.
const SORTS := [
	[SORT_NEWEST, "Newest first"],
	[SORT_OLDEST, "Oldest first"],
	[SORT_CLOSEST, "Closest to the world"],
	[SORT_NAME, "Name"],
]

## The difference count of a row with no count: it sorts last.
const NO_COUNT := 1 << 30

## The section of the session file.
const _SECTION := "versions"

## False in a test: the Sort list then writes no session file.
var persist := true

var _sort := OptionButton.new()
var _rows := ItemList.new()
var _key := LineEdit.new()
var _note := LineEdit.new()
var _hint := Label.new()

## The rows and the current key of the last refresh. A new order then needs
## no new read of the shelf.
var _versions: Array[Dictionary] = []
var _current := ""


func _init() -> void:
	name = "Versions"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_intro()
	_build_sort()
	_rows.custom_minimum_size.y = ROWS_HEIGHT
	_rows.item_selected.connect(func(_index: int) -> void: _show_row())
	add_child(_rows)
	_key.placeholder_text = "a-z, 0-9, and _"
	_Fields.row(self, "Key", _key, "The key of a new version, or the new key of a rename.")
	_note.placeholder_text = "one line"
	_Fields.row(self, "Note", _note, "What the version is for. One line.")
	_build_buttons()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)


# ─── Reading ────────────────────────────────────────────────────────────────

## The key of the selected version, or "".
func selected_key() -> String:
	var picked := _rows.get_selected_items()

	return "" if picked.is_empty() else str(_rows.get_item_metadata(picked[0]))


## The Key field, with no space at either end.
func key_text() -> String:
	return _key.text.strip_edges()


## The Note field, with no space at either end.
func note_text() -> String:
	return _note.text.strip_edges()


## The number of rows of the list.
func row_count() -> int:
	return _rows.item_count


## The text of the row of `key`, or "".
func row_text(key: String) -> String:
	for index: int in _rows.item_count:
		if _rows.get_item_metadata(index) == key:
			return _rows.get_item_text(index)

	return ""


## The keys of the list, from the top down.
func row_keys() -> Array:
	var keys := []

	for index: int in _rows.item_count:
		keys.append(_rows.get_item_metadata(index))

	return keys


## The key of the order of the list: one of [constant SORTS].
func sort_key() -> String:
	return SORTS[maxi(_sort.selected, 0)][0]


## `versions` in the order of `sort`, a key of [constant SORTS]. A version
## with no save time comes last in both date orders. The Closest order
## reads [constant WorldVersions.DIFFER_KEY], and equal counts put the
## newest version first. Equal times, and the Name order, sort by key, with
## the numbers in a key read as numbers.
static func sorted(versions: Array[Dictionary], sort: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []

	rows.assign(versions)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _comes_before(a, b, sort))

	return rows


static func _comes_before(a: Dictionary, b: Dictionary, sort: String) -> bool:
	var a_differ: int = a.get(WorldVersions.DIFFER_KEY, NO_COUNT)
	var b_differ: int = b.get(WorldVersions.DIFFER_KEY, NO_COUNT)

	if sort == SORT_CLOSEST and a_differ != b_differ:
		return a_differ < b_differ

	var a_saved: String = a["saved"]
	var b_saved: String = b["saved"]
	var by_key: bool = a["key"].naturalnocasecmp_to(b["key"]) < 0

	if sort == SORT_NAME or a_saved == b_saved:
		return by_key

	if a_saved.is_empty() or b_saved.is_empty():
		return b_saved.is_empty()

	var newer := a_saved > b_saved

	return not newer if sort == SORT_OLDEST else newer


# ─── Writing ────────────────────────────────────────────────────────────────

## Fill the list from `versions`, the rows of
## [method WorldVersions.list_with_differences], and mark `current`. The
## Sort list sets the order. The selection follows `select`, or stays.
func refresh(versions: Array[Dictionary], current: String, select := "") -> void:
	var keep := selected_key() if select.is_empty() else select
	var sort := sort_key()

	_versions = versions
	_current = current
	_rows.clear()

	for row: Dictionary in sorted(versions, sort):
		var index := _rows.add_item(_row_text(row, current, sort))

		_rows.set_item_metadata(index, row["key"])
		_rows.set_item_tooltip(index, row["note"] if row["problem"].is_empty()
			else row["problem"])

		if row["key"] == keep:
			_rows.select(index)

	_rows.ensure_current_is_visible()

	if versions.is_empty():
		_hint.text = "The shelf is empty. Type a key, then click Save version."
	elif current.is_empty():
		_hint.text = "No version holds the world of now. Save it to keep it."
	else:
		_hint.text = "The world is the version %s." % current


func set_hint(text: String) -> void:
	_hint.text = text


## Put `key` in the Key field: after a save, so a second save overwrites it.
func set_key_text(key: String) -> void:
	_key.text = key


func set_note_text(note: String) -> void:
	_note.text = note


## The text of one row. The Closest order adds the difference count.
static func _row_text(row: Dictionary, current: String, sort: String) -> String:
	var mark: String = CURRENT_MARK if row["key"] == current else "   "
	var when: String = row["saved"].get_slice("T", 0) if not row["saved"].is_empty() \
		else NO_DATE

	if sort == SORT_CLOSEST and row.has(WorldVersions.DIFFER_KEY):
		when += ", " + _differ_text(row[WorldVersions.DIFFER_KEY])

	var text := "%s%s  (%d chunks, %s)" % [mark, row["key"], row["chunks"], when]

	if not row["problem"].is_empty():
		return text + "  PROBLEM: " + row["problem"]

	if not row["note"].is_empty():
		text += "  " + row["note"]

	return text


## "1 file differs" or "N files differ".
static func _differ_text(count: int) -> String:
	return "1 file differs" if count == 1 else "%d files differ" % count


# ─── Building ───────────────────────────────────────────────────────────────

func _build_intro() -> void:
	var intro := Label.new()

	intro.text = "The saved worlds, under blackout/world/versions/. A switch " \
		+ "replaces the chunk files of the world. The server shows the new world " \
		+ "after a stop, scripts/sync_tile_objects.py --apply, and a start."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)


## The Sort list, on the choice of the session file.
func _build_sort() -> void:
	var saved: String = _Session.read(_SECTION, "sort", SORT_NEWEST)

	for index: int in SORTS.size():
		_sort.add_item(SORTS[index][1])

		if SORTS[index][0] == saved:
			_sort.select(index)

	_sort.item_selected.connect(func(_index: int) -> void: _on_sort())
	_Fields.row(self, "Sort", _sort, "The order of the list. A version with no "
		+ "date comes last in both date orders. Closest to the world puts first the "
		+ "version with the fewest chunk files that differ from the world.")


## A new order: sort the rows of the last refresh again, and keep the choice.
func _on_sort() -> void:
	refresh(_versions, _current)

	if persist:
		_Session.write(_SECTION, {"sort": sort_key()})


func _build_buttons() -> void:
	var buttons := HFlowContainer.new()

	buttons.add_child(_Fields.button("Save version", func() -> void:
		save_requested.emit(key_text(), note_text()),
		"Save the world chunk files as the version of the Key field. "
		+ "The unsaved chunks of the block save first."))
	buttons.add_child(_Fields.button("Switch to version", func() -> void:
		switch_requested.emit(selected_key()),
		"Make the selected version the world. The block reads again."))
	buttons.add_child(_Fields.button("Rename version", func() -> void:
		rename_requested.emit(selected_key(), key_text()),
		"Give the selected version the key of the Key field."))
	buttons.add_child(_Fields.button("Remove version", func() -> void:
		remove_requested.emit(selected_key()),
		"Delete the selected version from the shelf."))
	buttons.add_child(_Fields.button("Read files again", reload_requested.emit,
		"Read the shelf again, after a change outside Godot."))
	add_child(buttons)


func _show_row() -> void:
	var key := selected_key()

	if key.is_empty():
		return

	_key.text = key
	_hint.text = "%s. Switch to version makes it the world. Type a new key, then " % key \
		+ "Rename version."
