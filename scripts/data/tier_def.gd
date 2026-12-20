class_name TierDef
extends Resource
## One containment tier: the delivery the defense needs, and what meeting it unlocks.

@export var tier := 1
## Item id -> count that has to be launched.
@export var requirements: Dictionary = {}
## How much the black hole shrinks when this delivery launches (fraction of its size).
@export var shrink := 0.12
@export_multiline var unlock_text := ""
