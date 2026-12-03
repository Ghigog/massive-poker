extends SceneTree
## Makes the recruit sounds for every unit (placeholders until real recordings arrive):
##   recruit_gnome      - a squeaky little "hup-hey!" and a jingle of his hat bell
##   recruit_archer     - the bow creaks, the string twangs, an arrow whooshes into wood
##   recruit_phoenix    - a burst of crackling fire and a bird cry with an echo
##   recruit_turtle     - two wooden knocks on his shell and a posh little "hm-hm"
##   recruit_frog       - a "ribbit" and a tiny sword being drawn
##   recruit_piranha    - snap-snap-CHOMP
##   recruit_bear       - metal clanks, a servo whirr and a hiss of steam
##   recruit_goblin     - a bottle clink, a "hic!" and a sloppy "heyyy"
##   recruit_skelly     - rattling bones and the creaky wheel
##   recruit_kondor     - heavy wing flaps and a low "grawk"
##   recruit_harpy      - a nasty rising screech
##   recruit_bees       - an angry buzzing swarm swelling up
##   recruit_helicopter - rotor chops speeding up
##   recruit_horseman   - galloping hooves and a hollow "ha-ha-ha"
## Run from the project folder:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/make_unit_sounds.gd
## Writes assets/sounds/recruit_<unit key>.wav. Replace them with real sounds any time.
##
## How they're made: a buzzing tone shaped by "formant" filters sounds like a voice;
## a burst of noise in a short delay loop sounds like a plucked string (Karplus-Strong);
## filtered noise is wind, fire and whooshes.

const RATE := 44100
const OUT := "res://assets/sounds/"


func _initialize() -> void:
	seed(3)  # the same sounds every run
	var sounds := {"gnome": gnome, "archer": archer, "phoenix": phoenix, "turtle": turtle,
		"frog": frog, "piranha": piranha, "bear": bear, "goblin": goblin, "skelly": skelly,
		"kondor": kondor, "harpy": harpy, "bees": bees, "helicopter": helicopter,
		"horseman": horseman}
	for key in sounds:
		save("recruit_" + key, sounds[key].call())
	print("Wrote ", sounds.size(), " recruit sounds to ", OUT)
	quit()


# ---------- Building blocks ----------

func silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	out.fill(0.0)
	return out


func add(target: PackedFloat32Array, sound: PackedFloat32Array, start: float, gain := 1.0) -> void:
	# Mixes `sound` into `target` from `start` seconds on (target must be long enough).
	var offset := int(start * RATE)
	for i in min(sound.size(), target.size() - offset):
		target[offset + i] += sound[i] * gain


func noise(seconds: float) -> PackedFloat32Array:
	var out := silence(seconds)
	for i in out.size():
		out[i] = randf_range(-1.0, 1.0)
	return out


func fade(sound: PackedFloat32Array, attack: float, decay: float) -> PackedFloat32Array:
	# Fade in over `attack` seconds, then die away (bigger decay = shorter).
	# The last 20% always fades to silence, so nothing stops with a click.
	var tail := sound.size() * 0.2
	for i in sound.size():
		var t := float(i) / RATE
		var end: float = min(1.0, (sound.size() - i) / tail)
		sound[i] *= min(1.0, t / max(attack, 0.0001)) * exp(-decay * t) * end
	return sound


func swell(sound: PackedFloat32Array) -> PackedFloat32Array:
	# Soft rise and fall over the whole sound (a sine hump).
	for i in sound.size():
		sound[i] *= sin(PI * float(i) / sound.size())
	return sound


