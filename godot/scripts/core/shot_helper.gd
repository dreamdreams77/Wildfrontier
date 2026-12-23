extends Node
# Autoload "ShotHelper": when the game is launched with `-- --shot`, wait a moment, save a PNG and quit.
# Env: SHOT_OUT (path), SHOT_WAIT (seconds). Extra user args: --frames N (extra frames of settling).
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--shot"):
		return
	var wait := float(OS.get_environment("SHOT_WAIT")) if OS.get_environment("SHOT_WAIT") != "" else 3.0
	var out := OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/shot.png"
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("SHOT saved ", out, " ", img.get_size())
	get_tree().quit()
