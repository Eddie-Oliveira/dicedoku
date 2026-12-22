class_name Prefs
extends RefCounted
## Per-device settings, saved in user://settings.cfg: language, volumes, text size, reduced motion,
## first-run flags and which shop tips were already shown.

const PATH := "user://settings.cfg"
const TEXT_SIZES := [1.0, 1.15, 1.3]
const TEXT_SIZE_NAMES := ["Normal", "Large", "Extra large"]

static var sfx_volume := 0.8
static var music_volume := 0.5
static var text_size := 0
static var reduce_motion := false
static var tutorial_done := false
static var tutorial_offered := false
static var tips_seen: Array = []

static func load_all() -> void:
	var cf := ConfigFile.new()
	var lang := Lang.from_locale(OS.get_locale())
	if cf.load(PATH) == OK:
		lang = str(cf.get_value("prefs", "lang", lang))
		sfx_volume = float(cf.get_value("prefs", "sfx_volume", 0.0 if bool(cf.get_value("prefs", "muted", false)) else 0.8))
		music_volume = float(cf.get_value("prefs", "music_volume", 0.5))
		text_size = clampi(int(cf.get_value("prefs", "text_size", 0)), 0, TEXT_SIZES.size() - 1)
		reduce_motion = bool(cf.get_value("prefs", "reduce_motion", false))
		tutorial_done = bool(cf.get_value("prefs", "tutorial_done", false))
		tutorial_offered = bool(cf.get_value("prefs", "tutorial_offered", false))
		tips_seen = cf.get_value("prefs", "tips_seen", [])
	Lang.set_lang(lang)
	Kit.text_scale = TEXT_SIZES[text_size]

static func save_all() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value("prefs", "lang", Lang.code)
	cf.set_value("prefs", "sfx_volume", sfx_volume)
	cf.set_value("prefs", "music_volume", music_volume)
	cf.set_value("prefs", "text_size", text_size)
	cf.set_value("prefs", "reduce_motion", reduce_motion)
	cf.set_value("prefs", "tutorial_done", tutorial_done)
	cf.set_value("prefs", "tutorial_offered", tutorial_offered)
	cf.set_value("prefs", "tips_seen", tips_seen)
	cf.save(PATH)
