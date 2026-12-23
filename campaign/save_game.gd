class_name SaveGame
extends RefCounted
## Campaign saves, one file per slot. A file is MAGIC, the version (32 bit), the SHA-256 of the body, then the body
## (var_to_bytes of {version, saved_at, turn, state}). Version and checksum are checked before the body is decoded,
## so a too old, cut-off or damaged file is refused with a plain message and the engine never decodes garbage.
## error: "" (loaded), "missing", "damaged" or "old_version"; message(error) is what the person reads.

const DIR := "user://saves"
const SLOTS: Array[String] = ["auto", "slot1", "slot2", "slot3"]
const MAGIC := "ASHB"
const HEADER := 40 # magic 4 + version 4 + checksum 32 bytes
const MESSAGES := {
	"missing": "There is no save in this slot.",
	"damaged": "This save is damaged and cannot be loaded. Load another save or start a new campaign.",
	"old_version": "This save is from an older version of the game and cannot be loaded.",
}


static func save(state: CampaignState, slot: String, dir := DIR) -> Error:
	if not slot.is_valid_filename(): # BUG-54: a slot is a plain file name, never a path ("a/../b")
		return ERR_INVALID_PARAMETER
	var data := {
		version = CampaignData.SAVE_VERSION,
		saved_at = Time.get_unix_time_from_system(),
		turn = state.turn,
		state = state.to_dict(),
	}
	return write_file(_path(slot, dir), CampaignData.SAVE_VERSION, data)


## Writes one save file. It is written beside the old one and renamed over it, so a failed write never destroys
## the previous save.
static func write_file(path: String, version: int, data: Dictionary) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return err
	var body := var_to_bytes(data)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var ok := (
		f.store_buffer(MAGIC.to_ascii_buffer()) and f.store_32(version)
		and f.store_buffer(_checksum(body)) and f.store_buffer(body)
	)
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(tmp, path)


## {state: CampaignState or null, error}.
static func load_slot(slot: String, dir := DIR) -> Dictionary:
	var r := _read(_path(slot, dir))
	return {
		state = CampaignState.from_dict(r.data.state) if r.error == "" else null,
		error = r.error,
	}


static func message(error: String) -> String:
	return MESSAGES.get(error, "")


## Every slot with a file, newest first: {slot, turn, saved_at, side (the first person's faction by name), error}. Unloadable files come last, with their error,
## so the menu can show why.
static func slots(dir := DIR) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for slot in SLOTS:
		var r := _read(_path(slot, dir))
		if r.error != "missing":
			var side := ""
			for f: Dictionary in (r.data.get("state", { }) as Dictionary).get("factions", []):
				if side == "" and f.get("controller", "") == "human":
					side = f.get("name", GameData.FACTIONS[f.key].name)
			list.append(
				{ slot = slot, turn = r.data.get("turn", 0), saved_at = r.data.get("saved_at", 0.0), side = side, error = r.error },
			)
	list.sort_custom(
		func(a, b):
			return a.saved_at > b.saved_at,
	)
	return list


static func _path(slot: String, dir: String) -> String:
	return dir.path_join(slot + ".save")


static func _checksum(body: PackedByteArray) -> PackedByteArray:
	return body.hex_encode().sha256_buffer()


## {error, data}: data is the decoded Dictionary when error is "".
static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return { error = "missing", data = { } }
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() <= HEADER or b.slice(0, 4).get_string_from_ascii() != MAGIC:
		return { error = "damaged", data = { } }
	var version := b.decode_u32(4)
	if version < CampaignData.SAVE_LOADABLE: # every save from before the difficulty is refused, never converted
		return { error = "old_version", data = { } }
	var body := b.slice(HEADER)
	if version > CampaignData.SAVE_VERSION or b.slice(8, HEADER) != _checksum(body):
		return { error = "damaged", data = { } }
	var data: Variant = bytes_to_var(body)
	if not (data is Dictionary and data.get("state") is Dictionary):
		return { error = "damaged", data = { } }
	return { error = "", data = data }
