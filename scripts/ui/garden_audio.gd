extends Node

const VARIATIONS := ["click","plant","water","harvest","spice","leaf"]
const AUDIO_PATH := "res://assets/audio/"
var channels: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var music_channels: Array[AudioStreamPlayer]=[]
var air_channels: Array[AudioStreamPlayer]=[]
var loop_targets: Dictionary={}
var fades: Dictionary={}
var settings: Dictionary = {}
var variants := RandomNumberGenerator.new()
var sounds: Dictionary = {}
var last_play: Dictionary = {}
var paused := false

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	variants.randomize()
	music_channels=[player(),player()]
	air_channels=[player(),player()]
	music=music_channels[0]
	ambience=air_channels[0]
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

func blend(label: String,pair: Array[AudioStreamPlayer],id: String,amount: float) -> void:
	var previous: Dictionary=loop_targets.get(label,{"id":"","index":0})
	var previous_index: int=previous.index
	var desired:=id if amount>0.001 else ""
	var index:=previous_index if previous.id==desired else 1-previous_index
	var db:=linear_to_db(maxf(0.0001,amount))
	if previous.id==desired:
		if not fades.has(label) and not desired.is_empty(): pair[index].volume_db=db
		return
	if fades.has(label):
		fades[label].kill()
		fades.erase(label)
	var fading_out:=pair[previous_index]
	var fading_in:=pair[index]
	loop_targets[label]={"id":desired,"index":index}
	var fade:=create_tween().set_parallel(true)
	if not desired.is_empty():
		fading_in.stop()
		fading_in.stream=sound(desired,true)
		fading_in.volume_db=-60
		if fading_in.stream!=null:
			fading_in.play()
			fading_in.stream_paused=paused
		fade.tween_property(fading_in,"volume_db",db,0.65)
	if fading_out.playing:
		fade.tween_property(fading_out,"volume_db",-60.0,0.65)
	fades[label]=fade
	fade.finished.connect(func() -> void:
		fading_out.stop()
		fades.erase(label)
		if not desired.is_empty():
			var master:=float(settings.get("master",0.8)) if settings.get("sound",true) else 0.0
			var group: String="music" if label=="music" else "ambience"
			fading_in.volume_db=linear_to_db(maxf(0.0001,master*float(settings.get(group,0.5))*0.7)))

func configure(options: Dictionary,farm: bool,weather: String,area := 1,town := false,screen := 0) -> void:
	settings=options
	if music==null: return
	var master:=float(settings.get("master",0.8)) if settings.get("sound",true) else 0.0
	var melody: String="town_score" if town or screen==3 else "tomato_score" if area==2 else "music"
	blend("music",music_channels,melody,master*float(settings.get("music",0.45))*0.7)
	var air: String="rain" if weather=="moon" else "town" if town else "market_air" if screen==3 else "kitchen_air" if screen==1 else "tomato" if area==2 else "farm"
	blend("air",air_channels,air if farm or town or screen in [1,3] else "",master*float(settings.get("ambience",0.5))*0.7)
	if master==0.0:
		for node: AudioStreamPlayer in channels: node.stop()

func shutdown() -> void:
	for fade: Tween in fades.values(): fade.kill()
	fades.clear()
	loop_targets.clear()
	for node: AudioStreamPlayer in music_channels+air_channels+channels:
		if not is_instance_valid(node): continue
		node.stream_paused=false
		node.stop()
		node.stream=null

func _exit_tree() -> void:
	shutdown()

func suspend(value: bool) -> void:
	paused=value
	for node: AudioStreamPlayer in music_channels+air_channels: node.stream_paused=paused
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
		if node.stream==null: return
		node.pitch_scale = variants.randf_range(0.94,1.06)
		node.volume_db = linear_to_db(amount*0.75)
		node.play()
		last_play[id] = now
		return
