extends Interactable
## Press E nearby to open the skill tree (Tab also opens it anywhere).

signal opened


func get_prompt() -> String:
	return "[E]  Skill tree  (or Tab anywhere)"


func interact() -> void:
	opened.emit()