func filtered(sound: PackedFloat32Array, kind: String, freq_start: float, freq_end: float,
		q: float) -> PackedFloat32Array:
	# A "biquad" filter whose frequency slides from freq_start to freq_end.
	# kind: "lowpass" (muffle) or "bandpass" (keep only a band, e.g. a vowel or a whistle).
	var out := PackedFloat32Array()
	out.resize(sound.size())
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	for i in sound.size():
		if i % 32 == 0:  # recompute the filter every 32 samples as the frequency slides
			var freq: float = lerp(freq_start, freq_end, float(i) / sound.size())
			var w: float = TAU * min(freq, RATE * 0.45) / RATE
			var alpha := sin(w) / (2.0 * q)
			var a0 := 1.0 + alpha
			if kind == "lowpass":
				b0 = (1.0 - cos(w)) / 2.0 / a0
				b1 = (1.0 - cos(w)) / a0
				b2 = b0
			else:
				b0 = alpha / a0
				b1 = 0.0
				b2 = -alpha / a0
			a1 = -2.0 * cos(w) / a0
			a2 = (1.0 - alpha) / a0
		var x := sound[i]
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		out[i] = y
	return out


func pluck(freq: float, seconds: float, damping := 0.996) -> PackedFloat32Array:
	# Karplus-Strong: noise running round a short loop turns into a plucked string.
	var loop := noise(1.0 / freq)
	var out := silence(seconds)
	var n := loop.size()
	for i in out.size():
		var j := i % n
		var next := (j + 1) % n
		out[i] = loop[j]
		loop[j] = (loop[j] + loop[next]) * 0.5 * damping
	return out


func voice(pitch_start: float, pitch_end: float, seconds: float, formants: Array,
		vibrato := 0.0) -> PackedFloat32Array:
	# A buzzing tone (like vocal cords) shaped by formant filters (like a mouth saying a vowel).
	# formants: [[frequency, gain], ...]
	var buzz := silence(seconds)
	var phase := 0.0
	for i in buzz.size():
		var t := float(i) / buzz.size()
		var pitch: float = lerp(pitch_start, pitch_end, t) * (1.0 + 0.04 * sin(TAU * vibrato * i / RATE))
		phase = fmod(phase + pitch / RATE, 1.0)
		buzz[i] = 2.0 * phase - 1.0
	var out := silence(seconds)
	for formant in formants:
		add(out, filtered(buzz, "bandpass", formant[0], formant[0], 6.0), 0.0, formant[1])
	return out


func bell(freq: float, seconds: float) -> PackedFloat32Array:
	var out := silence(seconds)
	for partial in [[1.0, 1.0, 6.0], [2.76, 0.4, 10.0], [5.4, 0.2, 16.0]]:
		var tone := silence(seconds)
		for i in tone.size():
			tone[i] = sin(TAU * freq * partial[0] * i / RATE)
		add(out, fade(tone, 0.001, partial[2]), 0.0, partial[1])
	return out


