class_name Settings
extends RefCounted
## Player settings kept between runs in user://settings.cfg (ConfigFile, section "game").

static var battle_size := GameData.BATTLE_SIZE_DEFAULT


## Missing or unreadable file, or a size that is not one of GameData.BATTLE_SIZES: the default stays.
static func load_settings(path := "user://settings.cfg") -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	var v := float(cf.get_value("game", "battle_size", GameData.BATTLE_SIZE_DEFAULT))
	for s in GameData.BATTLE_SIZES:
		if is_equal_approx(s, v):
			battle_size = s


static func save_settings(path := "user://settings.cfg") -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "battle_size", battle_size)
	if cf.save(path) != OK:
		push_warning("could not save settings to " + path)
