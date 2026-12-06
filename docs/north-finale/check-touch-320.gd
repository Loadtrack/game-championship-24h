extends SceneTree

const Scene := preload("res://dispatch/first_dispatch.tscn")
const FINAL := "30-three-cities.json"
var page: Control
var prefix := "user://touch320-%d" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for i in range(5):
		await process_frame

func touch(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	root.size = Vector2i(320, 640)
	var saved := CampaignProgress.new(prefix)
	for path in DispatchLevel.CAMPAIGN:
		saved.runs[path.get_file()] = []
	saved.runs[FINAL] = [0, 1, 2, 3, 4, 5]
	saved.earned_endless = true
	saved.best_stars[FINAL] = 3
	saved.sound_enabled = false
	saved.changed()
	var scene := Scene.instantiate()
	page = scene.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	root.add_child(scene)
	await settle()
	print("Root physical: ", root.size, "; label ", page.get_node("Routes").text)
	var menu: PopupMenu = page.get_node("Routes").get_popup()
	page.get_node("Routes").show_popup()
	await settle()
	print("First popup ", menu.position, " ", menu.size, " embedding ", menu.is_embedded())
	await touch(Vector2(48,606))
	print("After touch #30: ", page.progress.active, " (visible = ",menu.visible,")")
	if page.progress.active != FINAL:
		quit(1)
		return
	page.get_node("Result/Schedule").pressed.emit()
	await settle()
	print("Second popup ", menu.position, " ", menu.size)
	await touch(Vector2(48,623))
	for i in range(500):
		if page.progress.in_endless: break
		OS.delay_msec(3)
		await process_frame
	print("After touch endless: ",page.progress.in_endless)
	var valid: bool = page.progress.in_endless and root.size == Vector2i(320, 640)
	scene.queue_free()
	await process_frame
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])
	quit(0 if valid else 1)
