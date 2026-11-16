class_name CityLayouts
## Where walls, gate, keep and buildings stand in a city, per city size. Metres, relative to the city centre; the gate
## faces west (-x). The city screen draws this as a plan; the siege battle builds its blocks from the same numbers.
## `piece` of a building is the CampaignData.BUILDINGS key it stands for, or "house" (scenery).

## Thickness of every wall, the gate and the wall-top, metres. A wall's outer face is where it was; it grows inwards.
const WALL_T := 4.0

const VILLAGE := {
	walls = [
		Rect2(-26, -22, 52, WALL_T),
		Rect2(-26, 18, 52, WALL_T),
		Rect2(22, -18, WALL_T, 36),
		Rect2(-26, -18, WALL_T, 15),
		Rect2(-26, 3, WALL_T, 15),
	],
	gate = Rect2(-26, -3, WALL_T, 6),
	keep = { rect = Rect2(8, -6, 12, 12), zone = Vector2(3, 0), r = 5.0 },
	buildings = [
		{ piece = "barracks", rect = Rect2(-14, -16, 10, 6) },
		{ piece = "market", rect = Rect2(-14, 10, 10, 6) },
		{ piece = "house", rect = Rect2(0, -16, 6, 4) },
		{ piece = "house", rect = Rect2(0, 12, 6, 4) },
	],
	towers = [Vector2(-25, -9), Vector2(-25, 9)], # on the wall either side of the gate
	inner = Rect2(-22, -18, 44, 36),
	min_arena = Vector2(200, 120),
	defend_at = Vector2(-12, 0),
	attack_at = Vector2(-80, 0),
}

const TOWN := {
	walls = [
		Rect2(-40, -32, 80, WALL_T),
		Rect2(-40, 28, 80, WALL_T),
		Rect2(36, -28, WALL_T, 56),
		Rect2(-40, -28, WALL_T, 25),
		Rect2(-40, 3, WALL_T, 25),
	],
	gate = Rect2(-40, -3, WALL_T, 6),
	keep = { rect = Rect2(14, -8, 16, 16), zone = Vector2(8, 0), r = 6.0 },
	buildings = [
		{ piece = "barracks", rect = Rect2(-20, -26, 14, 8) },
		{ piece = "market", rect = Rect2(-20, 16, 12, 8) },
		{ piece = "house", rect = Rect2(0, -24, 6, 5) },
		{ piece = "house", rect = Rect2(0, 18, 6, 5) },
		{ piece = "house", rect = Rect2(20, -26, 6, 5) },
		{ piece = "house", rect = Rect2(20, 20, 6, 5) },
	],
	towers = [Vector2(-39, -9), Vector2(-39, 9), Vector2(39, -31), Vector2(39, 31)], # odd centres so the 6 x 6 m block stays on the 2 m grid: its inner face lines up with the wall's, it juts 2 m out; nearest the gate first
	inner = Rect2(-36, -28, 72, 56), # the ground inside the walls: attackers in here mean the defenders charge
	min_arena = Vector2(260, 160),
	defend_at = Vector2(-10, 0),
	attack_at = Vector2(-95, 0),
}

const CITY := {
	walls = [
		Rect2(-62, -48, 124, WALL_T),
		Rect2(-62, 44, 124, WALL_T),
		Rect2(58, -44, WALL_T, 88),
		Rect2(-62, -44, WALL_T, 41),
		Rect2(-62, 3, WALL_T, 41),
	],
	gate = Rect2(-62, -3, WALL_T, 6),
	keep = { rect = Rect2(30, -10, 20, 20), zone = Vector2(22, 0), r = 8.0 },
	buildings = [
		{ piece = "barracks", rect = Rect2(-44, -38, 16, 10) },
		{ piece = "market", rect = Rect2(-44, 28, 14, 10) },
		{ piece = "house", rect = Rect2(-8, -38, 6, 6) },
		{ piece = "house", rect = Rect2(8, -38, 6, 6) },
		{ piece = "house", rect = Rect2(24, -38, 6, 6) },
		{ piece = "house", rect = Rect2(40, -38, 6, 6) },
		{ piece = "house", rect = Rect2(-8, 32, 6, 6) },
		{ piece = "house", rect = Rect2(8, 32, 6, 6) },
		{ piece = "house", rect = Rect2(24, 32, 6, 6) },
		{ piece = "house", rect = Rect2(40, 32, 6, 6) },
	],
	towers = [
		Vector2(-61, -9),
		Vector2(-61, 9), # either side of the gate
		Vector2(-61, -47),
		Vector2(-61, 47), # the west corners
		Vector2(61, -47),
		Vector2(61, 47), # the east corners
	],
	inner = Rect2(-58, -44, 116, 88),
	min_arena = Vector2(300, 200),
	defend_at = Vector2(-30, 0),
	attack_at = Vector2(-117, 0),
}

## The layout for a city size (CampaignData.START cities[].size).
const BY_SIZE := { "village": VILLAGE, "town": TOWN, "city": CITY }
