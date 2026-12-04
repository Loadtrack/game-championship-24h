extends "res://paper.gd"

enum Screen { COVER, AIM, MOVING, TRANSFER, MISSED, DELIVERED, PAUSE }
const MAIN_BUTTON := Rect2(62,495,293,62)
const AGAIN_BUTTON := Rect2(405,495,170,62)
const STARTS := [Vector2(155,463),Vector2(156,452)]
const TARGETS := [Vector2(902,410),Vector2(902,350)]
const STROKE_TIME := 2.25
const BRIDGE_SOUND := preload("res://audio/bridge.wav")
const RIVER_SOUND := preload("res://audio/open_water.wav")
const STROKE_SOUND := preload("res://audio/stroke.wav")
const BELL_SOUND := preload("res://audio/arrival.wav")

var screen := Screen.COVER
var before_pause := Screen.AIM
var leg := 0
var boat: Vector2 = STARTS[0]
var heading := Vector2.RIGHT
var stroke_age := 0.0
var strokes := 3
var clock := 0.0
var wake := PackedVector2Array()
var completed_paths: Array[PackedVector2Array] = []
var ambient := AudioStreamPlayer.new()
var effect := AudioStreamPlayer.new()
var muted := false

func _ready() -> void:
	add_child(ambient)
	add_child(effect)
	for sound in [BRIDGE_SOUND,RIVER_SOUND]:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = roundi(sound.get_length()*sound.mix_rate)
	set_ambience(0)

func _exit_tree() -> void:
	ambient.stop()
	effect.stop()

func set_ambience(section: int) -> void:
	ambient.stream = BRIDGE_SOUND if section == 0 else RIVER_SOUND
	ambient.play()

func cue(sound: AudioStream) -> void:
	effect.stream = sound
	effect.play()

func start_leg(section: int) -> void:
	leg = section
	if section == 0:
		completed_paths.clear()
	boat = STARTS[leg]
	heading = Vector2.RIGHT
	strokes = 3
	stroke_age = 0
	wake = PackedVector2Array([boat])
	screen = Screen.AIM
	set_ambience(section)

# Displacement due to the river over one full stroke, in chart coordinates.
func current(at: Vector2) -> Vector2:
	if leg == 0:
		return Vector2(57,12 + 8*sin(at.x/180.0))
	var irtysh := smoothstep(410,620,at.x)
	var deep := smoothstep(357,436,at.y)
	return Vector2(57 - 13*irtysh, 12 + irtysh*(84 + 42*deep))

func row_towards(point: Vector2) -> void:
	if screen != Screen.AIM or boat.distance_to(point) < 14:
		return
	heading = boat.direction_to(point)
	strokes -= 1
	stroke_age = 0
	screen = Screen.MOVING
	cue(STROKE_SOUND)

func _physics_process(dt: float) -> void:
	if screen == Screen.PAUSE:
		return
	clock += dt
	if screen == Screen.MOVING:
		var step := minf(dt,STROKE_TIME-stroke_age)
		var t := (stroke_age + step*.5)/STROKE_TIME
		boat += (heading*240.0*(1.65-1.3*t) + current(boat))*step/STROKE_TIME
		stroke_age += step
		if wake[-1].distance_to(boat)>5:
			wake.append(boat)
		if boat.distance_to(TARGETS[leg]) <= 43:
			wake.append(boat)
			completed_paths.append(wake.duplicate())
			screen = Screen.TRANSFER if leg == 0 else Screen.DELIVERED
			cue(BELL_SOUND)
		elif boat.y < 264 or boat.y > 598 or boat.x < 18 or boat.x > 1257:
			screen = Screen.MISSED
		elif stroke_age >= STROKE_TIME-.0001:
			screen = Screen.AIM if strokes>0 else Screen.MISSED
	queue_redraw()

func advance() -> void:
	match screen:
		Screen.COVER, Screen.DELIVERED: start_leg(0)
		Screen.TRANSFER: start_leg(1)
		Screen.MISSED: start_leg(leg)
		Screen.PAUSE: screen = before_pause

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_SPACE: advance()
			KEY_R:
				if screen in [Screen.AIM,Screen.MOVING,Screen.MISSED]: start_leg(leg)
			KEY_ESCAPE:
				if screen == Screen.PAUSE: screen = before_pause
				elif screen in [Screen.AIM,Screen.MOVING]:
					before_pause = screen
					screen = Screen.PAUSE
			KEY_M:
				muted = not muted
				AudioServer.set_bus_mute(0,muted)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = event.position
		if screen == Screen.AIM and Rect2(0,112,1280,506).has_point(point):
			row_towards(point)
		elif screen == Screen.PAUSE and AGAIN_BUTTON.has_point(point):
			start_leg(leg)
		elif MAIN_BUTTON.has_point(point):
			advance()
		queue_redraw()

