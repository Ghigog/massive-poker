class_name Sfx
extends Node
## Sound effects through Godot's audio system. Several sounds can overlap, each has its
## own volume, and most get a slightly random pitch so repeats don't sound robotic.
##
## The .wav files are in res://assets/sounds (list in the README there). hit_2.wav etc.
## are variants of hit.wav: one is picked at random. Replace a file to change a sound.
## The game calls play("name") at the moment something happens on screen.

const SOUND_DIR := "res://assets/sounds/"
const VOICES := 8             # how many sounds can play at the same time
const DEFAULT_DB := -6.0      # volume in decibels (-6 is about half as loud)
const PITCH_SPREAD := 0.06    # random pitch change, up to 6% up or down
const REPEAT_GAP_MS := 60     # the same sound twice within this time plays once
# Sounds that need their own volume
const VOLUME := {
	"card_deal": -10.0, "card_flip": -8.0, "card_select": -14.0, "card_deselect": -14.0,
	"chips": -9.0, "check": -9.0, "fold": -10.0, "hit": -8.0, "death": -10.0,
	"boss_appear": -8.0, "recruit": -9.0, "enemy_recruit": -9.0,
}

const SETTINGS := "user://settings.cfg"  # the volume is kept here between sessions
const DEFAULT_VOLUME := 0.4   # master volume, 0 to 1 (the sounds were too loud at 1)

var enabled := true
var volume := DEFAULT_VOLUME
var streams := {}             # sound name -> its AudioStreams (variants)
var players := []
var next_player := 0
var last_played := {}         # sound name -> time in ms, to skip doubles


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	load_sounds()
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		volume = config.get_value("sound", "volume", DEFAULT_VOLUME)
	set_volume(volume)


func load_sounds() -> void:
	var variant := RegEx.create_from_string("_\\d+$")
	for file in DirAccess.get_files_at(SOUND_DIR):
		# In an exported game the folder lists "x.wav.import" instead of "x.wav"
		file = file.trim_suffix(".import").trim_suffix(".remap")
		if not file.ends_with(".wav"):
			continue
		var name := variant.sub(file.get_basename(), "")
		var stream: AudioStream = load(SOUND_DIR + file)
		if not streams.has(name):
			streams[name] = []
		if stream and not stream in streams[name]:
			streams[name].append(stream)


func play(name: String, delay := 0.0) -> void:
	if delay > 0:
		get_tree().create_timer(delay).timeout.connect(func(): play(name))
		return
	if not enabled or not streams.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - last_played.get(name, -1000) < REPEAT_GAP_MS:
		return
	last_played[name] = now
	var player: AudioStreamPlayer = players[next_player]  # the oldest voice gets reused
	next_player = (next_player + 1) % VOICES
	player.stream = streams[name].pick_random()
	player.volume_db = VOLUME.get(name, DEFAULT_DB)
	# Tunes (hand jingles, fanfares) keep their pitch; noises get a little variety
	var tune := name.begins_with("hand_") or name in ["boss_defeated", "game_over", "boss_appear"]
	player.pitch_scale = 1.0 if tune else randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	player.play()


func set_volume(value: float, save := false) -> void:
	# The master volume, 0 (silent) to 1 (full). save: remember it for next time.
	volume = clamp(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(max(volume, 0.0001)))
	if save:
		var config := ConfigFile.new()
		config.load(SETTINGS)
		config.set_value("sound", "volume", volume)
		config.save(SETTINGS)


func toggle() -> bool:
	enabled = not enabled
	if not enabled:
		for player in players:
			player.stop()
	return enabled
