extends Node
## "Restart now" in the whole game, started as a player's is (no --script: with one the game is never ended by force, and the
## fault of 1 January, closed and not started again, cannot be seen). Run by tools/restart_test.ps1.
##   godot --headless --audio-driver Dummy --path . res://tools/restart_test.tscn [-- --stuck]
## --stuck: closing hangs, so the guard in main.gd ends the game after 3 s and must start it again too.
const MARK := "user://restart_test.txt"


class Stuck extends Node:
	func _exit_tree() -> void:
		OS.delay_msec(8000)


func _ready() -> void:
	var f := FileAccess.open(MARK, FileAccess.READ_WRITE if FileAccess.file_exists(MARK) else FileAccess.WRITE)
	f.seek_end()
	f.store_line("start %d args %s" % [OS.get_process_id(), " ".join(OS.get_cmdline_user_args())])
	f.close()
	if FileAccess.get_file_as_string(MARK).count("start ") > 1:      # come back
		get_tree().quit.call_deferred()
		return
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(g)
	if "--stuck" in OS.get_cmdline_user_args(): g.add_child(Stuck.new())
	for i in 120: await get_tree().process_frame
	print("may force ", g._may_force())
	g.find_child("UpdateUI", true, false).restart()