func save(name: String, sound: PackedFloat32Array) -> void:
	var peak := 0.0
	for s in sound:
		peak = max(peak, abs(s))
	var data := PackedByteArray()
	data.resize(sound.size() * 2)
	var tail := int(0.01 * RATE)  # tiny fade at the end against clicks
	for i in sound.size():
		var s: float = sound[i] / max(peak, 0.0001) * 0.85
		if i > sound.size() - tail:
			s *= float(sound.size() - i) / tail
		data.encode_s16(i * 2, int(clamp(s, -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	wav.save_to_wav(ProjectSettings.globalize_path(OUT + name + ".wav"))


# ---------- The sounds ----------

func gnome() -> PackedFloat32Array:
	var out := silence(0.9)
	# "h" breaths before each syllable
	add(out, fade(filtered(noise(0.04), "bandpass", 2200, 2200, 2.0), 0.005, 40), 0.0, 0.6)
	add(out, fade(filtered(noise(0.04), "bandpass", 2400, 2400, 2.0), 0.005, 40), 0.17, 0.6)
	# "hup" (an "u" vowel, short) then "hey!" (an "e" vowel, rising and wobbling).
	# The formants are set high, as if the mouth were tiny: a gnome.
	add(out, fade(voice(390, 470, 0.11, [[420, 1.0], [1150, 0.5], [2900, 0.15]]), 0.01, 18), 0.02)
	add(out, fade(voice(470, 640, 0.24, [[700, 1.0], [2300, 0.6], [3300, 0.2]], 9.0), 0.01, 7), 0.19)
	# The bell on his pointy hat
	add(out, bell(2637, 0.45), 0.42, 0.25)
	add(out, bell(3520, 0.4), 0.48, 0.18)
	return out


func archer() -> PackedFloat32Array:
	var out := silence(1.4)
	# The bow creaks as it's drawn: a narrow band of noise that rises, in little grains
	var creak := filtered(noise(0.38), "bandpass", 300, 900, 9.0)
	for i in creak.size():
		creak[i] *= 0.5 + 0.5 * sign(sin(TAU * 55.0 * i / RATE))
	add(out, fade(creak, 0.15, 2.0), 0.0, 6.0)
	# Twang: a low plucked string, plus its octave for body
	add(out, fade(pluck(98, 0.9, 0.995), 0.001, 3.0), 0.38, 1.0)
	add(out, fade(pluck(196, 0.6, 0.993), 0.001, 4.0), 0.38, 0.35)
	# The arrow flies: a whoosh that rises in pitch
	add(out, swell(filtered(noise(0.24), "bandpass", 1200, 3800, 2.5)), 0.42, 0.7)
	# ...and thunks into a wooden target
	add(out, fade(filtered(noise(0.06), "lowpass", 900, 300, 1.0), 0.001, 40), 0.68, 1.2)
	add(out, fade(pluck(150, 0.25, 0.96), 0.001, 8.0), 0.68, 0.6)
	return out


func phoenix() -> PackedFloat32Array:
	var out := silence(1.6)
	# Fire bursts up: noise that opens from a rumble to a roar, then settles
	var roar := filtered(noise(1.1), "lowpass", 250, 3500, 0.8)
	add(out, swell(roar), 0.0, 0.8)
	# Crackles: tiny sharp clicks scattered through the fire
	for k in 60:
		var spark := fade(filtered(noise(0.012), "bandpass", randf_range(2500, 5000),
				randf_range(2500, 5000), 3.0), 0.0005, 300)
		add(out, spark, randf_range(0.05, 1.1), randf_range(0.3, 0.8))
	# The cry: a bright, wobbling tone that swoops up and falls, with an echo
	add(out, fade(cry(0.55), 0.03, 2.0), 0.35, 0.9)
	add(out, fade(cry(0.35), 0.03, 3.0), 0.95, 0.35)
	# A shimmer of embers at the end
	add(out, bell(3136, 0.5), 1.05, 0.15)
	add(out, bell(4186, 0.45), 1.12, 0.12)
	return out


func cry(seconds: float) -> PackedFloat32Array:
	var out := silence(seconds)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		# Swoop: 900 Hz up to 1700 and back down to 1250, wobbling fast like a bird call
		var pitch := 900.0 + 800.0 * sin(PI * min(t * 1.6, 1.0)) * (1.0 - 0.45 * t)
		pitch *= 1.0 + 0.035 * sin(TAU * 26.0 * i / RATE)
		phase = fmod(phase + pitch / RATE, 1.0)
		out[i] = sin(TAU * phase) + 0.45 * sin(2 * TAU * phase) + 0.2 * sin(3 * TAU * phase)
	return out


func turtle() -> PackedFloat32Array:
	var out := silence(1.0)
	# Knock, knock: a hollow wooden shell
	for start in [0.0, 0.16]:
		add(out, fade(pluck(180, 0.2, 0.95), 0.001, 14.0), start, 1.0)
		add(out, fade(filtered(noise(0.04), "lowpass", 700, 300, 1.0), 0.001, 50), start, 0.8)
	# A low, posh "hm-hm" (a hummed "m": a deep buzz through a closed-mouth formant)
	add(out, fade(voice(150, 140, 0.16, [[250, 1.0], [1000, 0.2]]), 0.02, 6), 0.42, 0.9)
	add(out, fade(voice(140, 118, 0.26, [[250, 1.0], [1000, 0.2]], 5.0), 0.02, 4), 0.62, 0.9)
	return out


# ---------- Unlockable cards and the Goblin King's troops ----------

func knock(freq: float, decay := 14.0) -> PackedFloat32Array:
	# A short hollow knock: a damped pluck plus a thump of muffled noise.
	var out := fade(pluck(freq, 0.2, 0.95), 0.001, decay)
	add(out, fade(filtered(noise(0.04), "lowpass", 800, 300, 1.0), 0.001, 50), 0.0, 0.8)
	return out


func frog() -> PackedFloat32Array:
	var out := silence(0.9)
	# "Rib-bit": two croaks, a low buzz pulsing fast through a wide "o" formant
	for start in [0.0, 0.2]:
		var croak := voice(150, 120, 0.13, [[500, 1.0], [1300, 0.4]])
		for i in croak.size():
			croak[i] *= 0.5 + 0.5 * sign(sin(TAU * 38.0 * i / RATE))
		add(out, fade(croak, 0.005, 10), start, 1.0)
	# A tiny sword slides out of its sheath: a thin rising whistle of noise and a ting
	add(out, swell(filtered(noise(0.2), "bandpass", 3000, 6000, 6.0)), 0.45, 0.6)
	add(out, bell(4699, 0.35), 0.63, 0.25)
	return out


func piranha() -> PackedFloat32Array:
	var out := silence(0.8)
	# Snap, snap, CHOMP: sharp clacks of teeth, the last one bigger and wetter
	for snap in [[0.0, 0.6], [0.14, 0.7], [0.3, 1.0]]:
		add(out, fade(filtered(noise(0.05), "bandpass", 1800, 900, 2.0), 0.0005, 60), snap[0], snap[1])
		add(out, knock(260 if snap[1] < 1.0 else 140, 20.0), snap[0], snap[1] * 0.7)
	add(out, fade(filtered(noise(0.25), "lowpass", 600, 200, 1.0), 0.01, 12), 0.33, 0.5)  # slurp
	return out


func bear() -> PackedFloat32Array:
	var out := silence(1.5)
	# Heavy metal clanks: clangy bells low down
	add(out, bell(180, 0.7), 0.0, 0.9)
	add(out, bell(150, 0.7), 0.22, 0.9)
	# A servo whirr: a buzz sliding up
	var whirr := silence(0.5)
	var phase := 0.0
	for i in whirr.size():
		phase = fmod(phase + lerp(120.0, 420.0, float(i) / whirr.size()) / RATE, 1.0)
		whirr[i] = 2.0 * phase - 1.0
	add(out, swell(filtered(whirr, "lowpass", 900, 1600, 0.9)), 0.45, 0.5)
	# ...and a hiss of steam
	add(out, fade(filtered(noise(0.55), "bandpass", 5000, 3500, 1.2), 0.02, 4), 0.9, 0.7)
	return out


func goblin() -> PackedFloat32Array:
	var out := silence(1.0)
	add(out, bell(2093, 0.25), 0.0, 0.35)                                   # bottle clink
	add(out, bell(2637, 0.2), 0.05, 0.25)
	# "Hic!": a short gasp of breath and a high, quick "i" vowel
	add(out, fade(filtered(noise(0.04), "bandpass", 2600, 2600, 2.0), 0.002, 60), 0.2, 0.6)
	add(out, fade(voice(330, 420, 0.07, [[350, 1.0], [2600, 0.6]]), 0.002, 30), 0.22)
	# A sloppy, wobbling "heyyy" sliding down
	add(out, fade(voice(260, 170, 0.45, [[650, 1.0], [1900, 0.5], [2600, 0.2]], 4.0), 0.03, 3), 0.42)
	return out


func skelly() -> PackedFloat32Array:
	var out := silence(1.2)
	# Rattling bones: lots of little dry knocks
	for k in 14:
		add(out, knock(randf_range(500, 900), 40.0), k * 0.035 + randf_range(0, 0.01), randf_range(0.4, 0.7))
	# The wheel creaks round: pulsing narrow noise, sliding in pitch
	var creak := filtered(noise(0.6), "bandpass", 500, 350, 10.0)
	for i in creak.size():
		creak[i] *= 0.5 + 0.5 * sign(sin(TAU * 18.0 * i / RATE))
	add(out, swell(creak), 0.55, 6.0)
	return out


func kondor() -> PackedFloat32Array:
	var out := silence(1.3)
	# Heavy wing flaps: big low whooshes
	for start in [0.0, 0.25, 0.5]:
		add(out, swell(filtered(noise(0.18), "lowpass", 300, 900, 1.0)), start, 1.2)
	# A low, croaky "grawk"
	var grawk := voice(130, 95, 0.4, [[600, 1.0], [1100, 0.6], [2400, 0.2]])
	for i in grawk.size():
		grawk[i] *= 0.6 + 0.4 * sign(sin(TAU * 30.0 * i / RATE))
	add(out, fade(grawk, 0.02, 4), 0.78, 1.0)
	return out


func harpy() -> PackedFloat32Array:
	var out := silence(1.0)
	# A nasty screech: a high voice climbing, with a fast wobble and a hiss on top
	add(out, fade(voice(600, 1100, 0.7, [[1200, 1.0], [2800, 0.8], [3600, 0.4]], 14.0), 0.03, 2.5), 0.0)
	add(out, swell(filtered(noise(0.7), "bandpass", 3000, 5000, 3.0)), 0.0, 0.3)
	return out


func bees() -> PackedFloat32Array:
	var out := silence(1.3)
	# Many buzzing tones a little out of tune with each other, swelling up and away
	for k in 6:
		var buzz := silence(1.2)
		var phase := 0.0
		var pitch := randf_range(190, 260)
		for i in buzz.size():
			var wobble := 1.0 + 0.05 * sin(TAU * randf_range(5, 9) * i / RATE + k)
			phase = fmod(phase + pitch * wobble / RATE, 1.0)
			buzz[i] = 2.0 * phase - 1.0
		add(out, swell(filtered(buzz, "bandpass", 900, 1400, 1.5)), randf_range(0.0, 0.1), 0.5)
	return out


func helicopter() -> PackedFloat32Array:
	var out := silence(1.5)
	# Rotor chops: bursts of low noise, closer and closer together as it spins up
	var t := 0.0
	var gap := 0.16
	while t < 1.3:
		add(out, fade(filtered(noise(0.07), "lowpass", 500, 250, 1.0), 0.002, 30), t, 1.0)
		t += gap
		gap = max(0.06, gap * 0.88)
	# The engine whine underneath
	add(out, swell(voice(300, 520, 1.4, [[1500, 0.3], [3000, 0.15]])), 0.0, 0.4)
	return out


func horseman() -> PackedFloat32Array:
	var out := silence(1.6)
	# Galloping hooves: knocks in threes
	for gallop in 3:
		for step in 3:
			add(out, knock(220 + step * 30, 30.0), gallop * 0.26 + step * 0.06, 0.8)
	# A hollow "ha-ha-ha" from somewhere below where his head should be
	for k in 3:
		add(out, fade(filtered(noise(0.03), "bandpass", 1500, 1500, 2.0), 0.002, 60), 0.85 + k * 0.17, 0.4)
		add(out, fade(voice(140 - k * 10, 120 - k * 10, 0.13, [[700, 1.0], [1200, 0.6]]), 0.01, 12),
				0.86 + k * 0.17)
	return out
