@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	var player: AnimationPlayer = scene.get_node("AnimationPlayer")
	for clip in player.get_animation_list():
		if clip in [&"walk", &"chase", &"sit", &"charge"]:
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return scene
