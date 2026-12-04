extends Node2D

const INK := Color("#163f43")
const PAPER := Color("#f5ecd7")
const MUTED := Color("#416263")
const RULE := Color("#cec6ae")
const RUST := Color("#a7432d")
const GOLD := Color("#efb764")
const SERIF := preload("res://art/DejaVuSerif-Bold.ttf")
const COVER := preload("res://art/postal_print.png")
const BRIDGE := preload("res://art/bridge_bank.png")
const FORT := preload("res://art/fort_bank.png")

func label(x: float, y: float, content: String, size: int, color: Color = INK, serif: bool = false) -> void:
	var font: Font = SERIF if serif else ThemeDB.fallback_font
	draw_string(font, Vector2(x,y), content, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func rule(x: float, y: float, end_x: float, end_y: float, color: Color = RULE, weight: float = 1.0) -> void:
	draw_line(Vector2(x,y), Vector2(end_x,end_y), color, weight, true)

func panel(rect: Rect2, color: Color) -> void:
	draw_rect(rect,color)

func button(rect: Rect2, caption: String, accent: bool = false) -> void:
	var hovered := rect.has_point(get_local_mouse_position())
	panel(rect, RUST.lightened(.1) if hovered and accent else (RUST if accent else (MUTED if hovered else INK)))
	var tw := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	label(rect.get_center().x-tw/2,rect.get_center().y+8,caption,22,PAPER)

func page_base() -> void:
	panel(Rect2(0,0,1280,720),PAPER)
	for i in range(-1,43):
		var x := i*32.0
		draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+13,0),Vector2(x+5,7),Vector2(x-8,7)]),RUST if i%2==0 else MUTED)

func postal_seal(at: Vector2, radius: float, color: Color) -> void:
	draw_arc(at, radius, 0, TAU, 96, color, 3,true)
	draw_arc(at, radius-6, 0, TAU, 96, color, 1,true)
	rule(at.x-radius+12,at.y-6,at.x+radius-12,at.y-6,color)
	rule(at.x-radius+12,at.y+16,at.x+radius-12,at.y+16,color)
	label(at.x-29,at.y+11,"ОМСК",18,color,true)
	for j in range(3):
		rule(at.x-12+j*10,at.y-15,at.x-8+j*10,at.y-19,color,2)
	draw_circle(at+Vector2(0,25),2,color)

func postage_print() -> void:
	var stamp := Rect2(627,148,597,420)
	panel(Rect2(632,154,597,420),RULE)
	panel(stamp,Color("#fff6e2"))
	for x in range(635,1225,16):
		draw_circle(Vector2(x,148),4,PAPER)
		draw_circle(Vector2(x,568),4,PAPER)
	for y in range(156,568,16):
		draw_circle(Vector2(627,y),4,PAPER)
		draw_circle(Vector2(1224,y),4,PAPER)
	draw_texture_rect(COVER,Rect2(645,166,561,347),false)
	label(648,544,"ОМЬ   /   ИРТЫШ",16,MUTED)
	label(1050,545,"Речная почта",17,INK,true)

func cover_page() -> void:
	page_base()
	label(61,74,"ОМСК    /    РЕЧНАЯ ПОЧТА",18,MUTED)
	rule(60,93,1221,93)
	label(57,251,"Два",92,INK,true)
	label(53,344,"течения",92,INK,true)
	label(62,412,"Последний почтовый рейс от Юбилейного",22)
	label(62,445,"моста до пристани у Омской крепости.",22)
	postage_print()
	rule(60,629,1221,629)
	label(61,668,"ПОЧТОВЫЙ МАРШРУТ",15,MUTED)
	label(294,668,"Юбилейный мост",18)
	rule(475,660,552,660,MUTED)
	draw_circle(Vector2(475,660),3,MUTED)
	draw_circle(Vector2(552,660),3,MUTED)
	label(575,668,"Омская крепость",18)

func skiff(at: Vector2, angle: float, phase: float) -> void:
	draw_set_transform(at, angle)
	draw_colored_polygon(PackedVector2Array([Vector2(-23,0),Vector2(-16,-11),Vector2(6,-11),Vector2(28,0),Vector2(7,11),Vector2(-16,11)]),INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-18,0),Vector2(-13,-7),Vector2(6,-7),Vector2(21,0),Vector2(5,7),Vector2(-13,7)]),Color("#bd8958"))
	panel(Rect2(-13,-5,9,10),PAPER)
	rule(-13,-5,-9,0,RUST)
	rule(-9,0,-4,-5,RUST)
	var offset := 6.0*sin(phase)
	rule(-10+offset,-20,8-offset,18,PAPER,2)
	rule(6-offset,15,12-offset,22,GOLD,4)
	draw_circle(Vector2(2,0),5,INK)
	draw_set_transform(Vector2.ZERO,0)
