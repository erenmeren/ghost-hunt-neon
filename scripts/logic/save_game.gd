extends RefCounted
## Progress on disk, as a small JSON file. Every function takes the path so
## tests can use their own file.

const Progress = preload("res://scripts/logic/progress.gd")

const DEFAULT_PATH := "user://save.json"


static func exists(path := DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)


static func save(progress, path := DEFAULT_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(progress.to_dict()))
	f.close()
	return true


## The saved progress, or null when there is no usable save.
static func load_progress(path := DEFAULT_PATH):
	if not exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	var data = json.data
	if not (data is Dictionary) or not data.has("pieces"):
		return null
	var p = Progress.new()
	p.from_dict(data)
	return p


static func delete(path := DEFAULT_PATH) -> void:
	if exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A machine was won: one more piece, saved straight away.
static func record_win(progress, index: int, path := DEFAULT_PATH) -> bool:
	if not progress.win(index):
		return false
	save(progress, path)
	return true


## Game over: everything starts again from nothing.
static func game_over(progress, path := DEFAULT_PATH) -> void:
	progress.reset()
	delete(path)
