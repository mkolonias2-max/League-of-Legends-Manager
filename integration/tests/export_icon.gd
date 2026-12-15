extends SceneTree
# Rasterise the game's existing SVG for Android's launcher.
func _initialize():
	var image=Image.new()
	var args=OS.get_cmdline_user_args()
	if args.size()!=1 or image.load_svg_from_string(FileAccess.get_file_as_string("res://ui/icon.svg"))!=OK:
		quit(1)
		return
	quit(0 if image.save_png(args[0])==OK else 1)
