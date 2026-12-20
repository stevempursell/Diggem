class_name AssemblyDef
extends Resource
## What an assembler builds from several kinds of input.

@export var id: StringName
@export var inputs: Dictionary = {}   # item id -> count
@export var output_id: StringName
@export var output_count := 1
@export var seconds := 6.0
