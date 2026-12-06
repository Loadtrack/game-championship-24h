from pathlib import Path
base=Path('game/dispatch')
def edit(file,a,z):
 p=base/file;s=p.read_text();assert s.count(a)==1,(file,a,s.count(a));p.write_text(s.replace(a,z))
edit('editor/editor.gd','func _ready() -> void:', '''var diag_ticks := 0

func _ready() -> void:''')
p=base/'editor/editor.gd'; txt=p.read_text(); proc=next(line for line in txt.splitlines() if line.startswith('func _process('));edit('editor/editor.gd',proc,proc+'\n\tdiag_ticks += 1')
edit('editor/board.gd','func _draw() -> void:', '''var diag_draws := 0

func _draw() -> void:
	diag_draws += 1''')
edit('parking.gd','func _draw() -> void:', '''var diag_draw_us := 0

func _draw() -> void:
	var ticks := Time.get_ticks_usec()
	_paint()
	diag_draw_us += Time.get_ticks_usec() - ticks

func _paint() -> void:''')
edit('first_dispatch.gd','\t_request_portrait()\n\n\nfunc _notification','\t_request_portrait()\n\t_install_frame_probe()\n\n\nfunc _notification')
edit('first_dispatch.gd','func _draw() -> void:', '''func _draw() -> void:
	var ticks := Time.get_ticks_usec()
	_paint()
	diag_draw_us += Time.get_ticks_usec() - ticks

func _paint() -> void:''')
p=base/'first_dispatch.gd'
with p.open('a') as f:f.write('''

# Standalone local PCK diagnostics; not shipped in any RPM.
var diag_draw_us := 0
var diag_prev := 0
var diag_pre := 0
var diag_frame := 0
var diag_rows := PackedStringArray()
var diag_final := 0
var diag_level := false
var diag_rid: RID
var diag_timing := false

func _install_frame_probe() -> void:
	diag_rid = get_viewport().get_viewport_rid()
	diag_timing = RenderingServer.has_method(&"viewport_set_measure_render_time")
	if diag_timing:
		RenderingServer.call(&"viewport_set_measure_render_time", diag_rid, true)
	RenderingServer.frame_pre_draw.connect(_diag_pre_draw)
	RenderingServer.frame_post_draw.connect(_diag_post_draw)

func _diag_pre_draw() -> void:
	diag_pre = Time.get_ticks_usec()

func _diag_post_draw() -> void:
	if diag_rows.size() >= 6000:
		return
	var now := Time.get_ticks_usec()
	if level == 19 and route and visible and not trial_layout:
		var part: String = "parking_exit" if parking.moving_bus >= 0 else ["idle", "arrival", "boarding", "departure"][motion]
		var cpu := -1.0
		var gpu := -1.0
		if diag_timing:
			cpu = RenderingServer.call(&"viewport_get_measured_render_time_cpu", diag_rid)
			gpu = RenderingServer.call(&"viewport_get_measured_render_time_gpu", diag_rid)
		diag_rows.append("%d,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%.4f,%.4f,%d,%d" % [diag_frame, route.moves, part, now - diag_prev, now - diag_pre, diag_draw_us, parking.diag_draw_us, int(is_instance_valid(editor)), int(editor.is_visible_in_tree()) if editor else 0, editor.diag_ticks if editor else 0, editor.board.diag_draws if editor and editor.board else 0, cpu, gpu, int(editor.is_processing()) if editor else 0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
		if route.complete() and diag_final == 0:
			diag_final = now
		if diag_final > 0 and now - diag_final > 1500000:
			var out := FileAccess.open("user://frame-probe.csv", FileAccess.WRITE)
			out.store_string("frame,move,phase,interval_us,render_span_us,dispatch_gd_us,parking_gd_us,editor_exists,editor_visible,editor_ticks_total,editor_draws_total,viewport_cpu_ms,viewport_gpu_ms,editor_processing,draw_calls\\n" + "\\n".join(diag_rows) + "\\n")
			out.close()
			RenderingServer.frame_pre_draw.disconnect(_diag_pre_draw)
			RenderingServer.frame_post_draw.disconnect(_diag_post_draw)
	diag_frame += 1
	diag_prev = now
	diag_draw_us = 0
	parking.diag_draw_us = 0
''')
