extends RefCounted
## The one UI font, shared by the title, the intro and the hall.

const FONT_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"


static func load_font() -> Font:
	# Read the .ttf directly when it is on disk (works before the first
	# import); exported builds use the imported resource.
	if FileAccess.file_exists(FONT_PATH):
		var f := FontFile.new()
		if f.load_dynamic_font(FONT_PATH) == OK:
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			return f
	if ResourceLoader.exists(FONT_PATH):
		return load(FONT_PATH)
	return ThemeDB.fallback_font
