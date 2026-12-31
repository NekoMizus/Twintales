@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	# Godot inserts one-key rest tracks for the other actions. They would
	# continually reset the hinge, ears or smoke during independent playback.
	var player: AnimationPlayer = scene.get_node("AnimationPlayer")
	player.get_animation(&"den_sleep").loop_mode = Animation.LOOP_LINEAR
	for clip in player.get_animation_list():
		var animation := player.get_animation(clip)
		for i in range(animation.get_track_count() - 1, -1, -1):
			if animation.track_get_key_count(i) == 1:
				animation.remove_track(i)
	return scene
