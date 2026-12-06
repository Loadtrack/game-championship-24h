from pathlib import Path
p=Path('dispatch/first_dispatch.gd')
s=p.read_text()
s=s.replace('var status := "В автобусе 2 кресла"','''var status := "В автобусе 2 кресла"
var clear_override := false
var original_clear := Color.BLACK''')
s=s.replace('func _draw() -> void:\n\tif not is_node_ready()', '''func _configure_clear(color: Color) -> bool:
	# A centered page on wide screens must preserve the outer margins.
	var full_page := is_equal_approx(size.x, get_viewport_rect().size.x)
	if full_page and not clear_override:
		original_clear = RenderingServer.get_default_clear_color()
		clear_override = true
	if full_page:
		if RenderingServer.get_default_clear_color() != color:
			RenderingServer.set_default_clear_color(color)
	elif clear_override:
		RenderingServer.set_default_clear_color(original_clear)
		clear_override = false
	return full_page


func _draw() -> void:
	if not is_node_ready()''')
s=s.replace('''	# The header, banner, queue and bays already paint opaque bands. The
	# viewport clear supplies the outer margin; only the parking area needs this fill.
	draw_rect(Rect2(0, 567, w, size.y - 567), Color("#233f54") if winter else (Color("#362f37") if industrial else ASPHALT))''','''	# Fill the full-width parking background with the viewport clear instead
	# of a second large opaque rectangle. The upper bands cover the clear.
	var asphalt := Color("#233f54") if winter else (Color("#362f37") if industrial else ASPHALT)
	if not _configure_clear(asphalt):
		draw_rect(Rect2(0, 567, w, size.y - 567), asphalt)''')
s=s.replace('func _exit_tree() -> void:\n\tfor job', 'func _exit_tree() -> void:\n\tif clear_override:\n\t\tRenderingServer.set_default_clear_color(original_clear)\n\tfor job')
p.write_text(s)
