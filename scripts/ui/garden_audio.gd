extends Node

const VARIATIONS := ["click","plant","water","harvest","spice","leaf"]
const AUDIO_PATH := "res://assets/audio/"
var channels: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var settings: Dictionary = {}
var variants := RandomNumberGenerator.new()
var sounds: Dictionary = {}
var last_play: Dictionary = {}
var paused := false

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	variants.randomize()
	music = player()
	ambience = player()
	for index: int in range(4):
		channels.append(player())

func player() -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	add_child(node)
	return node

func sound(id: String, loop := false) -> AudioStream:
	if not sounds.has(id):
		var stream := load(AUDIO_PATH+id+".ogg") as AudioStreamOggVorbis
		if stream != null:
			stream.loop = loop
		sounds[id] = stream
	return sounds[id]

func apply_loop(node: AudioStreamPlayer, id: String, amount: float) -> void:
	node.volume_db = linear_to_db(maxf(0.0001,amount))
	if id.is_empty() or amount <= 0.001:
		node.stop()
		return
	var stream := sound(id,true)
	if node.stream != stream: node.stream = stream
	if not node.playing and not paused: node.play()
	node.stream_paused = paused

func configure(options: Dictionary, farm: bool, weather: String, area := 1, town := false) -> void:
	settings = options
	if music == null: return
	var master := float(settings.get("master",0.8)) if settings.get("sound",true) else 0.0
	apply_loop(music,"music",master*float(settings.get("music",0.45))*0.7)
	var air := "rain" if weather == "moon" else "town" if town else "tomato" if area==2 else "farm"
	apply_loop(ambience,air if farm or town else "",master*float(settings.get("ambience",0.5))*0.7)
	if master == 0.0:
		for node: AudioStreamPlayer in channels:
			node.stop()

func suspend(value: bool) -> void:
	paused = value
	if music == null: return
	music.stream_paused = paused
	ambience.stream_paused = paused
	if paused:
		for node: AudioStreamPlayer in channels: node.stop()

func effect(id: String, bus: String) -> void:
	if paused or channels.is_empty() or not settings.get("sound",true): return
	var amount := float(settings.get("master",0.8))*float(settings.get(bus,0.7))
	if amount <= 0.001: return
	var now := Time.get_ticks_msec()
	if now-int(last_play.get(id,-1000)) < 115: return
	for node: AudioStreamPlayer in channels:
		if node.playing: continue
		var variation := str(variants.randi_range(0,2)) if id in VARIATIONS else "0"
		node.stream = sound(id+variation)
		node.pitch_scale = variants.randf_range(0.94,1.06)
		node.volume_db = linear_to_db(amount*0.75)
		node.play()
		last_play[id] = now
		return
