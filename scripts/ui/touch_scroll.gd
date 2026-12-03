extends ScrollContainer

const DRAG_THRESHOLD := 12.0
var tracking := -1
var start_y := 0.0
var start_scroll := 0
var dragging := false
var glide: Tween

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and tracking == -1 and get_global_rect().has_point(event.position) and get_v_scroll_bar().visible:
			if glide: glide.kill()
			tracking = event.index
			start_y = event.position.y
			start_scroll = scroll_vertical
		elif not event.pressed and event.index == tracking:
			tracking = -1
			if dragging:
				dragging = false
				propagate_notification(NOTIFICATION_SCROLL_END)
		return
	if event is InputEventScreenDrag and event.index == tracking:
		var distance: float = start_y-event.position.y
		if not dragging and absf(distance) < DRAG_THRESHOLD:
			return
		if not dragging:
			dragging = true
			propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroll_vertical = roundi(start_scroll+distance)
		if glide: glide.kill()
		glide = create_tween()
		glide.tween_property(self,"scroll_vertical",roundi(scroll_vertical-event.velocity.y*0.13),0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.06)
		get_viewport().set_input_as_handled()
