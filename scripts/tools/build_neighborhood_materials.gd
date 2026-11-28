extends SceneTree

# Original deterministic micro-surfaces, baked offline. No procedural runtime work.
const OUTPUT := "res://assets/textures/neighborhood"

func _initialize() -> void:
	var kinds: Array[String] = ["stucco", "limestone", "timber", "pavers"]
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			var selected := argument.trim_prefix("--only=")
			if selected not in kinds:
				push_error("Unknown surface: " + selected)
				quit(1)
				return
			kinds = [selected]
	for kind in kinds:
		_build(kind)
	quit()

func _build(kind: String) -> void:
	var size := 512
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var height := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 2012
	noise.frequency = 0.055
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	for y in size:
		for x in size:
			# Periodic coordinates keep each generated material continuous at tile edges.
			var ax := TAU * x / float(size)
			var ay := TAU * y / float(size)
			var n := noise.get_noise_3d(cos(ax) * 60 + cos(ay) * 30, sin(ax) * 60, sin(ay) * 30)
			var fine := noise.get_noise_3d(cos(ax) * 330 + cos(ay) * 170, sin(ax) * 330, sin(ay) * 170)
			var value := 0.91 + n * 0.08 + fine * 0.05
			var relief := 0.5 + fine * 0.10
			var tint := Color.WHITE
			if kind == "limestone":
				var stagger := 64 if y / 64 % 2 else 0
				var joint := y % 64 < 2 or (x + stagger) % 128 < 2
				value = (0.68 if joint else 0.91 + n * 0.08 + fine * 0.035)
				relief = 0.43 if joint else 0.51 + fine * 0.015
			elif kind == "timber":
				var grain := sin(ax * 20 + n * 3 + sin(ay) * 0.5)
				value = 0.78 + grain * 0.10 + fine * 0.025
				relief = 0.5 + grain * 0.014
			elif kind == "pavers":
				var brick_height := 64
				var row := y / brick_height
				var stagger := 64 if row % 2 else 0
				var dx := mini((x + stagger) % 128, 127 - (x + stagger) % 128)
				var dy := mini(y % brick_height, brick_height - 1 - y % brick_height)
				var bevel := smoothstep(1, 5, minf(dx, dy))
				var individual := sin(floorf((x + stagger) / 128.0) * 43 + row * 17) * 0.065
				value = lerpf(0.53, 0.84 + individual + fine * 0.06 + n * 0.035, bevel)
				relief = lerpf(0.39, 0.54 + fine * 0.04, bevel)
				tint = Color(1.0, 0.98, 0.93)
			image.set_pixel(x, y, Color(value, value, value) * tint)
			height.set_pixel(x, y, Color(relief, relief, relief))
	# Encode a normal map from the original procedural height field.
	image.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(image), OUTPUT.path_join(kind + "-albedo.res"))
	if kind == "limestone" or kind == "timber":
		height.bump_map_to_normal_map(0.6)
		height.generate_mipmaps()
		ResourceSaver.save(ImageTexture.create_from_image(height), OUTPUT.path_join(kind + "-normal.res"))
	print("Baked original surface: " + kind)
