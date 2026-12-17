extends Resource
class_name WFC_Tile

@export var all_sides_same : bool = false

@export var tile_id : int
@export var weight : float = 1.0
@export var connects_to_north : Array[int]
@export var connects_to_east : Array[int]
@export var connects_to_south : Array[int]
@export var connects_to_west : Array[int]
