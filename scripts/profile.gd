class_name Profile
extends RefCounted
## A player profile, saved between runs (Godot only: it's about saving, not the rules).
## What carries over from run to run: the troop cards you unlocked (per hero), the heroes
## you can play, and some stats. Saved as JSON in user://profiles/<name>.json
## (on Windows: %APPDATA%/Godot/app_userdata/<project name>/profiles).

const DIR := "user://profiles/"
const STARTING_HEROES := ["pietr", "goblin_king"]  # new heroes get added when unlocked

var name := ""
var heroes: Array = STARTING_HEROES.duplicate()
var unlocked_cards := {"pietr": [], "goblin_king": []}  # hero -> card names, for good
var runs := 0           # runs started
var best_boss := 0      # the furthest boss reached
var final_wins := 0     # final bosses beaten


static func list_names() -> Array:
	var names := []
	if DirAccess.dir_exists_absolute(DIR):
		for file in DirAccess.get_files_at(DIR):
			if file.ends_with(".json"):
				names.append(file.get_basename())
	names.sort()
	return names


static func create(profile_name: String) -> Profile:
	var profile := Profile.new()
	profile.name = profile_name
	profile.save()
	return profile


static func load_named(profile_name: String) -> Profile:
	var profile := Profile.new()
	profile.name = profile_name
	var file := FileAccess.open(DIR + profile_name + ".json", FileAccess.READ)
	if file == null:
		return profile
	var data = JSON.parse_string(file.get_as_text())
	if data is Dictionary:
		profile.heroes = data.get("heroes", STARTING_HEROES.duplicate())
		for hero in STARTING_HEROES:
			if not hero in profile.heroes:
				profile.heroes.append(hero)  # heroes everyone starts with
		var cards: Dictionary = data.get("unlocked_cards", {})
		for hero in profile.unlocked_cards:
			profile.unlocked_cards[hero] = cards.get(hero, [])
		profile.runs = int(data.get("runs", 0))
		profile.best_boss = int(data.get("best_boss", 0))
		profile.final_wins = int(data.get("final_wins", 0))
	return profile


static func delete_named(profile_name: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + profile_name + ".json"))


static func valid_name(profile_name: String) -> bool:
	# Used as a file name: letters, digits, spaces, - and _ only.
	var regex := RegEx.create_from_string("^[A-Za-z0-9 _-]{1,20}$")
	return regex.search(profile_name.strip_edges()) != null


func save() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(DIR + name + ".json", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"heroes": heroes, "unlocked_cards": unlocked_cards,
		"runs": runs, "best_boss": best_boss, "final_wins": final_wins}, "  "))


func summary() -> String:
	return "%d runs · best boss %d · %d final bosses beaten" % [runs, best_boss, final_wins]
