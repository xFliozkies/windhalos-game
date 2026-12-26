extends "res://remembrance/quest.gd".Part
# The Kingdom Remembered, stage 10. Not built yet.
signal entered  # one has just come in
signal left_  # one has just gone out into the present


func _init() -> void:
	space = 3


func enter() -> void:  # brings the own player to kingdom_entry, by a fade to light. Asks the rules nothing: who calls it has done so
	pass


func back() -> void:  # brings the own player out again: beside the stone of the oasis for who came from there, else before the kingdom gate in the trial
	pass
