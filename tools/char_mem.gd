extends SceneTree
var keep := []
# memory of each figure set's pictures and meshes
func _initialize() -> void:
	await process_frame
	for f in ["res://assets/models/char_sam.glb", "res://chars/sam_a.glb", "res://chars/kit.glb", "res://robson/robson_hero.glb"]:
		var t0 := Time.get_ticks_msec(); var b := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED); var c := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
		var p = load(f); keep.append(p); for i in 6: await process_frame
		print("MEM %s textures %.1f MB buffers %.1f MB load %d ms" % [f, (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) - b) / 1048576.0, (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) - c) / 1048576.0, Time.get_ticks_msec() - t0])
	quit()
