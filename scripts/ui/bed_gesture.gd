extends Node

signal swept(beds: Array)
signal preview(beds: Array)

const HOLD_TIME := 0.37
const CANCEL_DISTANCE := 13.0

var targets: Dictionary
var scroll: ScrollContainer
var contact := -1
var origin := Vector2.ZERO
var current := Vector2.ZERO
var time_held := 0.0
var armed := false
var selected: Array[int] = []

func _process(delta: float) -> void:
	if contact < 0 or armed:
		return
	time_held += delta
	if time_held >= HOLD_TIME:
		armed = true
		scroll.set_process_input(false)
		scroll.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
		add_segment(origin,current)

func at(point: Vector2) -> int:
	if not is_instance_valid(scroll) or not scroll.get_global_rect().has_point(point):
		return -1
	for id: int in targets:
		var control: Control = targets[id]
		if control.get_global_rect().has_point(point):
			return id
	return -1

func add_segment(from: Vector2, to: Vector2) -> void:
	var count := clampi(ceili(from.distance_to(to)/22.0),1,48)
	for index: int in range(count+1):
		var id := at(from.lerp(to,float(index)/count))
		if id >= 0 and not selected.has(id):
			selected.append(id)
	preview.emit(selected)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and contact < 0 and at(event.position) >= 0:
			contact = event.index
			origin = event.position
			current = origin
			time_held = 0
			selected.clear()
		elif not event.pressed and event.index == contact:
			contact = -1
			if armed:
				armed = false
				scroll.set_process_input(true)
				scroll.propagate_notification(Control.NOTIFICATION_SCROLL_END)
				swept.emit(selected.duplicate())
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == contact:
		if not armed and origin.distance_to(event.position) > CANCEL_DISTANCE:
			contact = -1
			return
		if armed:
			add_segment(current,event.position)
			get_viewport().set_input_as_handled()
		current = event.position
