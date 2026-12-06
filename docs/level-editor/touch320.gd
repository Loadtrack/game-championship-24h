extends SceneTree

const Scene := preload("res://dispatch/first_dispatch.tscn")
const Draft := preload("res://dispatch/editor/draft.gd")
var prefix := "user://editor-touch320-%d" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func settle(n := 5) -> void:
	for i in range(n):
		await process_frame

func tap(x: int, y: int) -> void:
	for held in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = Vector2(x, y)
		event.pressed = held
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	root.size = Vector2i(320, 640)
	var scene := Scene.instantiate()
	var page := scene.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	page.editor_draft_path = prefix + "-draft.json"
	root.add_child(scene)
	await settle(15)
	await tap(262, 614) # Editor
	var edit := scene.get_node_or_null("LevelEditor")
	if not edit or not edit.visible:
		printerr("320 × 640: no editor after touch")
		quit(1)
		return
	await tap(160,449) # direction popup
	await tap(160,520) # right
	await tap(60,235) # red rear
	await tap(55,489) # new
	await tap(56,449) # color popup
	await tap(56,520) # blue
	await tap(160,449)
	await tap(160,589) # left
	await tap(260,235)
	await tap(229,68) # tickets
	await tap(45,194)
	await tap(122,194)
	await tap(228,571) # check
	await settle(40)
	var blocked: bool = edit.draft.state == Draft.State.IMPOSSIBLE
	await tap(82,68)
	await tap(260,235) # same edge bus
	await tap(160,449)
	await tap(160,553) # down
	await tap(228,571)
	await settle(40)
	var solved: bool = edit.draft.state == Draft.State.READY
	await tap(160,614) # real trial
	await tap(266,417) # blue
	await settle(170)
	await tap(53,417) # red
	await settle(255)
	var won := bool(page.trial_layout and page.route.complete())
	print("Trial status ", page.trial_layout != null, " history ", page.route.history, " result ", page.get_node("Result").visible)
	await tap(160,519)
	var returned: bool = edit.visible and edit.draft.data.queue == ["red", "blue"] and edit.draft.data.buses[1].direction == "down"
	print("actual screen touches ", root.size, ": blocked=",blocked, " solved=",solved," won=",won," returned=",returned)
	scene.queue_free()
	await settle()
	quit(0 if blocked and solved and won and returned else 1)
