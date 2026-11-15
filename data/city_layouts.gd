class_name CityLayouts
## Where walls, gate, keep and buildings stand in a city, per city size. Metres, relative to the city centre; the gate
## faces west (-x). The city screen draws this as a plan; the siege battle builds its blocks from the same numbers.
## `piece` of a building is the CampaignData.BUILDINGS key it stands for, or "house" (scenery).

const TOWN := {
	walls = [
		Rect2(-40, -32, 80, 2),
		Rect2(-40, 30, 80, 2),
		Rect2(38, -32, 2, 64),
		Rect2(-40, -32, 2, 29),
		Rect2(-40, 3, 2, 29),
	],
	gate = Rect2(-40, -3, 2, 6),
	keep = { rect = Rect2(14, -8, 16, 16), zone = Vector2(8, 0), r = 6.0 },
	buildings = [
		{ piece = "barracks", rect = Rect2(-20, -26, 14, 8) },
		{ piece = "market", rect = Rect2(-20, 16, 12, 8) },
		{ piece = "house", rect = Rect2(0, -24, 6, 5) },
		{ piece = "house", rect = Rect2(0, 18, 6, 5) },
		{ piece = "house", rect = Rect2(20, -26, 6, 5) },
		{ piece = "house", rect = Rect2(20, 20, 6, 5) },
	],
	towers = [Vector2(-39, -9), Vector2(-39, 9), Vector2(39, -31), Vector2(39, 31)], # centres on the wall line, nearest the gate first; each a 6 x 6 m block
	inner = Rect2(-38, -30, 76, 60), # the ground inside the walls: attackers in here mean the defenders charge
	min_arena = Vector2(260, 160),
	defend_at = Vector2(-10, 0),
	attack_at = Vector2(-95, 0),
}

## The layout for a city size (CampaignData.START cities[].size).
const BY_SIZE := { "town": TOWN }
