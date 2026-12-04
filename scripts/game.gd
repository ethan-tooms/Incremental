extends Node
## Autoload "Game": owns the live Economy and global UI state.

var economy := Economy.new()
## True while a menu (e.g. the upgrade stand) has the mouse.
var ui_open := false


func _process(delta: float) -> void:
	economy.tick(delta)
