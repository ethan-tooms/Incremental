extends Interactable
## Press E nearby to open the upgrade menu.

signal opened


func get_prompt() -> String:
	return "[E]  Upgrades"


func interact() -> void:
	opened.emit()
