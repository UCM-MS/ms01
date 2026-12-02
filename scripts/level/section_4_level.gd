extends TutorialLevel

var _won := false


func _ready() -> void:
	super._ready()
	# Zastávky pred kontrolným bodom už hráč prešiel.
	if _stop >= 0:
		for stop: Dictionary in _stops.slice(0, _stop + 1):
			_defeated += _count(stop)
		_update_objective()


func save_checkpoint() -> void:
	if not _won:
		super.save_checkpoint()


func _finish(won: bool) -> void:
	if _finished:
		return
	_won = won
	if won:
		_checkpoint = -1
	super._finish(won)
	if not won and (_checkpoint >= 0 or _boss != null):
		hud.get_node("%RetryButton").text = "Od kontrolného bodu"
