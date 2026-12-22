class_name Fog
extends RefCounted
## Fog of war helpers (phase D Task 4): the cells one viewer sees and the union of a faction's viewers' sight. Pure and
## deterministic; the rules that use it live in Campaign.


## The sight radius of a viewer standing on `cell`: `base` (CampaignData.SIGHT.army or .town) widened by the ground
## there (CampaignData.MAP_TERRAIN[..].sight; hills add, forest takes away) and its weather (GameData.WEATHER sight). Never below 0.
static func radius(grid: MapGrid, cell: Vector2i, base: float) -> float:
	var bonus := 0.0
	if grid.inside(cell):
		bonus = float(CampaignData.MAP_TERRAIN[grid.ground_at(cell)].get("sight", 0))
		bonus += float(GameData.weather(grid.weather_at(cell)).sight) # the weather there (fog takes a cell)
	return maxf(0.0, base + bonus)


## The cells within the viewer's sight of `cell` (Euclidean, clipped to the grid), in row order.
static func circle(grid: MapGrid, cell: Vector2i, base: float) -> Array[Vector2i]:
	return grid.circle(cell, radius(grid, cell, base))


## One byte per grid cell, 1 where a viewer sees it: the union of the sight circles of the armies (SIGHT.army plus the
## army's own `bonus`, a champion's `sight`) and the town cells (SIGHT.town).
static func sight(grid: MapGrid, armies: Array[Dictionary], town_cells: Array[Vector2i]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(grid.size.x * grid.size.y)
	for a: Dictionary in armies:
		for c: Vector2i in circle(grid, a.cell, CampaignData.SIGHT.army + float(a.get("bonus", 0.0))):
			out[grid.idx(c)] = 1
	for cell: Vector2i in town_cells:
		for c: Vector2i in circle(grid, cell, CampaignData.SIGHT.town):
			out[grid.idx(c)] = 1
	return out
