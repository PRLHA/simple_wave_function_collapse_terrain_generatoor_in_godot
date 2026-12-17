extends Node2D

@export var mapSize : Vector2i
@export var tiles : Array[WFC_Tile]
@export var grid : TileMapLayer
@export var entropy_grid : TileMapLayer

var tile_dictionary : Dictionary[int, WFC_Tile]

var algorithm_running = false
var next_step = false
@onready var step_delay = $StepDelay
@onready var delayText = $Control/DelayText

class Cell:
	var coordinates: Vector2i
	var isCollapesed: bool
	var type: int #type -1 == cell unassigned
	var possibs: Array
	var entropy: float
	var isFixed: bool
	
	func _init(_coordinates: Vector2i, possibilities: int) -> void:
		coordinates = _coordinates
		isCollapesed = false
		type = -1
		possibs = range(possibilities)
		entropy = -1
		isFixed = false

func collapse_cell(cell : Cell):
	cell.isCollapesed = true
	#type = possibs
	
	var sum_of_weight = 0;
	if cell.possibs.is_empty():
		print("heuristics error")
		algorithm_running = false
	for possib in cell.possibs:
		sum_of_weight += tile_dictionary[possib].weight
	
	var cumulative_weight = 0.0
	var rnd = randf_range(0, sum_of_weight)
	for possib in cell.possibs:
		cumulative_weight += tile_dictionary[possib].weight
		if rnd < cumulative_weight:
			cell.type = possib
			break
	cell.possibs = []
	cell.possibs.append(cell.type)
	propagator(cell.coordinates, cell)

var map = []

func  _ready() -> void:
	for tile in tiles:
		tile_dictionary[tile.tile_id] = tile
	for x in range(mapSize.x):
		map.append([])
		for y in range(mapSize.y):
			map[x].append(Cell.new(Vector2i(x, y), tiles.size()))
	resetMap()

func _process(delta: float) -> void:
	if algorithm_running:
		if next_step:
			next_step = false
			step_delay.start()
			var lowest_entropy = []
			var lowest_entropy_value = INF
			for row in map:
				for cell in row:
					if cell.isCollapesed:
						continue
					if cell.entropy < lowest_entropy_value:
						lowest_entropy_value = cell.entropy
						lowest_entropy = []
						lowest_entropy.append(cell)
					elif cell.entropy == lowest_entropy_value:
						lowest_entropy.append(cell)
			if lowest_entropy.is_empty():
				algorithm_running = false
			else:
				var cell_to_collapse = lowest_entropy.pick_random()
				collapse_cell(cell_to_collapse)
				#print("collapsed cell")
	updateDisplay()

func resetMap ():
	for row in map:
		for cell in row:
			if cell.isFixed:
				continue
			else:
				cell.isCollapesed = false
				cell.type = -1
				cell.possibs = range(tiles.size())
				cell.entropy = -1
	updateAllBanEntropy()

func updateDisplay ():
	for row in map:
		for cell in row:
			if cell.isCollapesed:
				grid.set_cell(cell.coordinates, 0 , Vector2i(cell.type, 0))
				entropy_grid.erase_cell(cell.coordinates)
			else:
				entropy_grid.set_cell(cell.coordinates, 0 , Vector2i(cell.possibs.size(), 0))
				grid.erase_cell(cell.coordinates)

func updateCellBanEntropy (cell : Cell):
	var sumOfWeights = 0
	var sumOfWeightLogWeights = 0
	
	for tile_id in cell.possibs:
		var weight = tile_dictionary[tile_id].weight
		sumOfWeights += weight
		sumOfWeightLogWeights += weight * (log(weight)  / log(10))
	if sumOfWeights == 0:
		#print("zero entropy")
		return
	var entropy = (log(sumOfWeights) / log(10)) - (sumOfWeightLogWeights / sumOfWeights)
	cell.entropy = entropy


func updateAllBanEntropy ():
	for row in map:
		for cell in row:
			updateCellBanEntropy(cell)


func propagator (coordinates : Vector2i, _cell : Cell):
	if coordinates.x < 0 or coordinates.y < 0:
		return
	if coordinates.x > mapSize.x or coordinates.y > mapSize.y:
		return
	
	var queue = []
	var visited = {} #.has .erase [additem]
	
	queue.append(map[coordinates.x][coordinates.y])
	var _neibhours = getNeibhourCells(map[coordinates.x][coordinates.y])
	for neibhour in _neibhours:
		queue.append(neibhour)
	
	while not queue.is_empty():
		var current_layer = []
		
		while not queue.is_empty():
			var processed_cell = queue.pop_front()
			if not visited.has(processed_cell):
				visited[processed_cell] = null
				current_layer.append(processed_cell)
		
		for cell in current_layer:
			var altered = updateCellPossibilities(cell)
			if altered:
				var neibhours = getNeibhourCells(cell)
				for neibhour in neibhours:
					if not visited.has(neibhour):
						queue.append(neibhour)
						
	


func constraint():
	pass

var iterator = 0

func updateCellPossibilities(cell : Cell) -> bool:
	iterator += 1
	if cell.isCollapesed:
		return false
	var old_possibs = cell.possibs.duplicate()
	var neighbours = getNeibhourCells(cell)
	var altered = false
	
	#for neibhour in neibhours:
		#for n_pos in neibhour.possibs:
			#for own_pos in old_possibs:
				#if tile_dictionary[n_pos].connects_to_north.has(own_pos):
					#continue
				#cell.possibs.erase(own_pos)
				#print(str(iterator) + "pos erased" + str(own_pos))
				#altered = true
	for own_pos in old_possibs:
		var valid = false
		for neighbour in neighbours:
			valid = false
			var connection_rules = tile_dictionary[own_pos].connects_to_north
			for n_pos in neighbour.possibs:
				if connection_rules.has(n_pos):
					valid = true
				
			if not valid:
				break

		if not valid:
			cell.possibs.erase(own_pos)
			print(str(iterator) + " pos erased: " + str(own_pos))
			altered = true

	if altered:
		updateCellBanEntropy(cell)
	return altered

func getNeibhourCells(cell : Cell):
	var neibhours = []
	var coordinates = cell.coordinates
	var x = coordinates.x
	var y = coordinates.y
	var neibhour_coordinates = [Vector2i(x-1, y), Vector2i(x, y-1), Vector2i(x+1, y), Vector2i(x, y+1)]
	while not neibhour_coordinates.is_empty():
		var curCoords = neibhour_coordinates.pop_front()
		var curX = curCoords.x
		var curY = curCoords.y
		if curX < 0 or curY < 0:
			continue
		if curX >= mapSize.x or curY >= mapSize.y:
			continue
		neibhours.append(map[curX][curY])
	return neibhours


func _on_delay_text_text_set() -> void:
	step_delay.wait_time = float(delayText.text)


func _on_button_pressed() -> void:
	resetMap()
	algorithm_running = true
	next_step = true


func _on_step_delay_timeout() -> void:
	next_step = true
