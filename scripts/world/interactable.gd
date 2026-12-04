class_name Interactable
extends Node3D
## Something the player can use with E when standing within `radius`.
## Subclasses override get_prompt() and interact().

@export var radius := 2.6


func _ready() -> void:
	add_to_group("interactables")


func get_prompt() -> String:
	return ""


func interact() -> void:
	pass
