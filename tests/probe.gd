extends Node
## Adds the game's parts one at a time and says how long each takes to show. For finding what
## a device cannot draw, or draws slowly. It draws off screen and saves the pictures, so it
## also works where showing them fails, as on an emulator without a GPU.
##   tools/shot.sh res://tests/probe.tscn -- --out=/dir

var out := "user:/"
var _t0 := 0

func say(what: String) -> void:
	print("PROBE %6.1fs  %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, what])

func frame() -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false, 0.03)     # false: do not touch the screen

## Draw a few frames, then keep the picture.
func step(nm: String) -> void:
	say(nm + " added")
	await frame()
	say(nm + " first frame")
	var t := Time.get_ticks_msec()
	for i in 3:
		await frame()
	say(nm + " %d ms a frame" % ((Time.get_ticks_msec() - t) / 3))
	var im := get_viewport().get_texture().get_image()
	im.save_png("%s/probe_%s.png" % [out, nm])
	say(nm + " saved, %dx%d" % [im.get_width(), im.get_height()])

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	_t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	Sfx.mute = true
	Device.apply(get_window())
	Save.new_game()
	say("%s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])
	var layer := CanvasLayer.new()
	add_child(layer)
	var b := Hud.button("灰冠纪", 300)
	b.theme = Hud.make_theme()
	b.position = Vector2(40, 40)
	layer.add_child(b)
	await step("1_interface")
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.4, 4), Vector3(0, 0.8, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.position.x = -1.2
	add_child(box)
	await step("2_box")
	sun.shadow_enabled = true
	await step("3_shadow")
	var fig := Chibi.create(Looks.build("squire", 0, "", "player", DB.heroes["rayne"]["look"], "sword"))
	add_child(fig)
	await step("4_figure")
	fig.queue_free()
	box.queue_free()
	sun.queue_free()
	cam.queue_free()
	var f := Field.new()
	f.setup(DB.stages[0]["map"])
	var board := Board.new()
	add_child(board)
	board.build(f, "day")
	var tc := TacCam.new()
	add_child(tc)
	tc.look(board.center(), 20.0, true)
	await step("5_board")
	board.queue_free()
	tc.queue_free()
	var title := Title.new()
	add_child(title)
	await step("6_title")
	title.queue_free()
	layer.queue_free()
	var b2 := Battle.new()
	b2.no_story = true
	add_child(b2)
	b2.start(DB.stages[0])
	while b2.state != "idle":
		await get_tree().process_frame
	b2._select(b2.f.team("player")[0])
	await get_tree().create_timer(0.6).timeout
	await step("7_battle")
	say("DONE")
	get_tree().quit()