func water_chart() -> void:
	page_base()
	label(49,44,"РЕЧНАЯ ПОЧТА    /    ОМСК",15,MUTED)
	label(47,97,"Юбилейный мост" if leg==0 else "Устье Оми",44,INK,true)
	label(817,64,"Участок %d из 2" % (leg+1),19,MUTED)
	label(1004,64,"Гребки",19)
	for i in range(3):
		draw_circle(Vector2(1102+i*38,57),11,INK if i<strokes else RULE)
		draw_circle(Vector2(1102+i*38,57),6,PAPER,false,1,true)
	var water := Color("#477e80") if leg==0 else Color("#4c8586")
	panel(Rect2(0,243,1280,381),water)
	draw_texture_rect(BRIDGE if leg==0 else FORT,Rect2(0,112,1280,139),false)
	if leg==1:
		draw_colored_polygon(PackedVector2Array([Vector2(435,251),Vector2(1280,251),Vector2(1280,622),Vector2(607,622)]),Color("#3c7077"))
	for i in range(245):
		var seed_pos := Vector2(fmod(i*193.37,1280),fmod(i*77.21,357)+251)
		var flow := current(seed_pos)
		var tip := seed_pos + flow*(fmod(clock*.16+i*.081,1)-.5)
		if tip.y<250 or tip.y>604: continue
		var length := 4 + i%14
		var tail := tip - flow.normalized()*length
		draw_line(tail,tip,Color(0.82,0.93,0.83,0.26+float(i%3)*.10),1.3,true)
	for j in range(5):
		var pos := Vector2(335+j*162,545-(j%2)*210)
		var direction := current(pos).normalized()
		draw_line(pos-direction*16,pos+direction*14,Color("#b3cdb6"),2,true)
		draw_line(pos+direction*14,pos+direction*7+direction.orthogonal()*4,Color("#b3cdb6"),2,true)
		draw_line(pos+direction*14,pos+direction*7-direction.orthogonal()*4,Color("#b3cdb6"),2,true)
	var goal: Vector2 = TARGETS[leg]
	if leg==1:
		panel(Rect2(goal.x-41,241,16,85),INK)
		for y in range(243,326,7):
			rule(goal.x-41,y,goal.x-26,y,Color("#a78865"),4)
		panel(Rect2(goal.x-42,313,78,11),Color("#be9565"))
	draw_arc(goal,42+sin(clock*2)*2,0,TAU,64,GOLD,2.4,true)
	for sign_x in [-1,1]:
		var pole := goal+Vector2(49*sign_x,0)
		draw_circle(pole,5,PAPER)
		draw_line(pole,pole+Vector2(0,-18),INK,2)
		draw_colored_polygon(PackedVector2Array([pole+Vector2(0,-18),pole+Vector2(12,-15),pole+Vector2(0,-10)]),GOLD)
	var tag := "К устью" if leg==0 else "Причал"
	panel(Rect2(goal.x+65,goal.y-20,91,36),INK)
	label(goal.x+75,goal.y+5,tag,17,PAPER)
	if wake.size()>1:
		draw_polyline(wake,Color(0.90,0.94,0.78,.53),2.6,true)
	var cursor := get_local_mouse_position()
	if screen == Screen.AIM and Rect2(0,112,1280,506).has_point(cursor) and cursor.distance_to(boat)>16:
		var dir := boat.direction_to(cursor)
		var end := boat+dir*70
		draw_dashed_line(boat+dir*22,end,PAPER,2,6,true)
		draw_line(end,end-dir*8+dir.orthogonal()*4,PAPER,2,true)
		draw_line(end,end-dir*8-dir.orthogonal()*4,PAPER,2,true)
	skiff(boat,heading.angle(),stroke_age*6 if screen==Screen.MOVING else 0.0)
	panel(Rect2(0,618,1280,102),PAPER)
	rule(0,618,1280,618,INK,2)
	var hint := "Прицельтесь мышью и щёлкните, чтобы сделать гребок."
	if screen == Screen.MOVING: hint = "Следите за пеной и следом лодки."
	elif leg==1: hint = "В Иртыше сносит вниз. Цельтесь выше причала."
	label(47,658,hint,23)
	label(48,692,"Доберитесь до золотых буйков за три гребка.",17,MUTED)
	label(914,656,"R  Заново       Esc  Пауза",18,MUTED)
	label(914,689,"M  Звук " + ("выкл." if muted else "вкл."),17,MUTED)

func overlay(title: String, detail: String, action: String) -> void:
	panel(Rect2(0,0,1280,720),Color(0.04,0.14,0.16,.65))
	panel(Rect2(37,315,981,267),PAPER)
	panel(Rect2(37,315,7,267),GOLD)
	label(61,392,title,42,INK,true)
	label(62,448,detail,22,MUTED)
	button(MAIN_BUTTON,action,true)

func receipt() -> void:
	page_base()
	label(62,76,"РЕЧНАЯ ПОЧТА    /    КВИТАНЦИЯ",18,MUTED)
	rule(62,99,1220,99)
	label(60,225,"Почта доставлена",44,INK,true)
	label(62,287,"Мешок принят у Омской крепости.",24)
	label(62,359,"Ваш путь от моста до пристани",19,MUTED)
	for k in range(completed_paths.size()):
		var path := PackedVector2Array()
		for p in completed_paths[k]:
			path.append(Vector2(43+k*260,417)+Vector2(p.x*.29,(p.y-420)*.38))
		if path.size()>1:
			draw_polyline(path,MUTED,2.5,true)
			draw_circle(path[0],4,INK)
			draw_circle(path[-1],5,RUST)
	postage_print()
	postal_seal(Vector2(1140,511),58,RUST)
	button(MAIN_BUTTON,"Ещё один рейс",true)

func _draw() -> void:
	match screen:
		Screen.COVER:
			cover_page()
			button(MAIN_BUTTON,"Начать рейс   →",true)
		Screen.DELIVERED: receipt()
		_:
			water_chart()
			match screen:
				Screen.TRANSFER: overlay("Мост пройден","Впереди слияние рек. Держите курс выше пристани.","Войти в Иртыш   →")
				Screen.MISSED: overlay("Попробуем ещё раз","Лодка сошла с маршрута. Учтите снос по стрелкам на воде.","Повторить участок")
				Screen.PAUSE:
					overlay("Рейс на паузе","Можно продолжить с этого места или вернуться к началу участка.","Продолжить")
					button(AGAIN_BUTTON,"К началу")
