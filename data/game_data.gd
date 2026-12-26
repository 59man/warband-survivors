class_name GameData
## All balance numbers, in metres and seconds (legacy pixel values / 20). Change stats only here.
## cls: hero / structure / a CLASSES key. charge = first-hit multiplier after a run of CHARGE_RUN metres.
## cost = hire price, recruit = the building and level that hire it ({ building, level }; none = not hired), upkeep = gold a turn per 10 troops of the type (about 0.4 % of a troop's hire price a turn; every troop has it, the hero and the structures none; Campaign.upkeep), food = how much of a troop it counts for the support (default 1; Campaign.feed), bones = bones a man the troop costs a faction whose economy runs on bones (the Dead's troops: their `cost` is small then; Campaign.bone_price), up = promotion price per troop (the same for every choice), next = the units it promotes to, a list: one Promote plate per choice (phase 7 Ruling 7; the target's `tier` decides the barracks level it needs, Campaign.promote), icon = its ink picture, "<base>_<detail>" (UnitIcons.BASES: a promotion shares the base of the troop it comes from, every troop has its own detail).
## armour = 0 to 3, pierce = 0 to 3 (default 0 both; GameData.armour_factor, ARMOUR_STEP): the troop's own, the smithy adds to it
## (CampaignData.BUILDINGS.smithy.armour, added in battle to every troop and the Captain of its faction).
## sub = the troop's job inside its class (levy, spear, bow, horse, heavy ...), tier = 1 hired, 2 and 3 by promotion (phase 7 Rulings 5 and 6; rule code asks the trait fields below, never `sub`).
## Traits (phase 7 Ruling 5, all optional): brace = braced against a charge into its front also while walking (others only in a standing square or ring; Combat.charge_applies);
## shield = arrows into its front do SHIELD_RANGED_IN of their damage (Combat.hit_multiplier); vs = { class: multiplier } extra damage against that class, on top of the class counters; arc (below) = shoots over a wall.
## Siege (phase 7 Rulings 12 and 13): engine = hits only structures (a gate; one that shoots, the Mangonel, the foe's towers first), not fighting (a side with only engines left is beaten and loses them), no morale, stays at the keep in a garrison, counts 0 in the field odds;
## ranged_in = arrow damage it takes (an engine's roof); gate_mult = its damage on a structure is this many times its blow on a man; ladder_work = how many men it counts for the campaign's ladder points; breaks_walls = an army with one may assault a walled city at once.
## summoned = called onto the field by a summon spell (SPELLS kind "summon"), never hired: no army, no loss, vanishes when only summoned troops (and engines) of its side are left. martyr = an ember_mend heal takes its share (SPELLS sacrifice) from the nearest one.
## cleave = a melee blow also hits up to this many foes in all (the target first, then the nearest others in reach in front of the troop; BattleSim._hit). A cav troop with a reach of RANGED_REACH or more is a mounted shooter: it shoots as a shooter and rides as cavalry.
## undead = immune to fear (phase 8 Part 2, design Ruling 5; fear_immune); fear = the morale a second its band takes from each living foe band within FEAR_RADIUS of one of its men; raise = { radius, max }: men of either side that die within radius of one of its band's men rise as its side's raise_key troop (RAISE_DELAY, RAISE_CHANCE, at most max a battle a band).
## spell = a SPELLS key: the troop is a mage (cls "mage"; the Beasts' Horn-Caller is infantry with a horn) that casts it every attack_time instead of shooting (BattleSim._cast); its dmg is the spell's power (damage, or health for a heal), melee_dmg its dagger inside min_reach. batch = troops hired at once (default CampaignData.RECRUIT_BATCH).
## missile = a MISSILES key: what the troop shoots, drawn flying from the shooter to the target (view/missiles.gd; every rng troop, the centaurs, the shooting engines and the tower have one; mages, heroes and rams none).
## ammo = a shooter's shots in a battle (absent = no limit; a siege's defenders have none); at 0 its reach is min_reach and it fights as a melee man (audit PLAY-07).
## kite = a mounted shooter rides away from a foe closer than this x its reach while its band has Charge (BattleSim._update).
## Hero types (cls "hero", phase D Part 2): a faction's `heroes` list names them, the first its `hero`. Each adds `start`
## (an effect, the type's own strength: the same kinds the skills and items use, `Heroes.effect`) and `skill_weights`
## (skill key -> weight, what a level-up offers). `model` is the model it is drawn with until its own exists (Task 6);
## without one the model is the key itself (GameData.model_of). The hero block "hero" is the Humans' Captain.

const UNITS := {
	"hero": {
		attack_clip = "cleave",
		name = "Captain",
		icon = "crown",
		faction = "humans",
		cls = "hero",
		abilities = ["war_cry"],
		start = { hero_dmg = 0.15 },
		skill_weights = { blade_master = 3, iron_swing = 3, hardened = 2, banner_of_war = 2, forced_march = 1, hard_to_kill = 1 },
		hp = 700.0,
		dmg = 22.0,
		reach = 6.5,
		attack_time = 0.4,
		speed = 9.5,
		radius = 0.65,
	},
	"marshal": {
		name = "Marshal",
		icon = "helm",
		faction = "humans",
		cls = "hero",
		abilities = ["hold_the_line"],
		start = { army_morale = 0.15 },
		skill_weights = { shield_drill = 3, iron_resolve = 2, banner_of_war = 3, hardened = 2, field_rations = 2, hard_to_kill = 1 },
		hp = 780.0,
		dmg = 20.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 9.0,
		radius = 0.65,
	},
	"ranger": {
		name = "Ranger",
		icon = "eye",
		faction = "humans",
		cls = "hero",
		abilities = [],
		start = { sight = 2, points = 2 },
		skill_weights = { forced_march = 3, scout_eyes = 3, plunderer = 2, field_rations = 2, swift_march = 2, hard_to_kill = 1 },
		hp = 600.0,
		dmg = 18.0,
		reach = 6.0,
		attack_time = 0.42,
		speed = 10.5,
		radius = 0.6,
	},
	"castellan": {
		blow = "club",
		name = "Castellan",
		icon = "town",
		faction = "humans",
		cls = "hero",
		abilities = ["man_the_walls"],
		start = { army_armour = 1 },
		skill_weights = { shield_drill = 3, iron_resolve = 3, hardened = 2, field_rations = 2, banner_of_war = 1, hard_to_kill = 1 },
		hp = 800.0,
		dmg = 20.0,
		reach = 6.0,
		attack_time = 0.48,
		speed = 8.8,
		radius = 0.66,
	},
	"cairn_lord": {
		attack_clip = "cleave",
		name = "Cairn Lord",
		icon = "skull",
		faction = "dead",
		cls = "hero",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead hero's aura: morale a second off each foe band near him
		raise = { radius = 15.0, max = 30 }, # the fallen near him rise as his side's raise_key
		abilities = ["war_horn"],
		start = { hero_hp = 0.2 },
		skill_weights = { grave_pact = 3, horn_blast = 2, hardened = 2, iron_swing = 2, banner_of_war = 1, hard_to_kill = 1 },
		hp = 820.0,
		dmg = 24.0,
		reach = 6.5,
		attack_time = 0.5,
		speed = 8.5,
		radius = 0.7,
	},
	"pale_herald": {
		blow = "club",
		name = "Pale Herald",
		icon = "lantern",
		faction = "dead",
		cls = "hero",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead hero's aura: morale a second off each foe band near him
		raise = { radius = 15.0, max = 30 }, # the fallen near him rise as his side's raise_key
		abilities = [],
		start = { army_speed = 0.1 },
		skill_weights = { swift_march = 3, horn_blast = 2, banner_of_war = 2, plunderer = 2, hard_to_kill = 1 },
		hp = 640.0,
		dmg = 19.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 9.5,
		radius = 0.65,
	},
	"grave_warden": {
		blow = "axe",
		name = "Grave Warden",
		icon = "sword",
		faction = "dead",
		cls = "hero",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead hero's aura: morale a second off each foe band near him
		raise = { radius = 15.0, max = 30 }, # the fallen near him rise as his side's raise_key
		abilities = ["hold_the_line"],
		start = { army_armour = 1 },
		skill_weights = { shield_drill = 3, iron_resolve = 2, hardened = 2, field_rations = 2, hard_to_kill = 1 },
		hp = 760.0,
		dmg = 23.0,
		reach = 6.5,
		attack_time = 0.5,
		speed = 8.8,
		radius = 0.68,
	},
	"bone_reeve": {
		blow = "club",
		name = "Bone Reeve",
		icon = "bone",
		faction = "dead",
		cls = "hero",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead hero's aura: morale a second off each foe band near him
		raise = { radius = 22.0, max = 60 }, # his trade: a wider reach and twice the men of the other Dead heroes
		abilities = ["bone_call"],
		start = { upkeep = -0.1 },
		skill_weights = { field_rations = 3, iron_resolve = 2, swift_march = 2, hardened = 1, hard_to_kill = 1 },
		hp = 660.0,
		dmg = 14.0,
		reach = 6.0,
		attack_time = 0.5,
		speed = 8.8,
		radius = 0.65,
	},
	"brood_chief": {
		attack_clip = "thrust", # a long spear
		name = "Brood Chief",
		rig = "rider", # a centaur model: mount legs, no human legs
		icon = "boar_chief",
		faction = "beasts",
		cls = "hero",
		abilities = ["war_horn"],
		start = { army_dmg = 0.1 },
		skill_weights = { blade_master = 3, iron_swing = 2, hardened = 2, banner_of_war = 2, forced_march = 1, hard_to_kill = 1 },
		hp = 780.0,
		dmg = 26.0,
		reach = 6.5,
		attack_time = 0.5,
		speed = 12.0,
		radius = 0.7,
	},
	"stone_seer": {
		blow = "club",
		name = "Stone Seer",
		icon = "giant_seer",
		faction = "beasts",
		cls = "hero",
		abilities = ["hold_the_line"],
		start = { army_armour = 1 },
		skill_weights = { shield_drill = 3, iron_resolve = 2, hardened = 2, field_rations = 2, hard_to_kill = 1 },
		hp = 760.0,
		dmg = 22.0,
		reach = 6.0,
		attack_time = 0.5,
		speed = 9.0,
		radius = 0.7,
	},
	"howl_mother": {
		blow = "axe",
		name = "Howl Mother",
		icon = "horn_mother",
		faction = "beasts",
		cls = "hero",
		abilities = ["war_cry"],
		start = { army_morale = 0.15 },
		skill_weights = { banner_of_war = 3, iron_resolve = 2, hardened = 2, swift_march = 2, hard_to_kill = 1 },
		hp = 700.0,
		dmg = 20.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 9.5,
		radius = 0.65,
	},
	"sky_reader": {
		blow = "club",
		name = "Sky Reader",
		icon = "storm",
		faction = "beasts",
		cls = "hero",
		abilities = ["tail_wind"],
		start = { points = 2, army_speed = 0.05 },
		skill_weights = { forced_march = 3, swift_march = 3, plunderer = 2, banner_of_war = 1, hard_to_kill = 1 },
		hp = 660.0,
		dmg = 19.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 10.5,
		radius = 0.65,
	},
	"ash_prophet": {
		blow = "club",
		name = "Ash Prophet",
		icon = "staff_prophet",
		faction = "cult",
		cls = "hero",
		abilities = [],
		start = { spell_power = 0.2 }, # every mage of his army casts 20 % stronger (BattleSim.spawn; first guess)
		skill_weights = { banner_of_war = 2, hardened = 2, swift_march = 2, scout_eyes = 2, field_rations = 1, hard_to_kill = 1 },
		hp = 620.0,
		dmg = 16.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 9.0,
		radius = 0.65,
	},
	"pyre_marshal": {
		blow = "axe",
		name = "Pyre Marshal",
		icon = "cowl_marshal",
		faction = "cult",
		cls = "hero",
		abilities = ["war_cry"],
		start = { army_morale = 0.2 }, # the zealots' fervour: a fifth less morale lost (first guess; the zealots are the Cult's mass)
		skill_weights = { banner_of_war = 3, iron_resolve = 2, hardened = 2, blade_master = 2, forced_march = 1, hard_to_kill = 1 },
		hp = 760.0,
		dmg = 21.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 9.0,
		radius = 0.65,
	},
	"veil_mother": {
		blow = "club",
		name = "Veil Mother",
		icon = "cowl_mother",
		faction = "cult",
		cls = "hero",
		abilities = [],
		start = { summon_max = 1 }, # each summoner of her army keeps one more called troop alive at a time (BattleSim._cast_summon)
		skill_weights = { iron_resolve = 2, hardened = 2, swift_march = 2, field_rations = 2, plunderer = 1, hard_to_kill = 1 },
		hp = 640.0,
		dmg = 16.0,
		reach = 6.0,
		attack_time = 0.45,
		speed = 9.0,
		radius = 0.65,
	},
	"chain_warden": {
		blow = "club",
		name = "Chain Warden",
		icon = "cowl_chain",
		faction = "cult",
		cls = "hero",
		abilities = ["tighten_the_chains"],
		start = { army_morale = 0.1 },
		skill_weights = { iron_resolve = 3, shield_drill = 2, hardened = 2, banner_of_war = 2, hard_to_kill = 1 },
		hp = 780.0,
		dmg = 20.0,
		reach = 6.0,
		attack_time = 0.48,
		speed = 8.8,
		radius = 0.67,
	},
	"recruit": {
		blow = "axe",
		name = "Levy",
		icon = "helm_cap",
		faction = "humans",
		cls = "inf",
		sub = "levy",
		tier = 1,
		hp = 70.0,
		dmg = 8.0,
		reach = 1.5,
		attack_time = 0.8,
		speed = 8.75,
		upkeep = 0.8,
		radius = 0.45,
		cost = 20,
		recruit = { building = "barracks", level = 1 },
		up = 30,
		next = ["spearman", "swordsman"],
		charge = 1.3,
		morale = 45.0,
	},
	"spearman": {
		name = "Spearman",
		icon = "helm_spear",
		faction = "humans",
		cls = "inf",
		sub = "spear",
		tier = 2,
		brace = true,
		vs = { cav = 1.325 },
		hp = 130.0,
		dmg = 15.0,
		reach = 2.0,
		attack_time = 0.75,
		speed = 8.75,
		upkeep = 0.8,
		radius = 0.5,
		charge = 1.4,
		morale = 65.0,
		up = 50,
		next = ["halberdier"],
	},
	"hunter": {
		blow = "axe",
		side_arm = true,
		name = "Hunter",
		missile = "arrow",
		icon = "bow_short",
		faction = "humans",
		cls = "rng",
		sub = "bow",
		tier = 1,
		hp = 35.0,
		dmg = 7.0,
		reach = 50.0,
		min_reach = 4.0, # inside it (plus the foe's radius) a hit is a melee hit for melee_dmg (0.4 x dmg)
		ammo = 24, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 2.8,
		arc = true,
		attack_time = 3.3, # owner 2026-11-21: bows shoot slower (was 2.2)
		speed = 8.75,
		upkeep = 1.0,
		radius = 0.4,
		cost = 25,
		recruit = { building = "range", level = 1 },
		up = 35,
		next = ["archer", "crossbowman"],
		morale = 35.0,
	},
	"archer": {
		side_arm = true,
		name = "Archer",
		missile = "arrow",
		icon = "bow_quiver",
		faction = "humans",
		cls = "rng",
		sub = "bow",
		tier = 2,
		hp = 50.0,
		dmg = 13.0,
		reach = 75.0,
		min_reach = 4.0, # inside it (plus the foe's radius) a hit is a melee hit for melee_dmg (0.4 x dmg)
		ammo = 30, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 5.2,
		arc = true,
		attack_time = 3.0, # owner 2026-11-21: bows shoot slower (was 2.0)
		speed = 8.75,
		upkeep = 1.0,
		radius = 0.45,
		morale = 45.0,
		up = 50,
		next = ["longbowman"],
	},
	"squire": {
		attack_clip = "thrust", # a lance
		name = "Squire",
		icon = "horse_plain",
		faction = "humans",
		cls = "cav",
		sub = "horse",
		tier = 1,
		hp = 60.0,
		dmg = 10.0,
		reach = 1.5,
		attack_time = 0.6,
		speed = 14.0,
		upkeep = 1.2,
		radius = 0.45,
		cost = 30,
		recruit = { building = "stable", level = 2 },
		up = 40,
		next = ["rider", "outrider"],
		charge = 2.2,
		morale = 45.0,
	},
	"rider": {
		attack_clip = "thrust", # a lance
		name = "Rider",
		icon = "horse_lance",
		faction = "humans",
		cls = "cav",
		sub = "heavy",
		tier = 2,
		hp = 100.0,
		dmg = 17.0,
		reach = 1.6,
		attack_time = 0.5,
		speed = 15.5,
		upkeep = 1.2,
		radius = 0.5,
		charge = 2.6,
		morale = 60.0,
		up = 60,
		next = ["knight"],
	},
	"swordsman": {
		name = "Swordsman",
		icon = "helm_sword",
		faction = "humans",
		cls = "inf",
		sub = "sword",
		tier = 2,
		shield = true,
		vs = { inf = 1.26 },
		hp = 120.0,
		dmg = 16.0,
		reach = 1.5,
		attack_time = 0.7,
		speed = 8.75,
		armour = 1,
		upkeep = 0.8,
		radius = 0.5,
		charge = 1.4,
		morale = 65.0,
	},
	"halberdier": {
		blow = "axe",
		attack_clip = "chop",
		name = "Halberdier",
		icon = "helm_halberd",
		faction = "humans",
		cls = "inf",
		sub = "spear",
		tier = 3,
		regiment = 40, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		brace = true,
		vs = { cav = 1.325 },
		hp = 150.0,
		dmg = 20.0,
		reach = 2.4,
		attack_time = 0.9,
		speed = 8.25,
		armour = 1,
		pierce = 2,
		upkeep = 1.2,
		radius = 0.5,
		charge = 1.3,
		morale = 75.0,
	},
	"crossbowman": {
		blow = "axe",
		side_arm = true,
		name = "Crossbowman",
		missile = "bolt",
		icon = "bow_cross",
		faction = "humans",
		cls = "rng",
		sub = "crossbow",
		tier = 2,
		hp = 60.0,
		dmg = 22.0,
		reach = 60.0,
		min_reach = 4.0,
		ammo = 20, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 8.8,
		arc = false, # flat: cannot shoot over a wall from the ground
		attack_time = 4.5,
		speed = 8.5,
		armour = 1,
		pierce = 2,
		upkeep = 1.0,
		radius = 0.45,
		morale = 50.0,
	},
	"longbowman": {
		side_arm = true,
		name = "Longbowman",
		missile = "arrow",
		icon = "bow_long",
		faction = "humans",
		cls = "rng",
		sub = "bow",
		tier = 3,
		regiment = 40, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		hp = 60.0,
		dmg = 15.0,
		reach = 90.0,
		min_reach = 4.0,
		ammo = 30, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 6.0,
		arc = true,
		attack_time = 3.0,
		speed = 8.75,
		pierce = 1,
		upkeep = 1.5,
		radius = 0.45,
		morale = 55.0,
	},
	"outrider": {
		name = "Outrider",
		icon = "horse_javelin",
		faction = "humans",
		cls = "cav",
		sub = "light",
		tier = 2,
		vs = { rng = 1.39, mage = 1.39 },
		hp = 75.0,
		dmg = 12.0,
		reach = 1.5,
		attack_time = 0.5,
		speed = 18.0,
		upkeep = 1.2,
		radius = 0.45,
		charge = 2.0,
		morale = 50.0,
	},
	"knight": {
		name = "Knight",
		attack_clip = "thrust", # the lance
		icon = "horse_barded",
		faction = "humans",
		cls = "cav",
		sub = "heavy",
		tier = 3,
		regiment = 30, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		hp = 140.0,
		dmg = 22.0,
		reach = 1.6,
		attack_time = 0.5,
		speed = 14.0,
		armour = 3,
		pierce = 1,
		upkeep = 1.8,
		radius = 0.55,
		charge = 2.8,
		morale = 80.0,
	},
	"swarm": {
		blow = "axe",
		name = "Ghoul",
		icon = "skull_ghoul",
		faction = "dead",
		cls = "inf",
		sub = "swarm",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead band's aura: morale a second off each foe band near it
		tier = 1,
		regiment = 120, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		hp = 18.0,
		dmg = 4.0,
		reach = 1.0,
		attack_time = 0.8,
		speed = 4.75,
		food = 0.25, # counts as a quarter of a troop for the support (CampaignData.SUPPORT_BASE): the Dead eat little
		upkeep = 0.3,
		radius = 0.35,
		cost = 3, # about a third of the old price: a bones troop pays its bones a man as well (Campaign.bone_price)
		bones = 1,
		recruit = { building = "barracks", level = 1 },
		up = 12,
		next = ["ossuary_guard", "bone_spear"], # two tier 2 choices, as the Humans' levy (phase 8 Part 2 Task 3)
		morale = 40.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"charger": {
		name = "Charger",
		rig = "beast",
		icon = "bonehorse_bare",
		faction = "dead",
		cls = "cav",
		sub = "horse",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 1,
		hp = 50.0,
		dmg = 14.0,
		reach = 1.2,
		attack_time = 1.0,
		speed = 10.75,
		upkeep = 1.2,
		radius = 0.5,
		charge = 2.0,
		breaks_walls = true, # an army with one can assault a walled city without ladders (campaign siege)
		cost = 10, # a bones troop: its bones a man too (Campaign.bone_price)
		bones = 3,
		recruit = { building = "stable", level = 2 },
		up = 40,
		next = ["barrow_rider", "ghoul_hound"],
		morale = 50.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"shooter": {
		blow = "club",
		name = "Hexer",
		missile = "hex",
		icon = "ribbow_hex",
		faction = "dead",
		cls = "rng",
		sub = "bolt",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 1,
		hp = 26.0,
		dmg = 6.0,
		reach = 60.0,
		min_reach = 4.0, # inside it (plus the foe's radius) a hit is a melee hit for melee_dmg (0.4 x dmg)
		ammo = 24, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 2.4,
		attack_time = 3.0,
		speed = 4.5,
		upkeep = 0.8,
		radius = 0.4,
		cost = 7, # a bones troop: its bones a man too (Campaign.bone_price)
		bones = 2,
		recruit = { building = "range", level = 1 },
		up = 25,
		next = ["gravebow", "bone_crossbow"],
		morale = 30.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"ossuary_guard": {
		name = "Ossuary Guard",
		icon = "skull_shield",
		faction = "dead",
		cls = "inf",
		sub = "sword",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead band's aura: morale a second off each foe band near it
		tier = 2,
		bones = 2,
		shield = true,
		hp = 60.0,
		dmg = 9.0,
		reach = 1.5,
		attack_time = 0.9,
		speed = 4.5,
		armour = 2,
		food = 0.25,
		upkeep = 0.6,
		radius = 0.4,
		charge = 1.2,
		morale = 50.0,
		up = 60,
		next = ["deathless_guard"], # its tier 3 (phase 8 Part 2 Task 3)
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"gravebow": {
		side_arm = true,
		name = "Gravebow",
		missile = "arrow",
		icon = "ribbow_tall",
		faction = "dead",
		cls = "rng",
		sub = "bow",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 2,
		bones = 2,
		hp = 35.0,
		dmg = 11.0,
		reach = 75.0,
		min_reach = 4.0,
		ammo = 30, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 4.4,
		arc = true,
		attack_time = 3.0,
		speed = 4.5,
		armour = 1,
		food = 0.25,
		upkeep = 1.0,
		radius = 0.4,
		morale = 35.0,
		up = 50,
		next = ["wight_archer"], # its tier 3 (phase 8 Part 2 Task 3)
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"barrow_rider": {
		attack_clip = "thrust", # a lance
		name = "Barrow Rider",
		icon = "bonehorse_lance",
		faction = "dead",
		cls = "cav",
		sub = "heavy",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 2,
		bones = 4,
		hp = 110.0,
		dmg = 18.0,
		reach = 1.6,
		attack_time = 0.8,
		speed = 10.5,
		armour = 2,
		pierce = 1,
		upkeep = 1.2,
		radius = 0.5,
		charge = 2.4,
		morale = 60.0,
		up = 70,
		next = ["doom_rider"], # its tier 3 (phase 8 Part 2 Task 3)
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	# The Dead's second tier 2 choice of each line and its tier 3 troops (phase 8 Part 2 Task 3). Stats are first guesses
	# (design Ruling 6); every icon reuses its line's base glyph (skull, ribbow, bonehorse), the models the Dead's parts.
	"bone_spear": { # the inf line's braced choice: a wall of bone spears (no tier above it, as the Humans' Swordsman)
		name = "Bone Spear",
		icon = "skull_spear",
		faction = "dead",
		cls = "inf",
		sub = "spear",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead band's aura: morale a second off each foe band near it
		tier = 2,
		bones = 2,
		brace = true,
		vs = { cav = 1.325 },
		hp = 90.0,
		dmg = 13.0,
		reach = 2.2,
		attack_time = 0.8,
		speed = 4.5,
		food = 0.25,
		upkeep = 0.6,
		radius = 0.45,
		charge = 1.2,
		morale = 50.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"deathless_guard": { # the inf line's tier 3: rusted plate over bone, a great shield and a notched blade
		name = "Deathless Guard",
		icon = "skull_guard",
		faction = "dead",
		cls = "inf",
		sub = "sword",
		undead = true, # immune to fear (phase 8 Part 2)
		fear = 0.25, # a Dead band's aura: morale a second off each foe band near it
		tier = 3,
		regiment = 40, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		bones = 4,
		shield = true,
		hp = 150.0,
		dmg = 20.0,
		reach = 1.6,
		attack_time = 0.9,
		speed = 4.5,
		armour = 3,
		pierce = 1,
		food = 0.25,
		upkeep = 1.0,
		radius = 0.45,
		charge = 1.3,
		morale = 70.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"bone_crossbow": { # the rng line's flat-shooting choice: a bone crossbow (no tier above it)
		blow = "axe",
		side_arm = true,
		name = "Bone Crossbow",
		missile = "bolt",
		icon = "ribbow_cross",
		faction = "dead",
		cls = "rng",
		sub = "crossbow",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 2,
		bones = 2,
		hp = 40.0,
		dmg = 18.0,
		reach = 60.0,
		min_reach = 4.0, # inside it (plus the foe's radius) a hit is a melee hit for melee_dmg
		ammo = 20, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 7.2,
		arc = false, # flat: cannot shoot over a wall from the ground
		attack_time = 4.5,
		speed = 4.5,
		armour = 1,
		pierce = 2,
		food = 0.25,
		upkeep = 1.0,
		radius = 0.4,
		morale = 35.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"wight_archer": { # the rng line's tier 3: a tall bone bow and a quiver of grave-feathered arrows
		side_arm = true,
		name = "Wight Archer",
		missile = "arrow",
		icon = "ribbow_wight",
		faction = "dead",
		cls = "rng",
		sub = "bow",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 3,
		regiment = 40, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		bones = 3,
		hp = 45.0,
		dmg = 16.0,
		reach = 90.0,
		min_reach = 4.0,
		ammo = 30, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 6.4,
		arc = true,
		attack_time = 3.0,
		speed = 4.5,
		armour = 1,
		pierce = 1,
		food = 0.25,
		upkeep = 1.2,
		radius = 0.4,
		morale = 45.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"ghoul_hound": { # the cav line's fast choice: a Dead hound (no tier above it)
		name = "Ghoul Hound",
		rig = "beast",
		icon = "bonehorse_hound",
		faction = "dead",
		cls = "cav",
		sub = "hound",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 2,
		bones = 2,
		hp = 70.0,
		dmg = 13.0,
		reach = 1.3,
		attack_time = 0.5,
		speed = 22.0,
		upkeep = 1.0,
		radius = 0.45,
		charge = 1.6,
		morale = 40.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"doom_rider": { # the cav line's tier 3: a barrow lord on a horned warhorse, a pennoned lance
		attack_clip = "thrust", # a lance
		name = "Doom Rider",
		icon = "bonehorse_doom",
		faction = "dead",
		cls = "cav",
		sub = "heavy",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 3,
		regiment = 30, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		bones = 6,
		hp = 150.0,
		dmg = 24.0,
		reach = 1.6,
		attack_time = 0.7,
		speed = 11.0,
		armour = 3,
		pierce = 1,
		upkeep = 1.6,
		radius = 0.55,
		charge = 3.0,
		morale = 75.0,
		breaks = "crumble", # the Dead do not run (MORALE.crumble_rate)
	},
	"bone_catapult": { # the Dead's second engine (phase 8 Part 2 Task 3): like the Mangonel it shoots the foe's towers, then its wall sections, then its gate; never a troop
		name = "Bone Catapult",
		attack_clip = "fire",
		missile = "bone_load",
		icon = "engine_bone",
		faction = "dead",
		cls = "siege",
		sub = "engine",
		tier = 1, # hired; engines are never promoted
		engine = true,
		undead = true, # immune to fear (phase 8 Part 2, design Ruling 5)
		hp = 180.0,
		dmg = 6300.0, # on a structure only: first guess, one catapult breaks a level 1 wall's section in about 60 to 110 s
		reach = 120.0, # beyond a tower's: it never shoots troops (tests/test_ranged.gd leaves engines out)
		attack_time = 8.0,
		speed = 3.0,
		armour = 1,
		upkeep = 15.0, # an engine 15 per 10 (Ruling 8); the Dead pay no upkeep at all (ECONOMY.dead.upkeep false)
		food = 4.0,
		radius = 1.2, # the crowd grid's largest (BattleSim.CELL); the model is longer
		cost = 90, # a bones troop: its bones a man too (Campaign.bone_price)
		bones = 30,
		recruit = { building = "workshop", level = 2 },
		batch = 1,
	},
	"lamp_sister": {
		name = "Lamp Sister",
		icon = "staff_lamp",
		faction = "humans",
		cls = "mage",
		sub = "healer",
		tier = 1, # hired (Ruling 6: tier 1 is hired); mages are never promoted
		spell = "mend",
		hp = 40.0,
		dmg = 20.0, # mend's heal per target (owner 2026-11-28: lower the rate, no cap; was 40)
		reach = 25.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 2.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.4,
		cost = 60,
		recruit = { building = "sanctum", level = 1 },
		batch = 2,
		morale = 40.0,
	},
	"chaplain": {
		name = "Lantern Chaplain",
		icon = "staff_candle",
		faction = "humans",
		cls = "mage",
		sub = "support",
		tier = 1, # hired (Ruling 6: tier 1 is hired); mages are never promoted
		spell = "steadfast",
		hp = 45.0,
		dmg = 0.0,
		reach = 25.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 8.0,
		speed = 8.0,
		armour = 1,
		upkeep = 6.0,
		radius = 0.45,
		cost = 90,
		recruit = { building = "sanctum", level = 2 },
		batch = 2,
		morale = 60.0,
	},
	"corpse_candle": {
		name = "Corpse-Candle",
		icon = "staff_grave",
		faction = "dead",
		cls = "mage",
		sub = "area",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 1, # hired (Ruling 6: tier 1 is hired); mages are never promoted
		spell = "grave_fire",
		hp = 30.0,
		dmg = 35.0,
		reach = 40.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 6.0,
		speed = 4.5,
		food = 0.25,
		upkeep = 6.0,
		radius = 0.4,
		cost = 30, # a bones troop: its bones a man too (Campaign.bone_price)
		bones = 8,
		recruit = { building = "sanctum", level = 1 },
		batch = 2,
		morale = 40.0,
		breaks = "crumble",
	},
	"rot_cantor": {
		name = "Rot Cantor",
		icon = "staff_rot",
		faction = "dead",
		cls = "mage",
		sub = "curse",
		undead = true, # immune to fear (phase 8 Part 2)
		raise = { radius = 40.0, max = 30 }, # its spell reach: it stands back with the mages (phase 8 Part 2 Task 4)
		tier = 1, # hired (Ruling 6: tier 1 is hired); mages are never promoted
		spell = "rot",
		hp = 30.0,
		dmg = 250.0, # phase E Task 11 mage_check (regiments): 80 2/5, 110 and 150 2/5, 250 3/5
		reach = 45.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 5.0,
		speed = 4.5,
		food = 0.25,
		upkeep = 6.0,
		radius = 0.4,
		cost = 27, # a bones troop: its bones a man too (Campaign.bone_price)
		bones = 7,
		recruit = { building = "sanctum", level = 2 },
		batch = 2,
		morale = 40.0,
		breaks = "crumble",
	},
	"ram": {
		name = "Ram",
		attack_clip = "ram",
		icon = "engine_ram",
		faction = "humans",
		cls = "siege",
		sub = "engine",
		tier = 1, # hired; engines are never promoted
		engine = true,
		breaks_walls = true,
		ladder_work = 0.0, # its crew pushes the ram, not ladders (Campaign.ladder_men)
		ranged_in = 0.25, # its roof
		hp = 400.0,
		dmg = 14000.0, # on a gate only: one ram breaks a level 1 gate in 70 to 120 s, the march included (Ruling 12, owner note 27, tests/test_siege_class.gd)
		reach = 2.0,
		attack_time = 3.0,
		speed = 3.5,
		armour = 3,
		upkeep = 15.0,
		food = 4.0,
		radius = 1.2, # the crowd grid's largest (BattleSim.CELL); the model is longer
		cost = 150,
		recruit = { building = "workshop", level = 1 },
		batch = 1,
	},
	"mangonel": { # phase 7 Ruling 13: shoots only the foe's towers (the nearest first), then its gate; never a troop
		name = "Mangonel",
		attack_clip = "fire",
		missile = "stone",
		icon = "engine_catapult",
		faction = "humans",
		cls = "siege",
		sub = "engine",
		tier = 1,
		engine = true,
		hp = 200.0,
		dmg = 7500.0, # on a structure only: one mangonel breaks a level 1 wall's tower in 90 to 150 s (tests/test_towers.gd)
		reach = 120.0, # beyond a tower's: it never shoots troops (tests/test_ranged.gd leaves engines out)
		attack_time = 8.0,
		speed = 3.0,
		armour = 1,
		upkeep = 20.0,
		food = 4.0,
		radius = 1.2, # the crowd grid's largest (BattleSim.CELL); the model is longer
		cost = 250,
		recruit = { building = "workshop", level = 2 },
		batch = 1,
	},
	"gravedigger": {
		blow = "club",
		attack_clip = "chop",
		name = "Gravedigger",
		icon = "spade_grave",
		faction = "dead",
		cls = "siege",
		sub = "sapper",
		undead = true, # immune to fear (phase 8 Part 2)
		tier = 1,
		gate_mult = 9.0,
		ladder_work = 3.0,
		hp = 25.0,
		dmg = 3.0,
		reach = 1.0,
		attack_time = 1.0,
		speed = 4.75,
		upkeep = 0.3,
		food = 0.25,
		radius = 0.4,
		cost = 4, # a bones troop: its bones a man too (Campaign.bone_price)
		bones = 5,
		recruit = { building = "workshop", level = 1 },
		morale = 30.0,
		breaks = "crumble",
	},
	# The Beasts (The Briarhorn Kin, phase 7 Ruling 1b): no mages, a horde with its own camp and one siege engine (the rock
	# thrower, phase 8 Part 3). Their `recruit` buildings are the camp's own (pens, run, stone_pit).
	"brute": {
		blow = "club",
		name = "Tusk Brute",
		icon = "boar_plain",
		faction = "beasts",
		cls = "inf",
		sub = "beast",
		tier = 1,
		hp = 90.0,
		dmg = 12.0,
		reach = 1.5,
		attack_time = 0.9,
		speed = 9.5,
		upkeep = 1.0,
		radius = 0.5,
		cost = 25,
		recruit = { building = "pens", level = 1 },
		up = 35,
		next = ["gorehorn", "bramblehide"],
		charge = 1.5, # Ruling 1b 1.8: 120 brutes beat 150 recruits (the same gold) 4/4 losing 1 %; 1.5: 2/4 (Task 13)
		morale = 35.0,
	},
	"gorehorn": {
		blow = "axe",
		attack_clip = "chop",
		name = "Gorehorn",
		icon = "boar_horned",
		faction = "beasts",
		cls = "inf",
		sub = "shock",
		tier = 2,
		vs = { inf = 1.26 },
		hp = 140.0,
		dmg = 18.0,
		reach = 1.6,
		attack_time = 0.85,
		speed = 10.5,
		upkeep = 1.0,
		radius = 0.55,
		charge = 2.4, # the only infantry with a rider's charge
		morale = 45.0,
	},
	"bramblehide": {
		name = "Bramblehide",
		icon = "boar_thorn",
		faction = "beasts",
		cls = "inf",
		sub = "guard",
		tier = 2,
		brace = true,
		vs = { cav = 1.325 },
		hp = 160.0,
		dmg = 12.0,
		reach = 1.8,
		attack_time = 0.8,
		speed = 9.0,
		armour = 2,
		upkeep = 1.0,
		radius = 0.5,
		charge = 1.4,
		morale = 50.0,
	},
	"colossus": {
		name = "Horned Colossus",
		rig = "giant",
		icon = "giant_horned",
		faction = "beasts",
		cls = "inf",
		sub = "monster",
		no_climb = true, # too big for a ladder, a wall-top or a stair door: it batters the gate (BattleSim, audit BUG-22)
		tier = 1, # hired; never promoted
		regiment = 1, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		cleave = 3,
		hp = 1800.0,
		dmg = 60.0,
		reach = 2.5,
		attack_time = 1.5,
		speed = 8.0,
		armour = 2,
		pierce = 2,
		gate_mult = 56.0, # its blow on a gate: with its charge blow on the gate it breaks a level 1 gate in about a ram's 70 to 120 s (phase 8 Part 3 Task 3, tests/test_rock_thrower.gd)
		upkeep = 12.0,
		food = 4.0,
		radius = 1.2, # the crowd grid's largest (BattleSim.CELL = 2 x it, as the ram's); the model is about 5 m tall
		cost = 300,
		recruit = { building = "pens", level = 3 },
		batch = 1,
		charge = 2.5,
		morale = 70.0,
	},
	"musketeer": { # The Sun-Forged Crown (note 72): fires by ranks (`salvo`, BattleSim._ranks_turn), hard and flat, and reloads long
		name = "Musketeer",
		missile = "ball",
		icon = "hat_musket",
		faction = "crown",
		cls = "rng",
		sub = "musket",
		tier = 1,
		powder = true,
		salvo = true,
		side_arm = true,
		muzzle = { ahead = 1.1, height = 1.4, wide = 0.1 },
		hp = 55.0,
		dmg = 85.0,
		reach = 62.0,
		min_reach = 4.0,
		ammo = 16,
		melee_dmg = 34.0,
		arc = false,
		attack_time = 9.0,
		speed = 8.0,
		pierce = 3,
		upkeep = 1.7,
		radius = 0.45,
		cost = 42,
		recruit = { building = "range", level = 1 },
		morale = 48.0,
		up = 40,
		next = ["grenadier"],
	},
	"captain_general": { # The Sun-Forged Crown (note 72)
		name = "Captain-General",
		icon = "hat_plume",
		faction = "crown",
		cls = "hero",
		abilities = ["pike_and_shot"],
		start = { army_dmg = 0.05, army_morale = 0.05 },
		skill_weights = { banner_of_war = 3, shield_drill = 2, iron_resolve = 2, blade_master = 2, field_rations = 1, hard_to_kill = 1 },
		hp = 720.0,
		dmg = 21.0,
		reach = 6.0,
		attack_time = 0.42,
		speed = 9.2,
		radius = 0.65,
	},
	"engine_master": {
		blow = "club",
		attack_clip = "cleave",
		name = "Master of Engines",
		icon = "hat_goggles",
		faction = "crown",
		cls = "hero",
		abilities = ["full_steam"],
		start = { upkeep = -0.1 },
		skill_weights = { field_rations = 3, hardened = 2, iron_swing = 2, iron_resolve = 1, shield_drill = 1, hard_to_kill = 1 },
		hp = 780.0,
		dmg = 24.0,
		reach = 6.0,
		attack_time = 0.55,
		speed = 8.6,
		radius = 0.67,
	},
	"grand_lancer": {
		attack_clip = "thrust",
		rig = "rider",
		name = "Grand Lancer",
		icon = "horse_pennon",
		faction = "crown",
		cls = "hero",
		abilities = ["sound_the_charge"],
		start = { army_speed = 0.05, hero_dmg = 0.1 },
		skill_weights = { blade_master = 3, forced_march = 2, iron_swing = 2, hardened = 2, plunderer = 1, hard_to_kill = 1 },
		hp = 740.0,
		dmg = 24.0,
		reach = 6.5,
		attack_time = 0.5,
		speed = 12.5,
		radius = 0.7,
	},
	"navigator": {
		name = "Navigator",
		icon = "hat_ring",
		faction = "crown",
		cls = "hero",
		abilities = [],
		start = { sight = 2, points = 2 },
		skill_weights = { scout_eyes = 3, forced_march = 3, swift_march = 2, plunderer = 2, field_rations = 1, hard_to_kill = 1 },
		hp = 620.0,
		dmg = 18.0,
		reach = 6.0,
		attack_time = 0.42,
		speed = 10.0,
		radius = 0.62,
	},
	"pikeman": { # The Sun-Forged Crown (note 72)
		name = "Pikeman",
		faction = "crown",
		icon = "hat_pike",
		cls = "inf",
		sub = "spear",
		tier = 1,
		attack_clip = "push",
		brace = true,
		vs = { cav = 1.45 },
		hp = 115.0,
		dmg = 13.0,
		reach = 3.4,
		attack_time = 0.95,
		speed = 7.75,
		armour = 1,
		upkeep = 1.0,
		radius = 0.5,
		charge = 1.1,
		cost = 22,
		recruit = { building = "barracks", level = 1 },
		morale = 66.0,
		up = 40,
		next = ["swordbearer"],
	},
	"swordbearer": { # The Sun-Forged Crown (note 72)
		name = "Swordbearer",
		faction = "crown",
		icon = "hat_sword",
		cls = "inf",
		sub = "sword",
		tier = 2,
		vs = { inf = 1.2 },
		hp = 135.0,
		dmg = 16.0,
		reach = 1.5,
		attack_time = 0.6,
		speed = 9.0,
		armour = 2,
		upkeep = 1.0,
		radius = 0.5,
		charge = 1.4,
		morale = 68.0,
	},
	"grenadier": { # The Sun-Forged Crown (note 72)
		name = "Grenadier",
		faction = "crown",
		missile = "grenade",
		attack_clip = "grenade",
		icon = "hat_grenade",
		side_arm = true,
		cls = "rng",
		sub = "grenade",
		tier = 2,
		arc = true,
		splash = { radius = 2.2, dmg = 24.0 }, # round the man it lands on, own men too: BattleSim holds the throw while they stand there
		hp = 95.0,
		dmg = 13.0,
		reach = 24.0,
		min_reach = 4.0,
		ammo = 10,
		melee_dmg = 5.2,
		attack_time = 6.0,
		speed = 8.75,
		upkeep = 1.1,
		radius = 0.5,
		morale = 62.0,
	},
	"engineer": { # The Sun-Forged Crown (note 72): no magic, a craft worked like a spell (SPELLS `craft`)
		name = "Engineer",
		faction = "crown",
		cls = "mage",
		icon = "staff_wrench",
		sub = "support",
		tier = 1,
		spell = "repair",
		hp = 50.0,
		dmg = 30.0,
		reach = 22.0,
		min_reach = 4.0,
		melee_dmg = 3.0,
		attack_time = 6.0,
		speed = 8.25,
		armour = 1,
		upkeep = 6.0,
		radius = 0.45,
		cost = 85,
		recruit = { building = "sanctum", level = 1 },
		batch = 2,
		morale = 60.0,
	},
	"powder_master": { # The Sun-Forged Crown (note 72): no magic, a craft worked like a spell (SPELLS `craft`)
		name = "Powder Master",
		faction = "crown",
		cls = "mage",
		icon = "staff_linstock",
		sub = "support",
		tier = 1,
		spell = "quick_match",
		hp = 50.0,
		dmg = 0.0,
		reach = 30.0,
		min_reach = 4.0,
		melee_dmg = 3.0,
		attack_time = 10.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.45,
		cost = 95,
		recruit = { building = "sanctum", level = 2 },
		batch = 2,
		morale = 60.0,
	},
	"pistoleer": { # The Sun-Forged Crown (note 72)
		name = "Pistoleer",
		faction = "crown",
		missile = "ball",
		attack_clip = "pistol",
		icon = "horse_pistol",
		side_arm = true,
		powder = true,
		muzzle = { ahead = 1.0, height = 2.0, wide = 0.1 },
		cls = "cav",
		sub = "light",
		tier = 1,
		kite = 0.5,
		falloff = 0.4,
		hp = 75.0,
		dmg = 34.0,
		reach = 28.0,
		min_reach = 4.0,
		ammo = 18,
		melee_dmg = 13.6,
		attack_time = 4.0,
		speed = 17.0,
		pierce = 2,
		upkeep = 1.7,
		radius = 0.5,
		cost = 40,
		recruit = { building = "stable", level = 1 },
		morale = 50.0,
		up = 60,
		next = ["cuirassier"],
	},
	"cuirassier": { # The Sun-Forged Crown (note 72)
		name = "Cuirassier",
		faction = "crown",
		icon = "horse_cuirass",
		cls = "cav",
		sub = "heavy",
		tier = 2,
		hp = 130.0,
		dmg = 19.0,
		reach = 1.6,
		attack_time = 0.5,
		speed = 14.5,
		armour = 3,
		upkeep = 1.6,
		radius = 0.55,
		charge = 2.4,
		morale = 72.0,
	},
	"great_cannon": { # The Sun-Forged Crown (note 72): breaks towers, walls and gates like the Mangonel, harder and slower; never aims at men
		name = "Great Cannon",
		attack_clip = "volley",
		missile = "cannonball",
		icon = "engine_cannon",
		faction = "crown",
		cls = "siege",
		sub = "engine",
		tier = 1,
		engine = true,
		powder = true,
		muzzle = { ahead = 2.8, height = 1.4, wide = 0.2 },
		hp = 240.0,
		dmg = 14000.0,
		reach = 120.0,
		attack_time = 14.0,
		speed = 2.5,
		armour = 1,
		upkeep = 20.0,
		food = 3.0,
		radius = 1.2,
		cost = 300,
		recruit = { building = "workshop", level = 2 },
		batch = 1,
		coal = 30, # what one costs a coal faction beside its gold
		burn = 1, # coal it burns in a turn on the march
	},
	"ribauldequin": { # The Sun-Forged Crown (note 72, docs/plans/sun-forged-crown.md): a steam cart that fires all its barrels at once.
		# A shooter, not an `engine` (those never aim at troops). `volley`: the fan of balls, `boiler`: its end (BattleSim._volley, _die).
		name = "Ribauldequin",
		rig = "engine", attack_clip = "volley",
		missile = "ball",
		icon = "engine_ribauldequin",
		faction = "crown",
		cls = "rng",
		sub = "engine",
		tier = 1,
		machine = true,
		no_climb = true,
		hp = 420.0,
		dmg = 60.0, # one ball
		volley = { barrels = 14, spread = 24.0 }, # degrees from the first ball to the last
		muzzle = { ahead = 2.2, height = 1.4, wide = 0.9 }, # metres: where the view draws flash and smoke
		turn = 40.0,
		powder = true,
		boiler = { radius = 5.0, dmg = 120.0 },
		reach = 55.0,
		min_reach = 4.0, # nearer than this its crew strikes with hammers and rammers
		melee_dmg = 24.0,
		ammo = 12,
		attack_time = 14.0,
		speed = 5.0,
		armour = 2,
		pierce = 3,
		upkeep = 10.0,
		food = 4.0,
		radius = 1.2,
		room = Vector2(2.4, 3.2), # the cart is 2 m wide and 4.2 m long, and its gunner walks beside it
		cost = 280,
		recruit = { building = "workshop", level = 1 },
		regiment = 1, # each cart is a regiment of its own, as an engine is
		batch = 1,
		coal = 40, # what one costs a coal faction beside its gold
		burn = 2, # coal it burns in a turn on the march
	},
	"rock_thrower": { # phase 8 Part 3 Task 3: the Beasts' siege engine, a horned brute that hurls boulders (design D). It shoots
		# the foe's towers, then its wall sections, then its gate like the Mangonel (BattleSim._engine_mark); `splash` is new:
		# where the boulder lands, every man of either side within `radius` (wall-top men included) takes `dmg` (BattleSim._splash).
		name = "Rock Thrower",
		rig = "giant", attack_clip = "throw", # a giant whose right arm is the engine arm
		missile = "rock",
		icon = "engine_rock",
		faction = "beasts",
		cls = "siege",
		sub = "engine",
		tier = 1, # hired; engines are never promoted
		engine = true,
		breaks_walls = true, # an army with one can assault a walled city without ladders (Campaign.can_assault reads the field)
		hp = 220.0,
		dmg = 7500.0, # on a structure only: breaks a level 1 wall section in about a Mangonel's 55 to 120 s (tests/test_rock_thrower.gd)
		reach = 120.0, # like the Mangonel, beyond a tower's: it never shoots troops
		splash = { radius = 6.0, dmg = 900.0 }, # the boulder's burst: men of either side within 6 m of where it lands; dmg is a data number like `dmg` (TROOP_DMG_SCALE makes 180 in battle: BUG-37), no armour (a boulder, like a spell)
		attack_time = 8.0,
		speed = 3.0,
		armour = 1,
		upkeep = 20.0,
		food = 4.0,
		radius = 1.2, # the crowd grid's largest (BattleSim.CELL)
		cost = 260,
		recruit = { building = "stone_pit", level = 1 },
		batch = 1,
	},
	"centaur": {
		blow = "axe",
		side_arm = true,
		name = "Centaur Skirmisher",
		missile = "javelin",
		icon = "centaur_javelin",
		faction = "beasts",
		cls = "cav",
		sub = "centaur",
		tier = 1,
		hp = 80.0,
		dmg = 12.0,
		reach = 35.0, # javelins, flat (no arc): a mounted shooter
		min_reach = 4.0,
		ammo = 30, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		kite = 0.5, # under Charge it rides away from a foe inside half its reach
		melee_dmg = 4.8,
		attack_time = 2.5,
		speed = 16.0,
		pierce = 1,
		upkeep = 1.8,
		radius = 0.5,
		cost = 45,
		recruit = { building = "run", level = 2 },
		up = 60,
		next = ["centaur_lancer", "centaur_bow"],
		morale = 40.0,
	},
	"centaur_lancer": {
		name = "Centaur Lancer",
		attack_clip = "thrust",
		icon = "centaur_lance",
		faction = "beasts",
		cls = "cav",
		sub = "heavy",
		tier = 2,
		hp = 130.0,
		dmg = 20.0,
		reach = 1.8,
		attack_time = 0.7,
		speed = 15.0,
		armour = 1,
		pierce = 1,
		upkeep = 1.8,
		radius = 0.5,
		charge = 3.0,
		morale = 50.0,
		up = 80,
		next = ["stampede_lord"],
	},
	"centaur_bow": {
		blow = "axe",
		side_arm = true,
		name = "Centaur Bowman",
		missile = "arrow",
		icon = "centaur_bow",
		faction = "beasts",
		cls = "cav",
		sub = "centaur",
		tier = 2,
		hp = 90.0,
		dmg = 12.0,
		reach = 65.0, # a mounted shooter
		min_reach = 4.0,
		ammo = 24, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		kite = 0.5, # under Charge it rides away from a foe inside half its reach
		melee_dmg = 4.8,
		arc = true,
		attack_time = 3.0,
		speed = 16.0,
		upkeep = 1.8,
		radius = 0.5,
		morale = 45.0,
	},
	"stampede_lord": {
		blow = "club",
		name = "Stampede Lord",
		icon = "centaur_banner",
		faction = "beasts",
		cls = "cav",
		sub = "heavy",
		tier = 3,
		regiment = 30, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		hp = 190.0,
		dmg = 26.0,
		reach = 1.8,
		attack_time = 0.7,
		speed = 14.5,
		armour = 2,
		pierce = 1,
		upkeep = 2.7,
		radius = 0.55,
		charge = 3.3,
		morale = 60.0,
	},
	"war_hound": {
		name = "War-Hound",
		rig = "beast",
		icon = "hound_war",
		faction = "beasts",
		cls = "cav",
		sub = "pack",
		tier = 1,
		vs = { rng = 1.52, mage = 1.52 },
		hp = 35.0,
		dmg = 8.0,
		reach = 1.0,
		attack_time = 0.5,
		speed = 19.0,
		upkeep = 0.5,
		radius = 0.4,
		cost = 12,
		recruit = { building = "pens", level = 1 },
		charge = 1.6,
		morale = 30.0,
	},
	"horn_caller": {
		blow = "club",
		name = "Horn-Caller",
		icon = "horn_blast",
		faction = "beasts",
		cls = "inf", # not a mage: it stands in the line and blows its horn (`spell` war_horn, a buff)
		sub = "horn",
		tier = 1, # hired; never promoted
		spell = "war_horn",
		hp = 70.0,
		dmg = 0.0,
		reach = 25.0,
		min_reach = 4.0,
		melee_dmg = 8.0,
		attack_time = 8.0,
		speed = 9.5,
		upkeep = 2.8,
		radius = 0.45,
		cost = 70,
		recruit = { building = "pens", level = 2 },
		batch = 2,
		morale = 45.0,
	},
	# The Cult (The Sallow Covenant, phase 7 Ruling 1b): no cavalry, many priests, summoners that call demons. Quick battles only
	# until phase 8 (FACTIONS.cult campaign = false); their `recruit` buildings are stand-ins until phase 8 gives them their own.
	# martyr = a Zealot-line troop: an Ember Mother's heal takes its share from the nearest one (SPELLS.ember_mend sacrifice).
	"zealot": {
		blow = "axe",
		name = "Zealot",
		icon = "cowl_torch",
		faction = "cult",
		cls = "inf",
		sub = "fanatic",
		tier = 1,
		martyr = true,
		hp = 55.0,
		dmg = 14.0,
		reach = 1.5,
		attack_time = 0.6,
		speed = 10.0,
		upkeep = 1.0,
		radius = 0.45,
		cost = 25,
		recruit = { building = "pyre_yard", level = 1 },
		up = 35,
		next = ["flagellant", "ashguard"],
		charge = 1.4,
		morale = 80.0,
	},
	"flagellant": {
		blow = "club",
		attack_clip = "lash",
		name = "Flagellant",
		icon = "cowl_scourge",
		faction = "cult",
		cls = "inf",
		sub = "fanatic",
		tier = 2,
		martyr = true,
		vs = { inf = 1.26 },
		hp = 80.0,
		dmg = 20.0,
		reach = 1.5,
		attack_time = 0.55,
		speed = 10.0,
		upkeep = 1.0,
		radius = 0.45,
		up = 60,
		next = ["pyre_warden"],
		charge = 1.5,
		morale = 95.0,
	},
	"ashguard": {
		name = "Ashguard",
		icon = "cowl_shield",
		faction = "cult",
		cls = "inf",
		sub = "sword",
		tier = 2,
		martyr = true,
		shield = true,
		hp = 95.0,
		dmg = 14.0,
		reach = 1.5,
		attack_time = 0.7,
		speed = 9.5,
		armour = 1,
		upkeep = 1.0,
		radius = 0.45,
		charge = 1.3,
		morale = 75.0,
	},
	"pyre_warden": {
		blow = "club",
		attack_clip = "chop",
		name = "Pyre Warden",
		icon = "cowl_pyre",
		faction = "cult",
		cls = "inf",
		sub = "fanatic",
		tier = 3,
		regiment = 40, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		martyr = true,
		vs = { inf = 1.26 },
		hp = 110.0,
		dmg = 24.0,
		reach = 1.6,
		attack_time = 0.55,
		speed = 10.0,
		armour = 1,
		pierce = 1,
		upkeep = 1.5,
		radius = 0.5,
		charge = 1.6,
		morale = 100.0,
	},
	"slinger": {
		blow = "axe",
		side_arm = true,
		name = "Ash Slinger",
		missile = "sling_stone",
		icon = "cowl_sling",
		faction = "cult",
		cls = "rng",
		sub = "sling",
		tier = 1,
		arc = true,
		hp = 30.0,
		dmg = 8.0,
		reach = 45.0, # a sling reaches less than any bow (Ruling 6)
		min_reach = 4.0,
		ammo = 36, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 3.2,
		attack_time = 2.5,
		speed = 9.0,
		upkeep = 0.7,
		radius = 0.4,
		cost = 18,
		recruit = { building = "penitent_hall", level = 1 },
		up = 30,
		next = ["penitent_xbow"],
		morale = 40.0,
	},
	"penitent_xbow": {
		blow = "axe",
		side_arm = true,
		name = "Penitent Crossbow",
		missile = "bolt",
		icon = "cowl_cross",
		faction = "cult",
		cls = "rng",
		sub = "crossbow",
		tier = 2,
		hp = 45.0,
		dmg = 20.0,
		reach = 60.0, # flat
		min_reach = 4.0,
		ammo = 20, # shots in a battle (a siege's defenders have no limit); then it fights as a melee man
		melee_dmg = 8.0,
		attack_time = 4.5,
		speed = 8.5,
		pierce = 2,
		upkeep = 0.7,
		radius = 0.4,
		morale = 50.0,
	},
	"pyre_priest": {
		name = "Pyre Priest",
		icon = "staff_brazier",
		faction = "cult",
		cls = "mage",
		sub = "area",
		tier = 1, # hired; mages are never promoted
		spell = "ash_storm",
		hp = 35.0,
		dmg = 16.0, # ash_storm's power (Ruling 1b 12; Task 13d mage_check: 12 won 1/5, 20 0/5 (more power burns more own men), 16 with morale 3: 3/5)
		reach = 40.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 7.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.4,
		cost = 90,
		recruit = { building = "temple", level = 1 },
		batch = 2,
		morale = 60.0,
	},
	"veiled_seer": {
		name = "Veiled Seer",
		icon = "staff_veil",
		faction = "cult",
		cls = "mage",
		sub = "curse",
		tier = 1,
		spell = "blind",
		hp = 30.0,
		dmg = 30.0, # blind's power (phase E Task 11 mage_check with blind 18 s: 3/5; 120 with 20 s won 5/5 after regiments; Ruling 1b 10)
		reach = 45.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 5.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.4,
		cost = 80,
		recruit = { building = "temple", level = 2 },
		batch = 2,
		morale = 50.0,
	},
	"ember_mother": {
		name = "Ember Mother",
		icon = "staff_ember",
		faction = "cult",
		cls = "mage",
		sub = "healer",
		tier = 1,
		spell = "ember_mend",
		hp = 35.0,
		dmg = 25.0, # ember_mend's heal per target; each heal costs the nearest martyr troop SPELLS.ember_mend.sacrifice of it
		reach = 25.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 3.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.4,
		cost = 80,
		recruit = { building = "temple", level = 1 },
		batch = 2,
		morale = 60.0,
	},
	"fiend_caller": {
		name = "Fiend-Caller",
		icon = "staff_fiend",
		faction = "cult",
		cls = "mage",
		sub = "summoner",
		tier = 1,
		spell = "call_fiends",
		hp = 35.0,
		dmg = 25, # a summon has no power: its troops fight
		reach = 30.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 15.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.4,
		cost = 100,
		recruit = { building = "temple", level = 2 },
		batch = 2,
		morale = 55.0,
	},
	"horror_binder": {
		name = "Horror-Binder",
		icon = "staff_binder",
		faction = "cult",
		cls = "mage",
		sub = "summoner",
		tier = 1,
		spell = "bind_horror",
		hp = 40.0,
		dmg = 0.0,
		reach = 30.0,
		min_reach = 4.0,
		melee_dmg = 2.0,
		attack_time = 30.0,
		speed = 8.0,
		upkeep = 6.0,
		radius = 0.45,
		cost = 200,
		recruit = { building = "temple", level = 2 },
		batch = 1,
		morale = 60.0,
	},
	# Summoned (SPELLS kind "summon"): never hired, never in an army, never a loss; they crumble, never rout, and vanish when
	# only summoned troops (and engines) of their side are left (BattleSim._vanish_summons).
	"ash_fiend": {
		blow = "claw",
		name = "Ash Fiend",
		icon = "imp_ash",
		faction = "cult",
		cls = "inf",
		sub = "demon",
		tier = 1,
		summoned = true,
		hp = 30.0, # Ruling 1b 45: 6 Fiend-Callers won 5/5 (mage_check), 30: 3/5
		dmg = 12.0,
		reach = 1.2,
		attack_time = 0.6,
		speed = 12.0,
		radius = 0.4,
		charge = 1.6,
		morale = 60.0,
		breaks = "crumble",
	},
	"bound_horror": {
		name = "Bound Horror",
		rig = "giant",
		icon = "imp_bound",
		faction = "cult",
		cls = "inf",
		sub = "demon",
		no_climb = true, # a giant: no ladder, wall-top or stair door (audit BUG-22)
		tier = 1,
		regiment = 1, # men in one regiment (Regiments.size_of; phase E Ruling 1)
		summoned = true,
		cleave = 3,
		hp = 1500.0,
		dmg = 50.0,
		reach = 2.4,
		attack_time = 1.4,
		speed = 9.0,
		armour = 1,
		pierce = 2,
		radius = 1.2, # the crowd grid's largest (BattleSim.CELL), as the Colossus; the model is 3.9 m tall
		charge = 2.4,
		morale = 100.0,
		breaks = "crumble",
	},
	"martyr_ram": {
		name = "Martyr Ram",
		attack_clip = "ram",
		icon = "engine_martyr",
		faction = "cult",
		cls = "siege",
		sub = "engine",
		tier = 1,
		engine = true,
		breaks_walls = true,
		ladder_work = 0.0,
		ranged_in = 0.25,
		hp = 300.0,
		dmg = 14000.0, # as the ram's: on a gate only
		reach = 2.0,
		attack_time = 3.0,
		speed = 3.5,
		armour = 2,
		upkeep = 15.0,
		food = 4.0,
		radius = 1.2,
		cost = 130,
		recruit = { building = "martyr_works", level = 1 },
		batch = 1,
	},
	# A siege structure, not a troop: nobody recruits it, it never moves and the sim keeps it out of every count and
	# group. BattleSetup.gate sets its hit points for a battle. ranged_in: arrows (ranged_in) and cavalry (cav_in) do this share of their damage to it.
	"gate": {
		name = "Gate",
		faction = "",
		cls = "structure",
		hp = 30000.0,
		dmg = 0.0,
		reach = 0.0,
		attack_time = 1.0,
		speed = 0.0,
		radius = CityLayouts.WALL_T / 2.0, # reaches the gate's outer face from its middle, so melee reaches it
		structure = true,
		ranged_in = 0.1,
		cav_in = 0.3,
	},
	# A siege tower: a structure like the gate that also shoots the nearest enemy within reach of its centre. It is in no
	# grid (only a Mangonel aims at it), no count, group or result; its hit points are CampaignData.BUILDINGS.towers.tower_hp
	# (BattleSim sets them; a broken one stops shooting). top: the height in metres its shots leave from.
	"tower": {
		name = "Tower",
		missile = "arrow",
		faction = "",
		cls = "structure",
		hp = 1.0,
		dmg = 20.0,
		reach = 90.0, # owner 2026-11-28: no bow outranges a tower (the Longbowman ties it)
		attack_time = 0.55,
		speed = 0.0,
		radius = 3.0,
		structure = true,
		top = 10.0,
	},
	# A wall section (phase 7 Task 14b): a structure like a tower that never shoots; only a Mangonel hits it
	# (BattleSim._engine_mark). Its hit points are CampaignData.BUILDINGS.wall.section_hp; broken, it is a breach.
	"section": {
		name = "Wall section",
		faction = "",
		cls = "structure",
		hp = 1.0,
		dmg = 0.0,
		reach = 0.0,
		attack_time = 1.0,
		speed = 0.0,
		radius = CityLayouts.WALL_T / 2.0, # a boulder lands within the wall's thickness of its middle
		structure = true,
	},
}

## Names of the game and the factions (owner's picks 2026-11-14, docs/decisions.md "Names and screens"). One place each.
const TITLE := "Ashen Banners"
## hero: the unit key of the faction's start hero (the Humans' Captain, "" = none yet: the Hollow Host's Task 2 champion
## comes from `heroes[0]`). heroes: the hero types it hires (phase D Part 2; data/game_data.gd has the types). campaign = false: quick battles only (campaign_factions; no faction has it now). recruits: the unit keys it hires (the building each needs is the unit's `recruit`).
## raise_key: the troop a `raise` unit of this faction turns the fallen into in battle (phase 8 Part 2; "" none).
## rivals: more factions of this kind on a generated map (Campaign.generated), each with its own invented name and colour; at
## least 2 a kind, so the largest map (6 factions) can hold every kind twice.
const FACTIONS := {
	"humans": {
		name = "The Lantern Holds",
		colour = Color("#3f5f9e"),
		hero = "hero",
		heroes = ["hero", "marshal", "ranger", "castellan"],
		recruits = [["recruit", "hunter"], ["squire"], ["lamp_sister", "chaplain"], ["ram", "mangonel"]],
		rivals = [
			{ name = "The Ember Throne", colour = Color("#c97a2b") },
			{ name = "The Ninefold Oath", colour = Color("#6a8f2f") },
		],
	},
	"dead": {
		town_style = "dead",
		name = "The Hollow Host",
		colour = Color("#a63a34"),
		hero = "", # Task 2 gives the start army a champion from heroes[0]; kept empty so Task 1 changes no campaign behaviour
		heroes = ["cairn_lord", "pale_herald", "grave_warden", "bone_reeve"],
		raise_key = "swarm", # its raisers turn the fallen into Ghouls (phase 8 Part 2; design Ruling 4)
		recruits = [["swarm", "shooter"], ["charger"], ["corpse_candle", "rot_cantor"], ["gravedigger", "bone_catapult"]],
		rivals = [
			{ name = "The Ashen Choir", colour = Color("#8a4b8f") },
			{ name = "The Pale Procession", colour = Color("#2f8f83") },
		],
	},
	"beasts": {
		town_style = "beasts",
		name = "The Briarhorn Kin",
		colour = Color("#8b6a3e"),
		hero = "brood_chief",
		heroes = ["brood_chief", "stone_seer", "howl_mother", "sky_reader"],
		recruits = [["brute", "war_hound"], ["centaur"], ["horn_caller"], ["colossus", "rock_thrower"]],
		rivals = [
			{ name = "The Redmaw Clan", colour = Color("#a4572f") },
			{ name = "The Stormhoof Herd", colour = Color("#4f7a52") },
		],
	},
	"cult": {
		town_style = "cult",
		name = "The Sallow Covenant",
		colour = Color("#7a6a9e"),
		hero = "pyre_marshal",
		heroes = ["pyre_marshal", "ash_prophet", "veil_mother", "chain_warden"],
		recruits = [["zealot", "slinger"], ["pyre_priest", "veiled_seer", "ember_mother"], ["fiend_caller", "horror_binder"], ["martyr_ram"]],
		rivals = [
			{ name = "The Cinder Vigil", colour = Color("#b8a23a") },
			{ name = "The Hollow Litany", colour = Color("#a34a6b") },
		],
	},
	"crown": { # note 72, docs/plans/sun-forged-crown.md
		town_style = "crown",
		name = "The Sun-Forged Crown",
		colour = Color("#d9a520"),
		hero = "captain_general",
		heroes = ["captain_general", "engine_master", "grand_lancer", "navigator"],
		recruits = [["pikeman", "musketeer"], ["pistoleer"], ["engineer", "powder_master"], ["ribauldequin", "great_cannon"]],
		rivals = [
			{ name = "The Bronze Meridian", colour = Color("#b5562b") },
			{ name = "The Salt Dominion", colour = Color("#2f8a86") },
		],
	},
}


## The folder of a faction kind's town kit under assets/models/city/ (`town_style` in its FACTIONS
## block; "" = the Humans' base kit, also for a neutral town, a ruin and an unknown kind). Phase 8 Part 5.
static func town_style(kind: String) -> String:
	return String(FACTIONS.get(kind, { }).get("town_style", ""))


## The FACTIONS a campaign may hold (the generator, the "You play" list, rivals): every one without `campaign = false`.
static func campaign_factions() -> Array[String]:
	var out: Array[String] = []
	for k: String in FACTIONS:
		if FACTIONS[k].get("campaign", true):
			out.append(k)
	return out


## Rock-paper-scissors (phase 7 Ruling 4): the key class beats every class in its list (x ADV, and x DISADV the other way).
## Same rule for every side. Mages and engines are soft targets that riders hunt; they beat nobody.
const BEATS := {
	"inf": ["cav"],
	"cav": ["rng", "mage", "siege"],
	"rng": ["inf"],
	"mage": [],
	"siege": [],
}
## Morale (phase 3, field battles without waves only; BattleSim.morale_on). Phase E Task 5: morale belongs to the band
## (the regiment): it starts at its troop's `morale` (MORALE.default if the block has none); the hero, structures and
## engines have none and never rout. A band loses casualty x its max over all the men it started with (each death its
## share), flank_hit / rear_hit per melee hit on one of its men from that side, charged when a charge bonus lands,
## (none of these when a called troop strikes: BattleSim._hit) impact_shock x the blow's impact weight and speed share (phase E Ruling 7), outnumber_rate per second times the share
## of its men with at least outnumber_min foes in their 3x3 crowd cells, outnumber_ratio times their friends there, and
## hero_fall when its hero dies. It recovers recover_rate per second while none of its men has a foe within calm_r, plus
## hero_aura_rate times the share of its men within hero_aura_radius of its living hero. Below waver_at of its max it
## wavers. At 0 the whole band routs at once: its men run rout_speed times their speed away from the nearest foe within
## rout_look (else to the arena edge nearest their side's start) and have fled at the edge. A routing band rallies at
## most once a battle (Amendment 1): after rally_time seconds with no foe within rally_safe of any of its men, with at
## least half the men it started with, at rally_at of its max. A band that breaks a second time, or with under half its
## men, is shattered: it runs off the field and never rallies. A rout spreads: every other band of its side with a man
## within ally_rout_r of the broken band's men loses ally_rout once, so one break can run along a line (the chain).
## loss_scale: every loss above (not the gains) is multiplied by it (owner, phase C: 0.65, 35 % calmer; phase 6: 0.95 so
## morale decides more battles, measured in docs/decisions.md "Battle pace 2"). A unit block with
## `breaks = "crumble"` (the Dead) does not run at 0: its band keeps its order and fights, but its men lose crumble_rate
## of their max hp per second until the band's morale is back above waver_at times its max; it neither spreads a rout
## nor takes one.
const MORALE := {
	default = 50.0,
	casualty = 2.4, # phase E Task 5 1.6, Task 11 2.4 (x loss_scale: losing every man it started with costs 0.91 x its max)
	ally_rout = 30.0, # phase E Task 5 12 (was 6 per man, with a floor at 15 %), Task 11 30 (= 12 x 0.95 / loss_scale, the spread Task 5 tuned): once per broken band near
	ally_rout_r = 8.0,
	flank_hit = 1.25, # phase E Task 5: per hit on any man of the band (2.5 per man before); a wrapped band still breaks in minutes
	rear_hit = 2.5, # phase E Task 5: as flank_hit (5.0 per man before)
	charged = 0.5, # phase E Task 5: per landing charge blow on the band (12 per man before); impact_shock carries the charge
	impact_shock = 2.0, # phase E Ruling 7 (starting 6): per impacting blow to the band hit, x impact weight x speed share
	outnumber_rate = 6.0,
	outnumber_min = 3,
	outnumber_ratio = 1.5,
	hero_fall = 20.0,
	recover_rate = 2.0,
	calm_r = 12.0,
	hero_aura_rate = 2.0,
	hero_aura_radius = 20.0,
	rout_speed = 1.3,
	rout_look = 30.0,
	rally_safe = 40.0, # Amendment 1
	rally_time = 10.0, # Amendment 1
	rally_at = 0.4,
	waver_at = 0.5,
	loss_scale = 0.38, # phase E Task 11 (0.95 before): the mirror ran 88 to 102 s; Ruling 12 wants 150 to 210 s
	crumble_rate = 0.04,
}
const ADV := 1.65 # damage multiplier with advantage
const DISADV := 0.7 # damage multiplier against your counter
## A hit's damage is multiplied by 1 - ARMOUR_STEP x max(0, the target's armour - the attacker's pierce), after the other factors.
const ARMOUR_STEP := 0.12
## The least a hit keeps of its damage however much armour is stacked (BUG-01: without it 9+ armour healed the target).
const ARMOUR_MIN_FACTOR := 0.2
## Fear and raising the fallen (phase 8 Part 2; first guesses, design Ruling 6). A unit block's `fear` is the morale a
## second (x MORALE.loss_scale, BUG-20) its band takes from each living foe band with a man within FEAR_RADIUS of one of its men; `undead` troops,
## called troops and engines feel none (design Ruling 5). A block's `raise` ({radius, max}) turns men of either side
## that die within `radius` of one of its band's men into a man of its side's `raise_key` troop: RAISE_DELAY seconds
## later, with RAISE_CHANCE, at most `max` a battle a band. The view draws RAISE_COLOUR at the spot.
const FEAR_RADIUS := 12.0
const RAISE_DELAY := 2.0
const RAISE_CHANCE := 0.5
const RAISE_COLOUR := Color(0.62, 0.72, 0.58)


## What a hit keeps of its damage against `armour` by an attacker with `pierce`: 1 - ARMOUR_STEP per point of armour
## above the pierce, exactly 1 at none, never below ARMOUR_MIN_FACTOR (floats: AutoResolve passes a side's mean pierce).
## Used by Combat and AutoResolve.
static func armour_factor(armour: float, pierce: float) -> float:
	return maxf(ARMOUR_MIN_FACTOR, 1.0 - ARMOUR_STEP * maxf(0.0, armour - pierce))


## True when a unit of data block `d` feels no fear (phase 8 Part 2, design Ruling 5): an undead troop, a called troop
## or an engine. The sim reads it in _fear_step.
static func fear_immune(d: Dictionary) -> bool:
	return d.get("undead", false) or d.get("summoned", false) or d.get("engine", false) or d.get("machine", false)


## The classes whose CLASSES `place` is `place`, in CLASSES order.
static func class_of_place(place: String) -> Array[String]:
	var out: Array[String] = []
	for c: String in CLASSES:
		if CLASSES[c].place == place:
			out.append(c)
	return out


## The CLASSES `place` of class `cls`; "" for the hero, a structure or anything else.
static func place_of(cls: String) -> String:
	return CLASSES[cls].place if CLASSES.has(cls) else ""


## The classes with the true CLASSES field `field` (every class for ""), then `extra`; read-only.
static func _classes_with(field: String, extra := []) -> Array:
	var out := []
	for c: String in CLASSES:
		if field == "" or CLASSES[c].get(field, false):
			out.append(c)
	out.append_array(extra)
	out.make_read_only()
	return out


## Class to its CLASSES `field`; read-only.
static func _by_class(field: String) -> Dictionary:
	var out := { }
	for c: String in CLASSES:
		out[c] = CLASSES[c][field]
	out.make_read_only()
	return out


static func _group_names() -> Dictionary:
	var out := _by_class("name").duplicate()
	out["all"] = "All groups"
	out.make_read_only()
	return out


## A melee unit that ran at least CHARGE_RUN metres without stopping, and has not hit anything for CHARGE_REST seconds,
## charges: its first hit does 1 + (charge - 1) x BATTLE_PACE x CHARGE_MIGHT times the damage, so the charge's extra takes the same share
## of a target as it did before the battle pace. The rest keeps it to a fresh charge: a unit that hits, runs a few metres
## to its next foe and hits again has none (in a fight BATTLE_PACE times longer there would be that many more re-charges),
## a rider that pulls out of the fight and comes back has one.
const CHARGE_RUN := 6.0
const CHARGE_REST := 3.0
const CHARGE_MIGHT := 1.15 # times the extra of a charge blow, the impact too (owner note 65: a little stronger, about 15 %)
## Facing: where a melee hit lands, by d = (target facing . direction from the target to the attacker). d > FLANK_COS
## (within 60 degrees of its front) is a front hit, d < REAR_COS (more than 120 degrees round) a rear hit, else a flank
## hit. A flank hit does FLANK_DMG times the damage, a rear hit REAR_DMG. Arrows and hits on structures are always front.
const FLANK_COS := 0.5
const REAR_COS := -0.5
const FLANK_DMG := 1.325
const REAR_DMG := 1.65
## A unit with reach >= this is ranged.
const RANGED_REACH := 5.0

## What a shot looks like in flight (phase 10 Part 1, view/missiles.gd, one MultiMeshInstance3D per kind): clip = the ANIM clip its shooter plays (the shooter's `attack_clip`; none = the man's own), speed in m/s, arc = lift
## as a share of the shot's length up to arc_max metres, length and radius of the model in metres, colour, stick = seconds a landed
## one stays in the ground (0 = vanishes), scatter = metres round the target a landing spreads (view only, the sim has no misses),
## glow = it shines by itself, rise = metres above SHOT_HEIGHT it starts (a staff's head).
const MISSILES := {
	arrow = { loose = "bow", lands = "arrow_hit", clip = "shoot", speed = 70.0, arc = 0.12, arc_max = 8.0, length = 1.2, radius = 0.022, colour = Color("#8a6a42"), vanes = Color("#efe9da"), stick = 6.0, scatter = 1.2 },
	bolt = { loose = "crossbow", lands = "arrow_hit", clip = "crossbow", speed = 85.0, arc = 0.06, arc_max = 4.0, length = 0.75, radius = 0.028, colour = Color("#7a5c3a"), vanes = Color("#c9b98f"), stick = 6.0, scatter = 0.8 },
	hex = { loose = "hex", lands = "hex_hit", clip = "hex", speed = 55.0, arc = 0.05, arc_max = 3.0, length = 0.36, radius = 0.18, colour = Color("#a8e63a"), glow = true, rise = 1.3, stick = 0.0, scatter = 0.0 }, # the Hexer's, from the head of the staff
	javelin = { loose = "throw", lands = "arrow_hit", clip = "throw", speed = 45.0, arc = 0.15, arc_max = 6.0, length = 2.0, radius = 0.026, colour = Color("#8a6a42"), head = Color("#d9cfae"), binding = Color("#6b4a30"), stick = 8.0, scatter = 1.0 },
	sling_stone = { loose = "throw", lands = "shield", clip = "throw", speed = 60.0, arc = 0.1, arc_max = 6.0, length = 0.18, radius = 0.07, colour = Color("#9a958a"), stick = 0.0, scatter = 1.0 },
	stone = { loose = "catapult", lands = "boulder", speed = 35.0, arc = 0.35, arc_max = 25.0, length = 0.9, radius = 0.45, colour = Color("#7f7a70"), stick = 0.0, scatter = 0.0 },
	ball = { loose = "musket", lands = "arrow_hit", clip = "musket", rise = 0.4, speed = 160.0, arc = 0.0, arc_max = 0.0, length = 0.5, radius = 0.05, colour = Color("#ffd98a"), glow = true, stick = 0.0, scatter = 0.6 }, # a lead ball: a streak of light, gone at once
	cannonball = { loose = "volley", lands = "boulder", speed = 110.0, arc = 0.04, arc_max = 4.0, length = 0.3, radius = 0.16, colour = Color("#2c2a28"), stick = 0.0, scatter = 0.0 },
	grenade = { loose = "throw", lands = "musket", clip = "grenade", speed = 22.0, arc = 0.3, arc_max = 7.0, length = 0.2, radius = 0.1, colour = Color("#2c2a28"), stick = 0.0, scatter = 0.8 }, # bursts where it lands (BattleView)
	rock = { loose = "throw", lands = "boulder", speed = 30.0, arc = 0.4, arc_max = 30.0, length = 1.4, radius = 0.7, colour = Color("#6e6558"), stick = 0.0, scatter = 0.0 },
	bone_load = { loose = "catapult", lands = "boulder", speed = 33.0, arc = 0.35, arc_max = 25.0, length = 1.0, radius = 0.4, colour = Color("#d9d3bf"), stick = 0.0, scatter = 0.0 },
}
## Animation clips (phase 10 Part 2, view/unit_renderer.gd and view/team_colour_mm.gdshader): a model's vertices carry a part
## id (PARTS, tagged by tools/blender/units.py) and the vertex shader swings each part round its joint. Per clip: id (1 up,
## 0 = none; at most ANIM_MAX_CLIPS), rig (what it moves), length (s), loop (else plays once), lean (degrees the whole body tips
## forward, backward when negative; a once clip tips it by a hump of the clip), stride (metres of ground per loop: the loop
## runs at speed / stride, so feet do not skate; none = real time), swings = { part: [amplitude in degrees, phase in turns,
## cycles per clip (default 1), metres the part slides forward at the same beat (default 0)] }: a part's angle is amplitude x sin(turn x (u x cycles + phase)), u = 0..1 along the clip,
## `bob` = [metres, cycles per clip, phase] (the whole model rises and falls), `then` (a one-shot's follow-up clip), `rig`. Forward (towards the model's +Z) is positive; an arm that hangs swings forward-up, one that starts raised (the slinger's) forward-down when negative. A half cycle (0.5) is one hump and back; one cycle swings positive first, then negative.
## `keys` = { part or "body": [[u, ...], ...] }: poses at points of the clip, eased from one to the next and added to the
## swings; before the first and after the last key the pose is rest (0) at u = 0 and 1. A part's key is [u, pitch, sweep, slide,
## bend]: degrees forward, degrees across the body (from the right; the right arm winds up with a negative one), metres
## forward, degrees the knee folds. The body's is [u, lean, twist, bow, rise]: the whole model about its feet, then what is
## above the hips turned (right shoulder forward) and bent forward, degrees, and metres up. Trailing zeros may be left out.
## `string` and `load` (a bowstring, and what leaves at the shot: arrow, bolt, javelin, stone) take [u, metres up, across to the left,
## forward, over 0.5 = gone]; `hand_r` the same three for the hand of an arm with an elbow (`arm` names it, ARMS); `weapon` (what hangs in the fist: a
## sling, a javelin) [u, pitch, sweep]. A clip whose `arm` has a `shaft` (ARMS: spear, pole, great, flail) is led by the weapon: `hand_r` [u, metres up,
## left, forward] moves the right fist, `pole` [u, degrees up, to the left, rolled] turns the shaft in it, `grip_l` [u, metres] slides the left hand along the
## shaft, `ball` [u, degrees forward and up from hanging, to the left] swings a flail's chain, `hand_l` [u, metres up, left and forward of the left shoulder, 1] takes the left hand off the weapon (0 = on it).
## `spare` [u, degrees up from level, to the left] = the arrow or bolt in the fetching hand, seen from the first of these keys to the last. And `whirl` = the full turns it makes before that. `aim` = the clip that leads up to this shot
## and ends as it leaves (UnitRenderer._aim); the shot's own clip starts where that one ends.
## `land` = where along the clip a blow strikes home (its sound is timed to it, UnitRenderer.struck).
## `alts` = other clips for the same blow, a man goes round them; `hold` = the end pose stays (a fall); `rest` = only while standing.
const PARTS := {
	body = 0, leg_l = 1, leg_r = 2, arm_l = 3, arm_r = 4, mount_fl = 5, mount_fr = 6, mount_bl = 7, mount_br = 8,
	neck = 9, engine_arm = 10, wheel = 11, string = 12, load = 13, fore_r = 14, upper_r = 15, pole = 16, fore_l = 17, upper_l = 18, ball = 19, hand_r = 20, weapon = 21, spare = 22, spare_at = 23,
}
## The right arm with an elbow that a clip's `hand_r` keys lead (tools/blender/units.py arm(elbow=True), the clip names it by `arm`):
## where the shoulder and the hand stand in the model (metres left, up and forward), the lengths of its two halves and the side the
## elbow goes to.
const ARMS := {
	bow = { shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(0.161, 1.255, 0.406), upper = 0.32, fore = 0.30, elbow = Vector3(-0.3, 0, -0.3) },
	sling = { shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(-0.28, 1.02, 0.22), upper = 0.30, fore = 0.28, elbow = Vector3(-0.3, -0.2, -0.6) },
	javelin = { shoulder = Vector3(-0.28, 1.4, 0), hand = Vector3(-0.24, 1.66, -0.06), upper = 0.30, fore = 0.28, elbow = Vector3(-0.3, -0.2, -0.6) },
	# A weapon that leads its arms (tools/blender/units.py wield, UnitRenderer.wield): `shaft` = degrees it points above level and to the left
	# at rest, `left` = the other arm, whose hand holds the shaft `apart` metres ahead of the right one (negative: behind it). At rest is on guard.
	spear = { shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(-0.29, 1.04, 0.06), upper = 0.30, fore = 0.28, elbow = Vector3(-0.3, -0.4, -1), shaft = Vector2(38, 3) },
	pole = {
		shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(-0.2, 1.03, 0.08), upper = 0.30, fore = 0.28, elbow = Vector3(-0.6, -0.6, -0.6), shaft = Vector2(42, 20),
		apart = 0.42, left = { shoulder = Vector3(0.25, 1.4, 0), upper = 0.30, fore = 0.28, elbow = Vector3(0.6, -0.8, 0) },
	},
	great = {
		shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(-0.08, 1.14, 0.3), upper = 0.31, fore = 0.29, elbow = Vector3(-0.6, -0.8, -0.3), shaft = Vector2(68, -8),
		apart = -0.17, left = { shoulder = Vector3(0.25, 1.4, 0), upper = 0.31, fore = 0.29, elbow = Vector3(0.6, -0.8, -0.3) },
	},
	crossbow = {
		shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(-0.12, 1.32, 0.16), upper = 0.30, fore = 0.28, elbow = Vector3(-0.8, -0.6, 0), shaft = Vector2(0, 0),
		apart = 0.26, left = { shoulder = Vector3(0.25, 1.4, 0), upper = 0.30, fore = 0.28, elbow = Vector3(0.4, -1, 0) },
	},
	flail = { shoulder = Vector3(-0.25, 1.4, 0), hand = Vector3(-0.34, 1.12, 0.2), upper = 0.30, fore = 0.28, elbow = Vector3(-0.6, -0.4, -0.6), shaft = Vector2(50, -15) },
}
# A bow is drawn, then loosed: the same for a man and a centaur. The trunk turns side on and the bow comes up by the 35 and 40 degrees
# the models hold it lowered (AIM_YAW, AIM_LOW); string, arrow and hand go back 0.46 m together.
const BOW_DRAW := {
	arm_l = [[0.0], [0.35, 40], [1.0, 40]], body = [[0.0], [0.35, 0, -35], [0.8, -1, -35, -3], [1.0, -1, -35, -3]],
	string = [[0.35], [0.8, 0.24, -0.26, -0.29], [1.0, 0.24, -0.26, -0.29]], load = [[0.35], [0.8, 0.24, -0.26, -0.29], [1.0, 0.24, -0.26, -0.29]],
	hand_r = [[0.0], [0.35, 0.29], [0.8, 0.29, -0.26, -0.38], [1.0, 0.29, -0.26, -0.38]],
	leg_l = [[0.0], [0.35, 10, 0, 0, 6], [1.0, 10, 0, 0, 6]], leg_r = [[0.0], [0.35, -8, 0, 0, 4], [1.0, -8, 0, 0, 4]],
}
const BOW_LOOSE := { # the string snaps back, the hand flies off it, goes up over the shoulder and down on the arrows, draws one up out of the quiver and brings it round to the string
	arm_l = [[0.0, 40], [0.14, 42], [0.34, 6], [0.55, -4], [0.8]], body = [[0.0, -1, -35, -3], [0.14, -1, -37, -4], [0.36, 0, 2, 2], [0.54, 0, 2, -4], [0.8]],
	string = [[0.0, 0.24, -0.26, -0.29], [0.03]], load = [[0.0, 0.24, -0.26, -0.29], [0.03, 0, 0, 0, 1], [0.78, 0, 0, 0, 1], [0.8]],
	hand_r = [[0.0, 0.29, -0.26, -0.38], [0.06, 0.26, -0.44, -0.43], [0.14, 0.4, -0.48, -0.36], [0.26, 0.62, -0.42, -0.38], [0.32, 0.56, -0.34, -0.56], [0.4, 0.37, -0.31, -0.6], [0.54, 0.69, -0.42, -0.6], [0.64, 0.6, -0.44, -0.2], [0.8]],
	spare = [[0.4, -69, 30], [0.54, -69, 30], [0.64, -20, -30], [0.79, 0, 0]],
	leg_l = [[0.0, 10, 0, 0, 6], [0.2, 10, 0, 0, 6], [0.5]], leg_r = [[0.0, -8, 0, 0, 4], [0.2, -8, 0, 0, 4], [0.5]],
}
## The winners at a battle's end and on the victory screen (UnitRenderer.cheer): loops that take the place of the idle clips,
## in the winners' clip texture only. Keys as in ANIM, the first and last alike; `length` divides the idle clip's. `arm_r`
## swings a plain weapon arm, `hand_r` and `pole` lift a weapon that leads its arms (spear, pole, great, flail, bow, sling,
## crossbow, javelin).
const CHEER := {
	idle = {
		length = 1.2, bob = [0.1, 1.0, 0.75],
		keys = {
			arm_r = [[0.0, 115, -8], [0.45, 165, -12], [1.0, 115, -8]], arm_l = [[0.0, 60, -20], [0.45, 150, -35], [1.0, 60, -20]],
			hand_r = [[0.0, 0.4, -0.05, -0.05], [0.45, 0.72, -0.08, 0.04], [1.0, 0.4, -0.05, -0.05]], pole = [[0.0, 34, 0], [0.45, 48, 0], [1.0, 34, 0]],
			body = [[0.0, -2], [0.45, -7, 0, -8], [1.0, -2]], leg_l = [[0.0, 6, 0, 0, 20], [0.45, 4], [1.0, 6, 0, 0, 20]], leg_r = [[0.0, -6, 0, 0, 20], [0.45, -3], [1.0, -6, 0, 0, 20]],
			load = [[0.0, 0, 0, 0, 1], [1.0, 0, 0, 0, 1]],
		},
	},
	mount_idle = { # the riders raise their arms, the mounts toss their heads and paw
		length = 1.4, bob = [0.06, 1.0, 0.75],
		keys = {
			arm_r = [[0.0, 110, -10], [0.45, 165, -12], [1.0, 110, -10]], arm_l = [[0.0, 25], [0.45, 55, -15], [1.0, 25]],
			hand_r = [[0.0, 0.35, -0.05, 0], [0.45, 0.65, -0.08, 0.05], [1.0, 0.35, -0.05, 0]], pole = [[0.0, 30, 0], [0.45, 45, 0], [1.0, 30, 0]],
			neck = [[0.0, 0], [0.3, -14], [0.65, 8], [1.0, 0]], mount_fl = [[0.0], [0.3, 38, 0, 0, 70], [0.55], [1.0]], mount_fr = [[0.0], [0.55], [0.75, 30, 0, 0, 60], [1.0]],
			load = [[0.0, 0, 0, 0, 1], [1.0, 0, 0, 0, 1]],
		},
	},
	giant_idle = {
		length = 1.5, bob = [0.14, 1.0, 0.75],
		keys = {
			arm_r = [[0.0, 95, -10], [0.45, 155, -15], [1.0, 95, -10]], arm_l = [[0.0, 95, 10], [0.45, 155, 15], [1.0, 95, 10]],
			body = [[0.0, -2], [0.45, -8, 0, -6], [1.0, -2]],
		},
	},
}
const CLIP_PAGE := 64 # the shader packs a clip id in 6 bits: ids 1 to 63 are one page, 65 to 127 the next; all clips of a rig are on one (clip_page)
const ANIM_MAX_CLIPS := 128
const ANIM := {
	idle = { # breathing, the weight from foot to foot, a look to each side
		id = 1, rig = "man", length = 6.0, loop = true, bob = [0.012, 2.0, 0.0], swings = { arm_l = [3.0, 0.0, 2.0], arm_r = [3.0, 0.5, 2.0] },
		keys = {
			body = [[0.15, 0, 10, 2], [0.3, 0, 10, 0], [0.5, 0, -14, 3], [0.7, 0, -12, 0], [0.85, 0, 0, 5]],
			leg_l = [[0.2, 4, 0, 0, 10], [0.4]], leg_r = [[0.5], [0.65, 4, 0, 0, 10], [0.8]], arm_r = [[0.75], [0.85, 14], [0.95]],
		},
	},
	# The men and giants are modelled in a stance, the left foot about 8 degrees forward and the right as far back: a gait turns both
	# legs by that much the other way, or one step comes out long and the next short.
	walk = {
		id = 2, rig = "man", length = 1.0, loop = true, stride = 4.0, lean = 3.0, bob = [0.04, 2.0, 0.25],
		swings = { leg_l = [32.0, 0.0], leg_r = [32.0, 0.5], arm_l = [22.0, 0.5], arm_r = [22.0, 0.0] },
		keys = {
			leg_l = [[0.0, -8], [0.6, -8, 0, 0, 8], [0.88, -8, 0, 0, 48], [1.0, -8]],
			leg_r = [[0.0, 8], [0.1, 8, 0, 0, 8], [0.38, 8, 0, 0, 48], [0.55, 8], [1.0, 8]],
			body = [[0.25, 0, -8, 2], [0.75, 0, 8, 2]], load = [[0.0, 0, 0, 0, 1], [1.0, 0, 0, 0, 1]], # no arrow lies on the string of a man on the march
		},
	},
	run = {
		id = 3, rig = "man", length = 0.7, loop = true, stride = 6.5, lean = 8.0, bob = [0.10, 2.0, 0.25],
		swings = { leg_l = [55.0, 0.0], leg_r = [55.0, 0.5], arm_l = [45.0, 0.5], arm_r = [35.0, 0.0] },
		keys = {
			leg_l = [[0.0, -8, 0, 0, 35], [0.2, -8, 0, 0, 10], [0.6, -8, 0, 0, 20], [0.85, -8, 0, 0, 95], [1.0, -8, 0, 0, 35]],
			leg_r = [[0.0, 8, 0, 0, 14], [0.1, 8, 0, 0, 20], [0.35, 8, 0, 0, 95], [0.5, 8, 0, 0, 35], [0.7, 8, 0, 0, 10], [1.0, 8, 0, 0, 14]],
			body = [[0.0, 0, 0, 8], [0.25, 0, -14, 10], [0.5, 0, 0, 8], [0.75, 0, 14, 10], [1.0, 0, 0, 8]], load = [[0.0, 0, 0, 0, 1], [1.0, 0, 0, 0, 1]],
		},
	},
	# Blows (owner 2026-12-22: the weapon must visibly move from the battle camera, 10 to 25 m up). A slide moves the whole arm and
	# its weapon forward (the shoulder stays), so a spear thrust really pushes the point out; a chop raises the arm high and brings it
	# down again, the body leans into it.
	strike = { # over the head and down, a step into it
		id = 4, rig = "man", length = 0.55, land = 0.48, loop = false, then = "guard", alts = ["strike_2", "strike_3"], swings = {},
		keys = {
			arm_r = [[0.26, 125, -20, -0.05], [0.48, -35, 18, 0.2], [0.65, -28, 14, 0.12]], arm_l = [[0.26, 30, 0, 0.1], [0.48, -30, 0, -0.1]],
			body = [[0.26, -4, -22, -10, 0.03], [0.48, 5, 26, 24, -0.06], [0.65, 4, 20, 18, -0.05]],
			leg_l = [[0.26, 14, 0, 0, 25], [0.48, 28, 0, 0, 22], [0.7, 24, 0, 0, 20]], leg_r = [[0.48, -20, 0, 0, 14], [0.7, -16, 0, 0, 12]],
		},
	},
	strike_2 = { # a wide cut from the right
		id = 31, rig = "man", length = 0.55, land = 0.5, loop = false, then = "guard", swings = {},
		keys = {
			arm_r = [[0.26, 28, -80, -0.05], [0.4, -34, -45, 0.05], [0.5, -40, 15, 0.15], [0.62, -34, 78, 0.1], [0.72, -26, 70, 0.08]], arm_l = [[0.26, 20, 0, 0.15], [0.5, -25, 0, -0.1]],
			body = [[0.26, -2, -38, 0, 0.0], [0.5, 4, 42, 14, -0.06], [0.66, 3, 34, 12, -0.05]],
			leg_l = [[0.5, 22, 0, 0, 24]], leg_r = [[0.26, -8, 0, 0, 20], [0.5, -20, 0, 0, 16]],
		},
	},
	strike_3 = { # back again from the left, rising
		id = 32, rig = "man", length = 0.5, land = 0.52, loop = false, then = "guard", swings = {},
		keys = {
			arm_r = [[0.28, -46, 72, 0.05], [0.42, -34, 30, 0.12], [0.52, 6, -10, 0.15], [0.66, 78, -58, 0.1], [0.74, 66, -48, 0.08]], arm_l = [[0.28, 25, 0, 0.1], [0.52, 10]],
			body = [[0.28, 2, 34, 16, -0.07], [0.52, 2, -30, -4, 0.02]],
			leg_l = [[0.28, 16, 0, 0, 34], [0.52, 20, 0, 0, 12]], leg_r = [[0.28, -10, 0, 0, 30], [0.52, -18, 0, 0, 8]],
		},
	},
	guard = { # between two blows: knees bent, weapon up, swaying
		id = 33, rig = "man", length = 1.6, loop = false, rest = true, swings = {},
		keys = {
			arm_r = [[0.12, 24, -8, 0.05], [0.45, 30, -4, 0.02], [0.8, 22, -8, 0.05]], arm_l = [[0.12, 22, 0, 0.12], [0.8, 20, 0, 0.12]],
			body = [[0.12, 0, -10, 12, -0.05], [0.45, 0, -4, 9, -0.03], [0.8, 0, -12, 12, -0.05]],
			leg_l = [[0.12, 20, 0, 0, 24], [0.8, 20, 0, 0, 24]], leg_r = [[0.12, -12, 0, 0, 16], [0.8, -12, 0, 0, 16]],
		},
	},
	block = { # the shield goes up against the blow
		id = 34, rig = "man", length = 0.45, loop = false, then = "guard", alts = ["block_2"], swings = {},
		keys = {
			arm_l = [[0.2, 62, -14, 0.22], [0.55, 55, -10, 0.12]], arm_r = [[0.2, -20, -20, -0.1], [0.55, -14, -14, -0.08]],
			body = [[0.2, -5, 26, 14, -0.1], [0.4, -9, 20, 6, -0.08]],
			leg_l = [[0.2, 18, 0, 0, 36]], leg_r = [[0.2, -14, 0, 0, 34], [0.5, -22, 0, 0, 20]],
		},
	},
	block_2 = { # swept aside with the shield
		id = 35, rig = "man", length = 0.45, loop = false, then = "guard", swings = {},
		keys = {
			arm_l = [[0.18, 30, 25, 0.15], [0.45, 40, -45, 0.15]], arm_r = [[0.45, 20, -30, 0.0]],
			body = [[0.18, 0, -14, 8, -0.06], [0.45, -4, 30, 4, -0.04]], leg_l = [[0.3, 14, 0, 0, 26]], leg_r = [[0.3, -14, 0, 0, 24]],
		},
	},
	flinch_2 = { # doubled over
		id = 36, rig = "man", length = 0.45, loop = false, swings = {},
		keys = {
			arm_l = [[0.25, 40, -30, 0.05]], arm_r = [[0.25, 20, 25, 0.0]], body = [[0.25, 0, 22, 34, -0.1], [0.5, 0, 14, 20, -0.06]],
			leg_l = [[0.25, 16, 0, 0, 40]], leg_r = [[0.25, 6, 0, 0, 36]],
		},
	},
	die = { # the knees give, the arms fly; the renderer lays the body down in a direction of its own
		id = 37, rig = "man", length = 0.5, loop = false, hold = true, alts = ["die_2"], swings = {},
		keys = {
			arm_l = [[0.35, 95, -40], [1.0, 130, -60]], arm_r = [[0.35, 80, -50], [1.0, 120, -80]],
			body = [[0.35, 0, 18, -16, -0.05], [1.0, 0, 24, -10]], leg_l = [[0.35, 20, 0, 0, 40], [1.0, 26, 0, 0, 50]], leg_r = [[0.35, 0, 0, 0, 30], [1.0, -6, 0, 0, 12]],
		},
	},
	die_2 = { # curled round the wound
		id = 38, rig = "man", length = 0.5, loop = false, hold = true, swings = {},
		keys = {
			arm_l = [[0.4, 45, -45], [1.0, 30, -50]], arm_r = [[0.4, 35, 45], [1.0, 25, 50]],
			body = [[0.4, 0, -24, 40, -0.08], [1.0, 0, -20, 34]], leg_l = [[0.4, 40, 0, 0, 70], [1.0, 55, 0, 0, 80]], leg_r = [[0.4, 24, 0, 0, 60], [1.0, 34, 0, 0, 70]],
		},
	},
	thrust = { # drawn back past the hip, then driven home level with the whole body, the shield before it
		id = 5, rig = "man", length = 0.7, land = 0.42, loop = false, then = "guard", alts = ["thrust_2"], arm = "spear", swings = {},
		keys = {
			hand_r = [[0.24, 0.06, -0.02, -0.26], [0.42, 0.2, 0.06, 0.42], [0.56, 0.18, 0.06, 0.36], [0.85, 0.02, 0, -0.04]], pole = [[0.24, -30, 0], [0.42, -18, 4], [0.56, -20, 4], [0.85, -6]],
			arm_l = [[0.24, 12, 0, 0.0], [0.42, 6, -14, 0.04], [0.6, 6, -10, 0.04]],
			body = [[0.24, -4, -26, -4, -0.02], [0.42, 8, 24, 14, -0.12], [0.56, 7, 20, 12, -0.11]],
			leg_l = [[0.24, 8, 0, 0, 20], [0.42, 36, 0, 0, 40], [0.6, 34, 0, 0, 38]], leg_r = [[0.24, -4, 0, 0, 18], [0.42, -30, 0, 0, 2], [0.6, -28, 0, 0, 2]],
		},
	},
	thrust_2 = { # the fist up beside the ear, the point down over the shield
		id = 39, rig = "man", length = 0.75, land = 0.46, loop = false, then = "guard", arm = "spear", swings = {},
		keys = {
			hand_r = [[0.28, 0.6, -0.08, -0.16], [0.46, 0.46, 0.08, 0.4], [0.6, 0.42, 0.08, 0.34]], pole = [[0.28, -36, 4], [0.46, -28, 6], [0.6, -28, 6], [0.85, -10]],
			arm_l = [[0.28, 16, 0, 0.02], [0.46, 5, -10, 0.02]],
			body = [[0.28, -5, -24, -8, 0.03], [0.46, 6, 24, 18, -0.07], [0.6, 5, 20, 16, -0.06]],
			leg_l = [[0.28, 6, 0, 0, 16], [0.46, 28, 0, 0, 26], [0.6, 26, 0, 0, 26]], leg_r = [[0.46, -24, 0, 0, 6], [0.6, -22, 0, 0, 6]],
		},
	},
	# Two hands on a pole: halberd, hook, spade, long axe (docs/refs/weapon-animation-reference.md: the feet, the hips, then the weapon).
	chop = { # up over the head, the rear foot thrown back as it comes down
		id = 57, rig = "man", length = 0.85, land = 0.47, loop = false, then = "guard", alts = ["chop_2", "push"], arm = "pole", swings = {},
		keys = {
			hand_r = [[0.28, 0.4, 0.06, 0.02], [0.47, 0.2, 0.12, 0.14], [0.6, 0.16, 0.12, 0.12]], pole = [[0.28, 62, -14], [0.47, -62, -16], [0.6, -66, -16], [0.82, -10]],
			grip_l = [[0.28, -0.16], [0.47, -0.08], [0.6, -0.08]],
			body = [[0.28, -4, -14, -10, 0.03], [0.47, 7, 14, 30, -0.1], [0.6, 6, 12, 28, -0.1]],
			leg_l = [[0.28, 14, 0, 0, 22], [0.47, 32, 0, 0, 34], [0.65, 30, 0, 0, 32]], leg_r = [[0.28, 4, 0, 0, 10], [0.47, -32, 0, 0, 6], [0.65, -30, 0, 0, 6]],
		},
	},
	chop_2 = { # a level sweep from the right
		id = 58, rig = "man", length = 0.85, land = 0.48, loop = false, then = "guard", arm = "pole", swings = {},
		keys = {
			hand_r = [[0.28, 0.16, 0.06, 0.02], [0.48, 0.16, 0.12, 0.14], [0.62, 0.14, 0.14, 0.12]], pole = [[0.28, -4, -38, 60], [0.48, -26, 10, 80], [0.62, -28, 34, 80], [0.85, -10, 8]],
			grip_l = [[0.28, -0.1], [0.62, -0.06]],
			body = [[0.28, -2, -40, 2, -0.02], [0.48, 5, 24, 14, -0.08], [0.62, 4, 40, 14, -0.08]],
			leg_l = [[0.48, 26, 0, 0, 26], [0.65, 26, 0, 0, 26]], leg_r = [[0.28, -6, 0, 0, 22], [0.48, -22, 0, 0, 12], [0.65, -22, 0, 0, 12]],
		},
	},
	push = { # both hands drive the point forward, the shaft level
		id = 59, rig = "man", length = 0.75, land = 0.44, loop = false, then = "guard", arm = "pole", swings = {},
		keys = {
			hand_r = [[0.26, 0.1, -0.04, -0.2], [0.44, 0.2, 0.1, 0.16], [0.58, 0.18, 0.1, 0.12]], pole = [[0.26, -38, -12], [0.44, -22, -18], [0.58, -24, -18]],
			body = [[0.26, -4, -22, 0, -0.02], [0.44, 9, 20, 12, -0.12], [0.58, 8, 18, 12, -0.11]],
			leg_l = [[0.26, 6, 0, 0, 20], [0.44, 36, 0, 0, 38], [0.6, 34, 0, 0, 36]], leg_r = [[0.44, -30, 0, 0, 2], [0.6, -28, 0, 0, 2]],
		},
	},
	cleave = { # a great sword from behind the head
		id = 60, rig = "man", length = 0.65, land = 0.48, loop = false, then = "guard", alts = ["cleave_2"], arm = "great", swings = {},
		keys = {
			hand_r = [[0.28, 0.46, 0.0, -0.2], [0.48, 0.04, 0.04, 0.16], [0.62, -0.06, 0.04, 0.12]], pole = [[0.28, 66, 0], [0.48, -72, 8], [0.62, -92, 8], [0.84, -20]],
			body = [[0.28, -5, -12, -12, 0.04], [0.48, 6, 10, 24, -0.08], [0.62, 6, 8, 26, -0.09]],
			leg_l = [[0.28, 12, 0, 0, 20], [0.48, 32, 0, 0, 32], [0.65, 30, 0, 0, 30]], leg_r = [[0.48, -28, 0, 0, 8], [0.65, -26, 0, 0, 8]],
		},
	},
	cleave_2 = { # round from the right shoulder, level through the foe
		id = 61, rig = "man", length = 0.65, land = 0.48, loop = false, then = "guard", arm = "great", swings = {},
		keys = {
			hand_r = [[0.28, 0.22, -0.16, -0.14], [0.48, 0.06, 0.02, 0.16], [0.64, 0.08, 0.16, 0.04]], pole = [[0.28, -10, -80, 60], [0.48, -66, 0, 90], [0.64, -58, 70, 90], [0.86, -10, 20]],
			body = [[0.28, -2, -38, 0, 0.0], [0.48, 5, 20, 14, -0.07], [0.64, 4, 42, 12, -0.06]],
			leg_l = [[0.48, 26, 0, 0, 26], [0.65, 26, 0, 0, 26]], leg_r = [[0.28, -6, 0, 0, 20], [0.48, -22, 0, 0, 14], [0.65, -20, 0, 0, 14]],
		},
	},
	# A flail: the whole body whips round and folds down over the front leg; the ball comes a quarter of the blow behind the hand.
	lash = {
		id = 62, rig = "man", length = 0.95, land = 0.55, loop = false, then = "guard", alts = ["lash_2"], arm = "flail", swings = {},
		keys = {
			hand_r = [[0.16, 0.1, -0.1, -0.35], [0.34, 0.76, 0.06, -0.24], [0.5, 0.16, 0.1, 0.26], [0.64, -0.1, 0.14, 0.12], [0.85, -0.06, 0, 0]],
			pole = [[0.16, -10, -60], [0.34, 80, 10], [0.5, -40, 15], [0.64, -80, 20], [0.85, -20]],
			ball = [[0.16, -20], [0.3, -70], [0.42, -170], [0.55, -280], [0.68, -345], [0.8, -385], [0.92, -350], [1.0, -360]],
			arm_l = [[0.16, 40, 10], [0.34, 50, -10, 0.1], [0.55, -30, 0, -0.1], [0.75, -10]],
			body = [[0.16, 0, -34, 4, -0.06], [0.34, -6, -20, -14, 0.05], [0.55, 9, 30, 34, -0.14], [0.68, 8, 34, 36, -0.15], [0.85, 2, 8, 12, -0.05]],
			leg_l = [[0.16, 4, 0, 0, 26], [0.34, 18, 0, 0, 12], [0.55, 36, 0, 0, 44], [0.7, 34, 0, 0, 44]], leg_r = [[0.16, -4, 0, 0, 30], [0.34, -10, 0, 0, 4], [0.55, -34, 0, 0, 10], [0.7, -30, 0, 0, 14]],
		},
	},
	lash_2 = { # round the head and in from the side
		id = 63, rig = "man", length = 0.95, land = 0.54, loop = false, then = "guard", arm = "flail", swings = {},
		keys = {
			hand_r = [[0.18, 0.5, -0.12, -0.2], [0.36, 0.7, 0.14, 0.0], [0.52, 0.26, 0.02, 0.3], [0.68, 0.16, 0.36, 0.1], [0.86, 0.0, 0.08, 0.0]],
			pole = [[0.18, 10, -90], [0.36, 40, -200], [0.52, -40, -350], [0.68, -40, -290], [0.86, -10, -350], [1.0, 0, -360]],
			ball = [[0.12, 40, -80], [0.24, 84, -120], [0.4, 88, -200], [0.54, 86, -350], [0.68, 80, -290], [0.84, 20, -290], [1.0, 0, -360]],
			arm_l = [[0.2, 40, 10], [0.54, -30, 0, -0.1], [0.75, -10]],
			body = [[0.18, 0, -36, 2, -0.03], [0.36, -3, -20, -4, 0.02], [0.54, 6, 26, 18, -0.1], [0.68, 6, 42, 20, -0.12]],
			leg_l = [[0.2, 6, 0, 0, 22], [0.54, 30, 0, 0, 34], [0.7, 30, 0, 0, 34]], leg_r = [[0.2, -8, 0, 0, 24], [0.54, -28, 0, 0, 12], [0.7, -26, 0, 0, 14]],
		},
	},
	# A shot's clip starts when the missile leaves, its `aim` clip ends there.
	shoot = { id = 6, rig = "man", length = 1.6, loop = false, aim = "shoot_aim", arm = "bow", swings = {}, keys = BOW_LOOSE },
	shoot_aim = { id = 51, rig = "man", length = 1.1, loop = false, hold = true, arm = "bow", swings = {}, keys = BOW_DRAW },
	crossbow = { # the kick, down with the foot in the stirrup, the string hauled up in two pulls, a bolt out of the case on the hip and into the groove, up to the shoulder
		id = 50, rig = "man", length = 3.4, loop = false, arm = "crossbow", swings = {},
		keys = {
			hand_r = [[0.0, 0.03, 0, -0.07], [0.05], [0.18, -0.34, 0.08, 0.18], [0.48, -0.34, 0.08, 0.18], [0.6, -0.22, 0.04, 0.1], [0.84, -0.22, 0.04, 0.1], [0.94]],
			pole = [[0.0, 5], [0.05], [0.18, -55, 4], [0.48, -55, 4], [0.6, -8, 10], [0.84, -8, 10], [0.94]],
			grip_l = [[0.05], [0.2, 0.23], [0.3, 0.0], [0.36, 0.0], [0.48, -0.22], [0.52, -0.1], [0.84, -0.2], [0.9]],
			hand_l = [[0.5], [0.58, -0.06, 0.06, -0.06, 1], [0.64, -0.24, -0.1, -0.1, 1], [0.72, 0.0, 0.02, 0.06, 1], [0.8]],
			spare = [[0.64, -75, 0], [0.72, -60, 0], [0.8, -8, 10]],
			string = [[0.0], [0.02, -0.05, 0, 0.45], [0.2, -0.05, 0, 0.45], [0.3, -0.03, 0, 0.22], [0.36, -0.03, 0, 0.22], [0.48]], load = [[0.0], [0.02, 0, 0, 0, 1], [0.79, 0, 0, 0, 1], [0.8]],
			body = [[0.0, -2, -4, -3], [0.05], [0.18, 0, 0, 34, -0.06], [0.3, 0, 0, 26, -0.03], [0.36, 0, 0, 32, -0.05], [0.48, 0, 0, 22, -0.02], [0.6, 0, -10, 8], [0.84, 0, 0, 8], [0.94]],
			leg_r = [[0.06], [0.18, 30, 0, 0, 24], [0.48, 30, 0, 0, 24], [0.6]], leg_l = [[0.06], [0.18, -10, 0, 0, 20], [0.48, -10, 0, 0, 10], [0.6]],
		},
	},
	# The musket (volley by ranks, note 72): the kick, down on the right knee, the butt to the ground before him and the muzzle up, a charge
	# poured in, the ramrod down three times, the match blown on, up again and to the shoulder. Low the whole time: the next rank shoots over him.
	musket = {
		id = 26, rig = "man", length = 7.8, loop = false, arm = "crossbow", swings = {},
		keys = {
			body = [[0.0, -5, -6, -4, 0.0], [0.03, -2, -3, 0], [0.05], [0.12, 2, 0, 10, -0.44], [0.16, 0, 6, 12, -0.44], [0.3, 0, 6, 16, -0.44], [0.4, 0, 6, 6, -0.44], [0.46, 0, 6, 16, -0.44], [0.52, 0, 6, 6, -0.44], [0.58, 0, 6, 16, -0.44], [0.64, 0, 6, 6, -0.44], [0.7, 0, 6, 16, -0.44], [0.8, 0, 0, 10, -0.44], [0.88, 0, 0, 8, -0.43], [0.95]],
			leg_l = [[0.05], [0.12, 82, 0, 0, 88], [0.88, 82, 0, 0, 88], [0.95]], leg_r = [[0.05], [0.12, 6, 0, 0, 90], [0.88, 6, 0, 0, 90], [0.95]],
			hand_r = [[0.0, 0.04, 0, -0.1], [0.05], [0.16, -0.36, 0.06, 0.04], [0.76, -0.36, 0.06, 0.04], [0.84, -0.14, 0.02, 0.05], [0.95]],
			pole = [[0.0, 9], [0.05, 2], [0.16, 66, 6], [0.76, 66, 6], [0.84, 30, 4], [0.95]],
			hand_l = [[0.12], [0.18, -0.3, -0.12, 0.2, 1], [0.24, 0.3, -0.12, 0.36, 1], [0.3, 0.3, -0.12, 0.36, 1], [0.34, 0.1, -0.12, 0.3, 1], [0.4, 0.5, -0.12, 0.42, 1], [0.46, 0.16, -0.12, 0.3, 1], [0.52, 0.5, -0.12, 0.42, 1], [0.58, 0.16, -0.12, 0.3, 1], [0.64, 0.5, -0.12, 0.42, 1], [0.7, 0.16, -0.12, 0.3, 1], [0.76, -0.1, -0.06, 0.24, 1], [0.8]],
			spare = [[0.36, -114, -6], [0.74, -114, -6]],
		},
	},
	# The grenade, thrown like a ball: a step back and the arm behind the hip, over the head with the whole trunk, then the next one out of the satchel.
	grenade = {
		id = 27, rig = "man", length = 2.6, loop = false, swings = {},
		keys = {
			arm_r = [[0.0], [0.1, -75, -10], [0.17, -80, -10], [0.25, 120, 8, 0.05], [0.34, 30, 25, 0.1], [0.5, 10], [0.62, 20, 55], [0.74, 20, 55], [0.9]],
			arm_l = [[0.0], [0.1, 60], [0.17, 65], [0.27, -25], [0.45], [0.62, 20], [0.8]], load = [[0.24], [0.26, 0, 0, 0, 1], [0.7, 0, 0, 0, 1], [0.72]],
			body = [[0.0], [0.1, 0, -34, -14, 0.0], [0.17, 0, -36, -16, 0.0], [0.27, 4, 30, 24, -0.08], [0.38, 3, 20, 16, -0.05], [0.55], [0.68, 0, 12, 6], [0.9]],
			leg_l = [[0.05], [0.16, 34, 0, 0, 36], [0.27, 32, 0, 0, 24], [0.5]], leg_r = [[0.05], [0.16, -10, 0, 0, 26], [0.27, -30, 0, 0, 6], [0.5]],
		},
	},
	# The pistol from the saddle: the kick throws the arm up, down to the lap, the other hand loads it there, up and level again.
	rider_pistol = {
		id = 28, rig = "rider", length = 3.2, loop = false, swings = {},
		keys = {
			arm_r = [[0.0], [0.03, 45, 0, -0.06], [0.1, 38, 0, -0.04], [0.22, -42, 30], [0.72, -42, 30], [0.84, 14], [0.92]],
			arm_l = [[0.12], [0.24, 6, -30], [0.36, 22, -30], [0.46, 4, -30], [0.56, 22, -30], [0.66, 4, -30], [0.78]], neck = [[0.0], [0.04, -8], [0.2]],
			body = [[0.0], [0.03, -3, -10, -8], [0.12, 0, -4, -2], [0.24, 0, 0, 12], [0.7, 0, 0, 12], [0.84]],
		},
	},
	# The sling (slinging.org/25.html, Wikipedia "Sling (weapon)"): one cord is looped to a finger, the knot of the other held in the
	# fist. Three turns round the head, faster and faster; as the stone comes past the right side the knot is let go: the stone flies on, the empty
	# sling swings through and hangs from the hand, the left hand lays the next stone in its pouch.
	throw_aim = {
		id = 53, rig = "man", length = 1.4, loop = false, hold = true, arm = "sling", whirl = 3.0, swings = {},
		keys = {
			hand_r = [[0.0], [0.2, 0.9, 0, -0.15], [0.45, 0.92, 0.06, -0.1], [0.65, 0.9, -0.04, -0.18], [0.82, 0.92, 0.04, -0.12], [1.0, 0.72, -0.22, -0.25]],
			weapon = [[0.0, 0, -90], [0.22, 62, -90], [0.36, 82, -90], [0.85, 86, -90], [1.0, 88, -90]], arm_l = [[0.0], [0.25, 60, 10], [1.0, 75, 10]],
			body = [[0.0], [0.25, 0, -8], [0.6, 0, -14, -2], [0.84, -1, -20, -6], [1.0, -3, -34, -8, 0.02]],
			leg_l = [[0.8], [1.0, 30, 0, 0, 16]], leg_r = [[0.8], [1.0, -8, 0, 0, 10]],
		},
	},
	throw = {
		id = 7, rig = "man", length = 1.1, loop = false, aim = "throw_aim", arm = "sling", swings = {},
		keys = {
			hand_r = [[0.0, 0.72, -0.22, -0.25], [0.08, 0.8, 0.05, 0.25], [0.2, 0.2, 0.35, 0.25], [0.36, -0.05, 0.3, 0], [0.55, 0.48, 0.18, 0.03], [0.8, 0.46, 0.18, 0.05], [0.95]],
			weapon = [[0.0, 88, -90], [0.08, 88, 10], [0.2, 70, 80], [0.36, 25, 95], [0.55, 25, 90], [0.8, 25, 90], [0.95, 0, 90], [1.0, 0, 90]],
			load = [[0.0], [0.03, 0, 0, 0, 1], [0.62, -0.08, 0, -0.1, 1], [0.64, -0.08, 0, -0.1], [0.72]],
			arm_l = [[0.0, 75, 10], [0.1, -20], [0.36], [0.5, -12], [0.62, -10], [0.74, 15, -10], [0.85, 10, -8], [1.0]],
			body = [[0.0, -3, -34, -8, 0.02], [0.08, 4, 22, 12, -0.03], [0.2, 6, 40, 24, -0.06], [0.36, 3, 24, 14], [0.55, 0, 6, 8], [0.8, 0, 4, 6], [1.0]],
			leg_l = [[0.0, 30, 0, 0, 16], [0.2, 30, 0, 0, 22], [0.45, 10], [0.6]], leg_r = [[0.0, -8, 0, 0, 10], [0.2, -26, 0, 0, 14], [0.45]],
		},
	},
	hex = { # starts as the hex leaves the staff's head: the staff thrust at the foe, drawn back, raised and gathered for the next
		id = 56, rig = "man", length = 1.2, loop = false, swings = {},
		keys = {
			arm_r = [[0.0, 24, -6, 0.2], [0.12, 30, -8, 0.24], [0.45, -14, 8, -0.08], [0.75, -8, 4, 0.0]],
			arm_l = [[0.0, 60, -20, 0.1], [0.12, 66, -24, 0.12], [0.45, 8, 10, -0.05], [0.75, 24, 0, 0.0]],
			body = [[0.0, 0, 12, 8], [0.12, 0, 16, 12, -0.03], [0.45, -2, -12, -6], [0.75, 0, -4, 0]],
			leg_l = [[0.12, 14, 0, 0, 14], [0.5]], leg_r = [[0.12, -10, 0, 0, 6], [0.5]],
		},
	},
	cast = { # gathered low, then flung up and held
		id = 8, rig = "man", length = 1.1, loop = false, swings = {},
		keys = {
			arm_l = [[0.2, -25, 20, -0.1], [0.42, 150, -25, 0.1], [0.72, 140, -30, 0.1]], arm_r = [[0.2, -15, 15, -0.1], [0.42, 70, -20, 0.15], [0.72, 62, -20, 0.12]],
			body = [[0.2, 3, 10, 24, -0.08], [0.42, -5, 0, -14, 0.05], [0.72, -4, 0, -12, 0.05]],
		},
	},
	switch = { # hand to the belt and up again: a shooter changes his bow for his side arm, or back (UnitRenderer._arm)
		id = 48, rig = "man", length = 0.5, loop = false, swings = {},
		keys = { arm_r = [[0.5, -35, 45, 0.0]], arm_l = [[0.5, -30, 0, -0.1]], body = [[0.5, 0, 24, 16, -0.04]] },
	},
	flinch = { # knocked back on the heels
		id = 9, rig = "man", length = 0.4, loop = false, alts = ["flinch_2"], swings = {},
		keys = {
			arm_l = [[0.25, 45, -30, -0.05]], arm_r = [[0.25, 30, -40, -0.1]], body = [[0.25, -10, -28, -20, -0.03], [0.5, -6, -16, -8, -0.03]],
			leg_l = [[0.25, 22, 0, 0, 10]], leg_r = [[0.25, -18, 0, 0, 34]],
		},
	},
	climb = { # hand over hand: one arm up at the next rung as the other pulls, the knee on its side comes up
		id = 10, rig = "man", length = 1.0, loop = true, lean = 8.0, bob = [0.06, 2.0, 0.0],
		swings = { leg_l = [30.0, 0.0], leg_r = [30.0, 0.5], arm_l = [34.0, 0.5], arm_r = [34.0, 0.0] },
		keys = {
			leg_l = [[0.25, 25, 0, 0, 70], [0.6]], leg_r = [[0.4], [0.75, 25, 0, 0, 70]], body = [[0.25, 0, -10], [0.75, 0, 10]],
			arm_l = [[0.0, 58, -8], [1.0, 58, -8]], arm_r = [[0.0, 58, 8], [1.0, 58, 8]],
		},
	},
	# Mounts (rider = a man on a horse or a centaur, beast = a horse or hound without a rider; they share the gaits). `bob` =
	# [metres, cycles per clip, phase]: the whole model rises and falls. Legs: a walk sets them
	# down one by one (left hind, left fore, right hind, right fore), a trot in pairs (front-left with back-right).
	mount_idle = { # the horse tosses its head and paws the ground
		id = 11, rig = "mount", length = 7.0, loop = true, bob = [0.012, 2.0, 0.0], swings = { neck = [3.0, 0.0, 2.0], arm_r = [2.0, 0.5] },
		keys = {
			neck = [[0.3], [0.36, -14], [0.42, 10], [0.48, -8], [0.55], [0.75, 22], [0.9, 18]],
			mount_fr = [[0.55], [0.6, 28, 0, 0, 60], [0.65, -12, 0, 0, 10], [0.7, 28, 0, 0, 60], [0.75, -12, 0, 0, 10], [0.8]], mount_bl = [[0.1, 6, 0, 0, 14], [0.3, 6, 0, 0, 14], [0.4]],
			body = [[0.2, 0, 14], [0.4, 0, -10], [0.6]],
		},
	},
	mount_walk = {
		id = 12, rig = "mount", length = 1.0, loop = true, stride = 3.2, lean = 1.0, bob = [0.03, 2.0, 0.0],
		swings = { mount_fl = [24.0, 0.0], mount_bl = [24.0, 0.25], mount_fr = [24.0, 0.5], mount_br = [24.0, 0.75], neck = [5.0, 0.1, 2.0] },
		keys = {
			mount_fl = [[0.6], [0.88, 0, 0, 0, 50]], mount_bl = [[0.35], [0.63, 0, 0, 0, 36], [0.8]], mount_fr = [[0.1], [0.38, 0, 0, 0, 50], [0.55]],
			mount_br = [[0.0, 0, 0, 0, 20], [0.13, 0, 0, 0, 36], [0.3], [0.85], [1.0, 0, 0, 0, 20]], body = [[0.25, 0, -4, 2], [0.75, 0, 4, 2]],
		},
	},
	trot = {
		id = 13, rig = "mount", length = 0.6, loop = true, stride = 5.0, lean = 2.0, bob = [0.09, 2.0, 0.25],
		swings = { mount_fl = [34.0, 0.0], mount_br = [34.0, 0.0], mount_fr = [34.0, 0.5], mount_bl = [34.0, 0.5], neck = [4.0, 0.0, 2.0], arm_r = [3.0, 0.5, 2.0] },
		keys = {
			mount_fl = [[0.6], [0.88, 0, 0, 0, 80]], mount_br = [[0.6], [0.88, 0, 0, 0, 55]], mount_fr = [[0.1], [0.38, 0, 0, 0, 80], [0.55]],
			mount_bl = [[0.1], [0.38, 0, 0, 0, 55], [0.55]], body = [[0.0, 0, 0, 5], [0.25, 0, 0, 9], [0.5, 0, 0, 5], [0.75, 0, 0, 9], [1.0, 0, 0, 5]],
		},
	},
	gallop = { # gathered under the belly, then stretched out; the rider leans over the neck
		id = 14, rig = "mount", length = 0.55, loop = true, stride = 8.0, bob = [0.2, 1.0, 0.25],
		swings = { mount_fl = [52.0, 0.0], mount_fr = [52.0, 0.08], mount_bl = [50.0, 0.4], mount_br = [50.0, 0.48], neck = [13.0, 0.1], arm_r = [5.0, 0.5] },
		keys = {
			mount_fl = [[0.0, 0, 0, 0, 30], [0.12], [0.55], [0.82, 0, 0, 0, 95], [1.0, 0, 0, 0, 30]], mount_fr = [[0.0, 0, 0, 0, 50], [0.12], [0.47], [0.74, 0, 0, 0, 95], [1.0, 0, 0, 0, 50]],
			arm_r = [[0.0, 19], [0.25, 17], [0.5, 23], [0.75, 27], [1.0, 19]], # the lance stays level over the leaning
			mount_bl = [[0.15], [0.42, 0, 0, 0, 70], [0.65]], mount_br = [[0.07], [0.34, 0, 0, 0, 70], [0.57]],
			body = [[0.0, 7, 0, 14], [0.25, -2, 0, 20], [0.5, 1, 0, 24], [0.75, 11, 0, 18], [1.0, 7, 0, 14]],
		},
	},
	rider_switch = { # hand to the belt and up again: a shooter changes his bow for his side arm, or back (UnitRenderer._arm)
		id = 49, rig = "rider", length = 0.5, loop = false, swings = {},
		keys = { arm_r = [[0.5, -35, 45, 0.0]], arm_l = [[0.5, -30, 0, -0.1]], body = [[0.5, 0, 24, 16]] },
	},
	rider_strike = { # down from the saddle on the right
		id = 15, rig = "rider", length = 0.55, land = 0.48, loop = false, alts = ["rider_strike_2"], swings = {},
		keys = {
			arm_r = [[0.26, 130, -25, -0.05], [0.48, -45, -10, 0.15], [0.64, -40, -10, 0.1]], arm_l = [[0.26, 15]], neck = [[0.26, -8], [0.48, 10]],
			body = [[0.26, -2, -26, -12, 0.03], [0.48, 3, 24, 34, -0.03], [0.64, 2, 18, 28, -0.03]], mount_fl = [[0.48, 14, 0, 0, 24]], mount_br = [[0.48, 8, 0, 0, 14]],
		},
	},
	rider_strike_2 = { # a wide backhand
		id = 40, rig = "rider", length = 0.55, land = 0.5, loop = false, swings = {},
		keys = {
			arm_r = [[0.26, 30, 75, 0.0], [0.5, 25, -85, 0.1], [0.66, 20, -70, 0.05]], arm_l = [[0.26, 15]], neck = [[0.3, 8], [0.5, -6]],
			body = [[0.26, 0, 38, 20], [0.5, 0, -42, 14], [0.66, 0, -34, 10]], mount_fr = [[0.4, 14, 0, 0, 24]],
		},
	},
	rider_die = { # thrown back in the saddle as the horse goes down
		id = 41, rig = "rider", length = 0.5, loop = false, hold = true, swings = {},
		keys = {
			arm_l = [[0.4, 110, -40], [1.0, 130, -50]], arm_r = [[0.4, 90, -60], [1.0, 120, -80]], neck = [[0.3, -26], [1.0, 24]], body = [[0.4, 0, 30, -34], [1.0, 0, 40, -30]],
			mount_fl = [[0.4, 40, 0, 0, 90], [1.0, 30, 0, 0, 60]], mount_fr = [[0.4, 20, 0, 0, 80], [1.0, 50, 0, 0, 80]], mount_bl = [[1.0, -20, 0, 0, 40]], mount_br = [[1.0, 20, 0, 0, 50]],
		},
	},
	rider_rear = { # the horse goes up on its hind legs, the rider clings on
		id = 42, rig = "rider", length = 0.9, loop = false, swings = {},
		keys = {
			body = [[0.35, -30, 0, 34, 0.12], [0.6, -28, 0, 32, 0.12]], neck = [[0.35, -12], [0.6, 8]], arm_l = [[0.35, 20]], arm_r = [[0.35, 50, -20]],
			mount_fl = [[0.3, 62, 0, 0, 85], [0.45, 80, 0, 0, 40], [0.6, 60, 0, 0, 90]], mount_fr = [[0.3, 80, 0, 0, 40], [0.45, 60, 0, 0, 90], [0.6, 80, 0, 0, 45]],
			mount_bl = [[0.35, 26], [0.6, 24]], mount_br = [[0.35, 20], [0.6, 18]],
		},
	},
	rider_thrust = { # the lance driven home, the rider behind it
		id = 16, rig = "rider", length = 0.55, land = 0.44, loop = false, alts = ["rider_thrust_2"], swings = {},
		keys = {
			arm_r = [[0.24, -10, -5, -0.3], [0.44, 24, 3, 0.35], [0.6, 20, 3, 0.3]], arm_l = [[0.44, 14, 0, 0.2]], neck = [[0.24, -6], [0.44, 10]],
			body = [[0.24, -2, -20, -8], [0.44, 3, 20, 28, -0.02], [0.6, 2, 16, 22]], mount_fl = [[0.44, 16, 0, 0, 24]], mount_br = [[0.44, 8, 0, 0, 14]],
		},
	},
	rider_thrust_2 = { # down at a man on foot
		id = 43, rig = "rider", length = 0.6, land = 0.48, loop = false, swings = {},
		keys = {
			arm_r = [[0.28, 12, -12, -0.32], [0.48, -6, -6, 0.32], [0.64, -5, -6, 0.27]], arm_l = [[0.28, 20]], neck = [[0.3, -8], [0.48, 6]],
			body = [[0.28, -2, -20, -8], [0.48, 2, 20, 26], [0.64, 2, 16, 21]], mount_fr = [[0.4, 18, 0, 0, 30]],
		},
	},
	rider_shoot = { id = 17, rig = "rider", length = 1.6, loop = false, aim = "rider_shoot_aim", arm = "bow", swings = {}, keys = BOW_LOOSE },
	rider_shoot_aim = { id = 52, rig = "rider", length = 1.1, loop = false, hold = true, arm = "bow", swings = {}, keys = BOW_DRAW },
	rider_throw_aim = { # the javelin drawn back behind the ear, then hurled with the whole trunk
		id = 54, rig = "rider", length = 0.8, loop = false, hold = true, arm = "javelin", swings = {},
		keys = {
			hand_r = [[0.0], [0.5, -0.04, -0.1, -0.3], [0.72, -0.04, -0.1, -0.3], [1.0, 0.19, 0.04, 0.44]], weapon = [[0.0], [0.5, 8], [0.72, 8], [1.0, 2]], arm_l = [[0.0], [0.5, 50], [0.72, 50], [1.0, 5]],
			body = [[0.0], [0.5, 0, -32, -9], [0.72, 0, -34, -10], [1.0, 2, 24, 14]], neck = [[0.6], [1.0, 5]],
		},
	},
	rider_throw = { # let go; then the hand goes back to the quiver on the flank for the next one
		id = 18, rig = "rider", length = 1.2, loop = false, aim = "rider_throw_aim", arm = "javelin", swings = {},
		keys = {
			hand_r = [[0.0, 0.19, 0.04, 0.44], [0.12, -0.46, 0.24, 0.5], [0.3, -0.06, -0.24, -0.06], [0.46, -0.36, -0.22, -0.42], [0.5, -0.36, -0.22, -0.42], [0.7, -0.02, -0.2, -0.12], [0.92]],
			weapon = [[0.0, 2], [0.03, 42], [0.7, 42], [0.92]], load = [[0.0], [0.03, 0, 0, 0, 1], [0.5, 0, 0, 0, 1], [0.52]], arm_l = [[0.0, 5], [0.12, -20], [0.5, 14], [0.9]],
			body = [[0.0, 2, 24, 14], [0.12, 4, 38, 28], [0.3, 1, 10, 10], [0.5, 0, -30, -4], [0.74, 0, -14], [0.92]], neck = [[0.0, 5], [0.16, 8], [0.4]],
		},
	},
	rider_flinch = {
		id = 19, rig = "rider", length = 0.4, loop = false, alts = ["rider_flinch", "rider_rear"], swings = {},
		keys = { arm_l = [[0.25, 35, -20]], arm_r = [[0.25, 25, -30]], neck = [[0.25, -14]], body = [[0.25, -5, -26, -26], [0.5, -3, -14, -12]], mount_fl = [[0.3, 16, 0, 0, 40]] },
	},
	beast_strike = { # up on the haunches, down with teeth and hooves
		id = 20, rig = "beast", length = 0.6, land = 0.5, loop = false, swings = {},
		keys = {
			body = [[0.28, -16, 0, 0, 0.08], [0.5, 9, 0, 0, -0.04]], neck = [[0.28, -22], [0.5, 26], [0.65, 18]],
			mount_fl = [[0.28, 48, 0, 0, 70], [0.5, 20]], mount_fr = [[0.28, 36, 0, 0, 80], [0.5, 34]], mount_bl = [[0.28, 14]], mount_br = [[0.28, 10]],
		},
	},
	beast_die = {
		id = 44, rig = "beast", length = 0.5, loop = false, hold = true, swings = {},
		keys = {
			neck = [[0.3, -28], [1.0, 26]], mount_fl = [[0.4, 40, 0, 0, 90], [1.0, 30, 0, 0, 60]], mount_fr = [[0.4, 20, 0, 0, 80], [1.0, 50, 0, 0, 80]],
			mount_bl = [[1.0, -20, 0, 0, 40]], mount_br = [[1.0, 20, 0, 0, 50]],
		},
	},
	beast_flinch = {
		id = 21, rig = "beast", length = 0.4, loop = false, swings = {},
		keys = { body = [[0.25, -9]], neck = [[0.25, -24], [0.6, 8]], mount_fl = [[0.3, 24, 0, 0, 50]], mount_br = [[0.3, 10, 0, 0, 20]] },
	},
	# Giants (rig giant: Colossus, Bound Horror, Rock Thrower, whose right arm is the engine arm): heavy and slow.
	giant_idle = {
		id = 22, rig = "giant", length = 6.0, loop = true, bob = [0.04, 2.0, 0.0], swings = { arm_l = [4.0, 0.0, 2.0], arm_r = [4.0, 0.5, 2.0] },
		keys = { body = [[0.25, 0, 12, 4], [0.5, 0, 0, 0], [0.75, 0, -14, 5]] },
	},
	giant_walk = {
		id = 23, rig = "giant", length = 1.4, loop = true, stride = 5.5, lean = 3.0, bob = [0.12, 2.0, 0.25],
		swings = { leg_l = [24.0, 0.0], leg_r = [24.0, 0.5], arm_l = [20.0, 0.5], arm_r = [16.0, 0.0], engine_arm = [16.0, 0.0] },
		keys = {
			leg_l = [[0.0, -8], [0.6, -8], [0.88, -8, 0, 0, 42], [1.0, -8]], leg_r = [[0.0, 8], [0.1, 8], [0.38, 8, 0, 0, 42], [0.55, 8], [1.0, 8]],
			body = [[0.25, 0, -13, 4], [0.75, 0, 13, 4]],
		},
	},
	giant_strike = { # both arms up, then the ground shakes
		id = 24, rig = "giant", length = 1.0, land = 0.5, loop = false, alts = ["giant_strike_2"], swings = {},
		keys = {
			arm_l = [[0.32, 140, 0, -0.1], [0.5, -20, 0, 0.3], [0.68, -16, 0, 0.25]], arm_r = [[0.32, 145, 0, -0.1], [0.5, -30, 5, 0.3], [0.68, -26, 5, 0.25]],
			body = [[0.32, -6, -12, -14, 0.1], [0.5, 6, 12, 38, -0.2], [0.68, 5, 8, 34, -0.18]], leg_l = [[0.32, 20, 0, 0, 30], [0.5, 26, 0, 0, 24]], leg_r = [[0.5, -18, 0, 0, 20]],
		},
	},
	giant_strike_2 = { # a sweep that clears the front
		id = 45, rig = "giant", length = 1.0, land = 0.56, loop = false, swings = {},
		keys = {
			arm_r = [[0.32, 45, -80, 0.0], [0.56, 30, 80, 0.3], [0.72, 24, 70, 0.2]], arm_l = [[0.32, 30, 0, 0.2], [0.56, -30]],
			body = [[0.32, -2, -44, 6, -0.06], [0.56, 4, 48, 26, -0.15], [0.72, 3, 40, 20, -0.12]], leg_l = [[0.56, 20, 0, 0, 24]], leg_r = [[0.32, -10, 0, 0, 26], [0.56, -18, 0, 0, 14]],
		},
	},
	giant_flinch = {
		id = 46, rig = "giant", length = 0.4, loop = false, swings = {},
		keys = { body = [[0.3, -3, -14, -8]], arm_l = [[0.3, 16]] },
	},
	giant_die = {
		id = 47, rig = "giant", length = 0.5, loop = false, hold = true, swings = {},
		keys = {
			arm_l = [[0.5, 70, -30], [1.0, 110, -50]], arm_r = [[0.5, 60, -40], [1.0, 100, -60]], body = [[0.5, 0, 14, -10, -0.2], [1.0, 0, 20, -8]],
			leg_l = [[0.5, 24, 0, 0, 50], [1.0, 20, 0, 0, 30]], leg_r = [[0.5, 10, 0, 0, 40], [1.0, -8, 0, 0, 16]],
		},
	},
	giant_throw_aim = { # the boulder goes back over the shoulder, then the whole bulk behind it
		id = 55, rig = "giant", length = 1.2, loop = false, hold = true, swings = {},
		keys = {
			engine_arm = [[0.0], [0.5, 55], [0.72, 60], [1.0, -10, 0, 0.1]], arm_l = [[0.0], [0.5, 30], [1.0, -10]],
			body = [[0.0], [0.5, -4, -22, -14], [0.72, -5, -24, -16], [1.0, 5, 16, 14, -0.05]], leg_l = [[0.4], [0.9, 24, 0, 0, 20], [1.0, 24, 0, 0, 20]],
		},
	},
	giant_throw = { # and down to the sling at the hip for the next
		id = 25, rig = "giant", length = 2.6, loop = false, aim = "giant_throw_aim", swings = {},
		keys = {
			engine_arm = [[0.0, -10, 0, 0.1], [0.1, -70, 10, 0.2], [0.25, -50, 0, 0.1], [0.45, -95, 35], [0.55, -95, 35], [0.85]], load = [[0.0], [0.03, 0, 0, 0, 1], [0.5, 0, 0, 0, 1], [0.52]],
			body = [[0.0, 5, 16, 14, -0.05], [0.1, 8, 34, 30, -0.1], [0.25, 3, 14, 12], [0.45, 2, 20, 26, -0.08], [0.55, 2, 20, 26, -0.08], [0.85]], arm_l = [[0.0, -10], [0.2, 20], [0.6]],
			leg_l = [[0.0, 24, 0, 0, 20], [0.3, 24, 0, 0, 20], [0.7]],
		},
	},
	# Engines (wheels roll with the distance travelled, the renderer keeps the angle; crew walk beside it). `then` = the clip that
	# plays when this one ends: the arm is flung forward at the shot, then winds back while the crew crank the windlass.
	engine_idle = { id = 65, rig = "engine", length = 4.0, loop = true, swings = { arm_l = [2.0, 0.0], arm_r = [2.0, 0.5] } },
	engine_push = {
		id = 66, rig = "engine", length = 1.0, loop = true, stride = 2.4, bob = [0.012, 3.0, 0.0],
		swings = { leg_l = [28.0, 0.0], leg_r = [28.0, 0.5], arm_l = [6.0, 0.5], arm_r = [6.0, 0.0], engine_arm = [2.0, 0.0, 2.0] },
	},
	engine_fire = {
		id = 67, rig = "engine", length = 0.4, loop = false, then = "engine_wind", swings = { engine_arm = [-125.0, 0.0, 0.25] },
		keys = { load = [[0.0], [0.02, 0, 0, 0, 1], [1.0, 0, 0, 0, 1]] }, # the stone is on its way
	},
	engine_wind = { # the crew crank the arm down, then lift the next stone into the cup
		id = 68, rig = "engine", length = 7.5, loop = false, # the engines' attack_time (8 s) less the fling
		swings = {},
		keys = {
			engine_arm = [[0.0, -125], [0.76]], load = [[0.0, 0, 0, 0, 1], [0.8, -0.55, 0.75, -0.1, 1], [0.81, -0.55, 0.75, -0.1], [0.94]],
			arm_l = [[0.06], [0.12, 25], [0.18, -10], [0.24, 25], [0.3, -10], [0.36, 25], [0.42, -10], [0.48, 25], [0.54, -10], [0.6, 25], [0.66, -10], [0.72, 25], [0.8, -25], [0.93, 55], [0.99]],
			arm_r = [[0.06], [0.12, -10], [0.18, 25], [0.24, -10], [0.3, 25], [0.36, -10], [0.42, 25], [0.48, -10], [0.54, 25], [0.6, -10], [0.66, 25], [0.72, -10], [0.8, -25], [0.93, 55], [0.99]],
		},
	},
	engine_volley = { # all barrels at once: the muzzles jump, the cart rocks back; the gunner's match goes down before and up after
		id = 70, rig = "engine", length = 1.2, loop = false, then = "engine_reload", swings = {},
		keys = { engine_arm = [[0.0, -7], [0.12, -4], [0.3, 1.5], [0.5, -0.5], [0.7]], body = [[0.0, -2.2], [0.2, 0.8], [0.4, -0.3], [0.6]], arm_r = [[0.0, 22], [0.3, 18], [1.0]] },
	},
	engine_reload = { # the barrels tip up, the gunner rams them one after another
		id = 71, rig = "engine", length = 11.0, loop = false, swings = {},
		keys = {
			engine_arm = [[0.0], [0.1, -9], [0.85, -9], [0.95]],
			arm_l = [[0.1], [0.16, 45], [0.22, 15], [0.28, 45], [0.34, 15], [0.4, 45], [0.46, 15], [0.52, 45], [0.58, 15], [0.64, 45], [0.7, 15], [0.76, 45], [0.86]],
		},
	},
	engine_ram = { id = 69, rig = "engine", length = 0.9, loop = false, swings = { engine_arm = [4.0, 0.0, 1.0, 0.7], leg_l = [20.0, 0.0, 2.0], leg_r = [20.0, 0.5, 2.0] } },
}

## What a rig plays while it moves: [share of the troop's top speed it moves at least at, clip] from the slowest up; the clip of
## the last entry that is reached plays (a rig not listed here has no clips). Riders and beasts share the gaits.
const GAITS := {
	man = [[0.0, "idle"], [0.05, "walk"], [0.8, "run"]],
	rider = [[0.0, "mount_idle"], [0.05, "mount_walk"], [0.3, "trot"], [0.8, "gallop"]],
	beast = [[0.0, "mount_idle"], [0.05, "mount_walk"], [0.3, "trot"], [0.8, "gallop"]],
	giant = [[0.0, "giant_idle"], [0.05, "giant_walk"]],
	engine = [[0.0, "engine_idle"], [0.05, "engine_push"]],
}
## Wheel turn: metres of ground per turn of a wheel (2 pi x the wheel's radius, tools/blender/units.py `wheel`).
const WHEEL_CIRCUMFERENCE := 2.9

## A ranged shot may not cross a wall unless the shooter or its target stands on a wall-top, or the shooter has `arc`
## (a bow, shooting high: Hunter, Archer; not the Hexer's bolts). Arcing fire over a wall does this share of its damage.
const ARC_DMG := 0.6

## Firing into a melee (audit PLAY-07): allies of the shooter within `radius` of the target spoil the shot, each man
## `per_man` of its damage up to `max`; an arcing shot (`arc`) loses `arc` x that, since it comes down from above.
const FRIENDLY_FIRE := { radius = 2.5, per_man = 0.05, max = 0.4, arc = 0.5 }
const SHIELD_RANGED_IN := 0.6 # arrows into the front of a unit with `shield` keep this share (a shield wall's 0.5 is better: they do not stack)
## A flat shooter whose line is walled off and that finds nothing it may shoot waits this many seconds before it
## searches again (the search costs a line test per enemy in reach: 1500 blocked Hexers cost 90 ms a step at 0.2 s,
## 26 ms at 2 s).
const RESHOOT_WAIT := 2.0

## Terrain modifiers, same for every side. Missing key = no effect. All values are multipliers or flags.
## speed: everyone moves at this factor. cav_speed / cav_dmg: extra factor for cavalry.
## range: ranged units shoot this much further. high_dmg: damage dealt to anyone not on a hill.
## ranged_in: ranged damage taken by units standing here. no_charge: no charge bonus for attackers here.
## dmg_out: damage a melee unit standing here deals. placed: the kind is put on the field by that feature (a "river"),
## never drawn by BattleSetup.random_terrain.
## desc is shown in the help screen; keep it in step with the numbers.
const TERRAIN := {
	"hill": {
		name = "Hill",
		speed = 0.85,
		range = 1.3,
		high_dmg = 1.25,
		desc = "ranged +30 % range, +25 % damage to anyone below, movement -15 %",
	},
	"forest": {
		name = "Forest",
		speed = 0.8,
		cav_speed = 0.55,
		cav_dmg = 0.75,
		ranged_in = 0.5,
		no_charge = true,
		desc = "half damage from arrows, cavalry slow and -25 % damage, no charge bonus, movement -20 %",
	},
	"marsh": {
		name = "Marsh",
		speed = 0.55,
		no_charge = true,
		desc = "everyone moves at about half speed, no charge bonus",
	},
	"ford": {
		name = "Ford",
		speed = 0.5,
		no_charge = true,
		dmg_out = 0.8,
		placed = "river",
		desc = "the shallow crossing of a river: half speed, no charge bonus, melee damage -20 %",
	},
}

## A river across a field battle (BattleSetup.add_river): a north-south strip of blocked ground `width` metres wide at `at`
## (a share of the arena's length) with `bridges` bridges `bridge_w` metres wide (mid-field) and `fords` fords `ford_w` metres
## wide (at a fifth or four fifths of the arena's height, which one drawn from the seed). Arrows fly over it. No terrain
## feature comes within `terrain_gap` metres of it.
const RIVER := {
	name = "River",
	at = 0.5,
	width = 14.0,
	bridges = 1,
	bridge_w = 8.0,
	fords = 1,
	ford_w = 30.0,
	terrain_gap = 6.0,
	desc = "blocks the whole field: troops cross only by the bridge or the ford and find the way there themselves. Arrows fly over it.",
}

## A wall-top is a place, not a terrain: kept out of TERRAIN because random_terrain cycles through its keys. Troops on a
## wall stand there with these modifiers (same keys as TERRAIN): ranged ones only walk to a new place (or a stair door),
## melee ones walk along the wall-top to fight wall-top enemies and climbers. Ground melee never reaches them. WALL_HEIGHT: the walkway of the
## kit's 6 m wall (tools/blender/city.py), where the view stands them. WALL_SPACING: metres between wall places along a
## wall's length. WALL_RANKS: lines of places, the first at the outer parapet and the next behind it (WALL_T, 8 m: two ranks).
const WALL_TOP := {
	name = "Wall-top",
	range = 1.3,
	ranged_in = 0.5,
	desc = "ranged +30 % range, half damage from arrows; defenders get up by stair doors, attackers by ladders; melee from the ground cannot reach it",
}
const WALL_HEIGHT := 5.3
## The deck of the kit's tower (tools/blender/city.py: the crown starts at 9.4 m), where the view stands troops on a tower.
const TOWER_HEIGHT := 9.4
## The walkway over the kit's gatehouse (tools/blender/city.py: its deck is at 6.42 m, 1.1 m above the wall's): where the view
## stands a unit that is on the wall-top over the gate. A unit on the ground in the gateway stays on the ground.
const GATE_HEIGHT := 6.46
## The view lets a standing height follow the geometry under a unit at most this many metres a second (a step from the
## wall to the gatehouse or a tower is a quick climb, not a pop). A ride on the stairs sets the height itself.
const HEIGHT_EASE := 8.0
const WALL_SPACING := 1.2
const WALL_RANKS := 2
const WALL_RANK_GAP := 2.0 # metres from the rank at the outer parapet back to the next one
## Phase 7 Task 14b: a wall stretch is cut into breakable sections about WALL_SECTION metres long (CityLayouts.section_rects);
## a defender standing on a section when it breaks drops into the rubble and loses BREACH_FALL of its hit points (never dies of it).
const WALL_SECTION := 12.0
const BREACH_FALL := 0.25
## Where a siege defender's groups start (BattleSim._take_posts) and where the computer defender keeps them: "walls"
## (only WALL_GROUPS; the rest, or with no walls, take "gate"), "gate" (hold just inside the gate) or "keep" (hold the
## keep's yard). A person's defender starts the same and moves them with BattleSim.deploy_line.
static var DEFAULT_POSTS := _by_class("post")
## Battle pace (owner 2026-11-21: an even battle of normal size should last 3 to 5 minutes, not under one). Every unit,
## structures too, has TROOP_HP_SCALE x its `hp` and deals TROOP_DMG_SCALE x its `dmg` and `melee_dmg` in battle, and a
## siege gate is tougher too (GATE_HP_SCALE), so everything in a battle happens about BATTLE_PACE times slower. The owner chose health with less damage over health
## alone. Read through hp_of and dmg_of, in battle and calculated. Phase 6 (owner 2026-11-22: 20 to 40 % shorter): 9 -> 8.5,
## with the rout spread and loss_scale 0.95 an even mirror is 209 -> 134 s (seeds 1 to 10). Owner 2026-12-22: every unit
## 25 % less health for a little faster battles: 8.5 -> 6.375 (morale rates follow through BATTLE_PACE).
const TROOP_HP_SCALE := 6.375
const TROOP_DMG_SCALE := 0.2
## Troops kill each other BATTLE_PACE times slower than before the pace change; morale's in-combat losses and rates (flank_hit,
## rear_hit, outnumber_rate, hero_aura_rate, crumble_rate) are divided
## by it so a fight breaks at the same share of its losses. The out-of-combat rates (recover_rate) and the losses
## that come with a death (casualty, hero_fall) are not: deaths are already that much slower, and marching is as fast.
const BATTLE_PACE := TROOP_HP_SCALE / TROOP_DMG_SCALE
## A siege gate's hit points in battle are GATE_HP_SCALE x the campaign's (BattleSim scales them in and back out). Owner
## 2026-11-21: a strong storm in about 5 to 7 minutes; x4 (x3 broke a 1.5 x attacker's gate at 733 s, x9 made a 2.5 x storm take 13 min; x1 let a
## 1.5 x attacker through every wall). Phase 6 (with TROOP_HP_SCALE 8.5): x3.75, a 2.5 x storm breaks the gate at 316 s
## (336 s before) and walls still hold 5/5; x3.5 broke it at 296 s but walls held only 4/5, x3 0/5.
const GATE_HP_SCALE := 2.75


## Hit points of a unit of data block `d` (GameData.UNITS) in battle: its `hp` times TROOP_HP_SCALE.
static func hp_of(d: Dictionary) -> float:
	return d.hp * TROOP_HP_SCALE


## Damage per hit of data block `d` in battle (`field` "dmg" or "melee_dmg") times TROOP_DMG_SCALE.
static func dmg_of(d: Dictionary, field := "dmg") -> float:
	return d.get(field, 0.0) * TROOP_DMG_SCALE


## How many balls of a shot count when a troop's damage per second is weighed (AutoResolve, SideAI._dps): of a `volley` fan VOLLEY_HITS of them.
const VOLLEY_HITS := 0.4
## A troop that fires by ranks (`salvo`) counts for this share: its shots wait for their rank's turn, and the foe is at its pikes after
## a few. With it, 24 equal-price battles of the Crown were won at odds of 1.0 to 1.9 and lost at 0.3 to 1.3 (1.5 to 2.5 and 0.4 to 1.7 without).
const SALVO_SHARE := 0.5


static func shots_weight(volley: Dictionary, salvo: bool) -> float:
	return (maxf(1.0, volley.barrels * VOLLEY_HITS) if not volley.is_empty() else 1.0) * (SALVO_SHARE if salvo else 1.0)


const HUNGRY_DMG := 0.75 # a starving side (a besieged city at food 0) deals this share of its damage, calculated and fought
static var WALL_GROUPS := _classes_with("walls")
const TOWER_SPOTS := 6 # places for WALL_GROUPS units on each tower's block (they count as on a wall)
## Ladders of a siege attacker (BattleSetup.ladders): one stands at each of the first `ladders` ladder spots, its foot
## LADDER_FOOT metres out from the wall. An attacker's unit of a CLIMB_GROUPS class that comes within LADDER_R of a
## foot climbs for CLIMB_TIME seconds (at most LADDER_CLIMBERS on one ladder at once; shooters can hit it all the
## way, wall-top melee near the top) and stands on the wall-top. There it fights wall-top enemies within WALL_FIGHT_R
## and, with none left, goes down into the town. A melee defender on the wall fights wall-top enemies and climbers
## within WALL_FIGHT_R of its post. LADDER_GUARDS: defender units posted on the wall next to each ladder at the start,
## by class, on the wall places nearest the ladder's top. A besieger's Charge while the gate stands puts some of its
## infantry in a column at each ladder (BattleSim._ladder_columns, LADDER_QUEUE_GAP, AI_LADDER_SHARE, AI_LADDER_COLUMN);
## a charging unit cut off from its foe goes to the nearer of the gate and a ladder with a free place (a column holds
## its places, BattleSim._ladder_for), whoever plays the side. Any unit at a foot climbs while the gate stands; once it
## is down only one sent there by _ladder_for does.
const CLIMB_TIME := 3.0
const CLIMB_EXPOSED := 1.0 # wall-top melee reaches a climber only in the last this many seconds of its climb
static var CLIMB_GROUPS := _classes_with("climbs", ["hero"])
const LADDER_FOOT := 2.0
const LADDER_R := 2.5
const LADDER_CLIMBERS := 3
## Pushing ladders off (owner task F): while men climb ladder k, the defender's melee men on the wall-top within LADDER_PUSH_R of its top
## push, LADDER_PUSH_MEN of them at most at once. It goes over by chance, after LADDER_PUSH_WORK man-seconds on average (four men: about
## 2 s). A chance, not a sum: with a sum nobody ever got up while the push was quicker than CLIMB_TIME, and everybody just past that.
## Everyone on it falls to its foot and loses LADDER_FALL of his hit points (never the last one). It lies there until
## LADDER_RAISERS or more climbers within LADDER_RAISE_R of its foot have stood there for LADDER_RAISE_TIME seconds: then it is up again.
const LADDER_PUSH_R := 5.0
const LADDER_PUSH_MEN := 4
const LADDER_PUSH_WORK := 9.0
const LADDER_FALL := 0.3
## The fall that breaks a ladder: it is gone for the battle and its file goes to the gate. So a storm that fails has a price with an end;
## without it the computer sent man after man up to the same four guards until the time was out.
const LADDER_FALLS := 3
const LADDER_RAISERS := 2
const LADDER_RAISE_R := 6.0
const LADDER_RAISE_TIME := 8.0
## A ladder column (a besieger's Charge or the computer's ladder plan, BattleSim._ladder_columns) waits in a file
## straight out from the foot, one man every LADDER_QUEUE_GAP metres, the first at the foot.
const LADDER_QUEUE_GAP := 1.2
const LADDER_WAIT_ROW := 16 # men abreast in the rows behind a file longer than AI_LADDER_COLUMN
const WALL_FIGHT_R := 10.0
## A besieger on the wall-top looks this far for a wall-top foe before it goes down the stairs (PLAY-02); a defender keeps WALL_FIGHT_R round its post.
const WALL_SEEK_R := 25.0
## Seconds a besieger waits at the top of a stair door that foes hold on the ground before it goes down anyway (PLAY-02).
const STAIR_BLOCK_WAIT := 8.0
const LADDER_GUARDS := { inf = 4 }
## Stair doors (CityLayouts.stair_spots), on the town side of the wall: a unit within STAIR_R of a door's spot (on the
## ground) or of its top (on the wall-top) takes the stairs for STAIR_TIME seconds, up or down, unless a foe stands on the
## ground within STAIR_R of the spot (it waits there). A defender band ordered onto the wall in battle walks to the
## nearest door (BattleSim.wall_order); an order to the ground brings it down by the nearest door; an attacker on the
## wall-top with nobody to fight goes down by the nearest one. Deployment still puts troops on the wall at once.
## The Captain uses them too (STAIR_GROUPS, wall orders and the stairs; WALL_GROUPS stays the deployment posts'): a wall order
## that has him takes him up, and a person's Captain who walks into a door's spot (on the wall-top its top) and stops there
## STAIR_ENTER seconds takes the stairs by himself (walking on resets the count, so he can pass a door); after a ride he must
## leave the spot before the next one.
const STAIR_TIME := 3.0
const STAIR_R := 2.5
const STAIR_ENTER := 0.5
static var STAIR_GROUPS := _classes_with("walls", ["hero"])
## Deployment before the first step (BattleSim.deploy_zone): a field side's strip this deep (metres, east-west) round
## its start; a siege attacker stays this far west of the wall line.
const DEPLOY_DEPTH := 60.0
const DEPLOY_WALL_GAP := 20.0

const AI_MAGE_BEHIND := 4.0 # metres mages stand behind the ranged (CLASSES.mage.behind)
const AI_SIEGE_BEHIND := 12.0 # metres engines stand behind the ranged (CLASSES.siege.behind)

## Troop classes (phase 7 Ruling 3): every troop's `cls` is a key here (the hero's "hero" and the structures' are not).
## The groups that take orders are the classes; the hero belongs to none. name: the group's name. place: where the
## computer stands the class (SideAI): "front" the line, "back" behind it (shooting), "flank" the riders' wings, "rear"
## behind the back; behind: metres it stands behind its place's point (default 0). offset: metres along the facing from
## the hero when following (negative = behind); flank: split left and right of the other groups.
## post: a siege defender's start post (DEFAULT_POSTS).
## walls: may stand on the wall-tops (WALL_GROUPS, STAIR_GROUPS); climbs: climbs ladders (CLIMB_GROUPS); gate_first: a besieger's
## troop of the class under Charge goes for the standing gate before any foe (BattleSim._think, Ruling 12). The old three
## come first: every loop over GROUPS keeps their order.
const CLASSES := {
	"inf": {
		name = "Infantry",
		pick = KEY_I, # Ctrl + this key selects all of them (Controls.pick_action)
		icon = "helm",
		regiment = 60, # men in one regiment (phase E Ruling 1)
		impact = 0.25, # charge impact weight (Ruling 7)
		place = "front",
		offset = 3.5,
		post = "gate",
		walls = true,
		climbs = true,
	},
	"rng": {
		name = "Ranged",
		pick = KEY_R, # Ctrl + this key selects all of them (Controls.pick_action)
		icon = "bow",
		regiment = 60, # men in one regiment (phase E Ruling 1)
		impact = 0.0, # charge impact weight (Ruling 7)
		place = "back",
		offset = -3.0,
		post = "walls",
		walls = true,
	},
	"cav": {
		name = "Cavalry",
		pick = KEY_C, # Ctrl + this key selects all of them (Controls.pick_action)
		icon = "lance",
		regiment = 40, # men in one regiment (phase E Ruling 1)
		impact = 1.0, # charge impact weight (Ruling 7)
		elbow = 0.95, # metres of its own side's men it keeps off (others: its radius): horses do not stand in each other
		room = Vector2(1.4, 2.3), # x the file and row of its shape: a horse is 3 m long (owner 2026-12-22, Formations.spacing_of)
		engage = 6.5, # its own MELEE_ENGAGE_R: with ranks 3.2 m apart the riders behind still come up into the fight
		place = "flank",
		offset = 0.0,
		flank = true,
		post = "keep",
	},
	"mage": {
		name = "Mages",
		pick = KEY_M, # Ctrl + this key selects all of them (Controls.pick_action)
		icon = "flame",
		regiment = 4, # men in one regiment (phase E Ruling 1)
		impact = 0.0, # charge impact weight (Ruling 7)
		place = "back",
		behind = AI_MAGE_BEHIND,
		offset = -7.0,
		post = "walls",
		walls = true,
	},
	"siege": {
		name = "Siege",
		pick = KEY_S, # Ctrl + this key selects all of them (Controls.pick_action)
		icon = "ram",
		regiment = 1, # men in one regiment (phase E Ruling 1)
		impact = 0.0, # charge impact weight (Ruling 7)
		place = "rear",
		behind = AI_SIEGE_BEHIND,
		offset = -12.0,
		post = "keep",
		gate_first = true,
	},
}
## Phase E (Rulings 4 to 7): regiments in the sim. Starting values, tuned by measure.
const WHEEL_RATE := 1.2 # rad/s a band's facing turns
const WHEEL_WIDTH := 12 # men wide that turn at WHEEL_RATE; wider turns slower
const RANK_SLACK_MAX := 4.0 # m a man may fall behind his slot before the anchor slows
const SLOT_SLACK := 0.6 # m beyond his reach a man in ranks may strike from his slot
const SECOND_RANK_REACH := 2.0 # reach at which rank 2 strikes too (spears, pikes, halberds; phase E Task 3: 2.2 left the spearman, reach 2.0, out)
const CONTACT_GAP := 1.2 # m an attacking band's goal stops short of the foe's front
const CAV_CONTACT_GAP := 2.0 # PLAY-08: the same for riders, wider so the rear ranks have room to reach full speed before the front rank stops
const IMPACT_DMG := 2.6 # extra damage of a full-speed charge blow, times dmg x class impact
const IMPACT_KNOCK := 9.0 # m/s a full-speed cavalry impact throws a man back (about 2 m in all: x KNOCK_FADE each step)
const IMPACT_KNOCK_R := 1.8 # m round the man it hits: the foes there are thrown too, and take IMPACT_BOWL of the impact
const IMPACT_BOWL := 0.5
const KNOCK_FADE := 0.85
const RIDE_IN := 6.0 # m a riders' regiment rides on into the foe's block once its front rank's charge has landed
const IMPACT_MIN := 1.5 # m/s below which a blow has no impact
const WALK_MULT := 0.6 # a walking band marches at its slowest man's speed x this; a running one (bands[b].run) at full speed
const BAND_GAP := 3.0 # m between regiments standing side by side in one order (Formations.lay_bands)
const FACE_GAP := 10.0 # m from the foe's nearest man a regiment stands when told to face him (BattleSim.face, Ctrl + right click)
const ROUTE_STEP := 6.0 # m between the points of a drawn route (Battle.route_points, Ctrl + right drag)
## Built from CLASSES (a const cannot call a function): the class keys in order, and each group's name ("all": every group).
static var GROUPS: Array = _classes_with("")
static var GROUP_NAMES: Dictionary = _group_names()
## A rank holds FORMATION_RANK units, FORMATION_FILE apart sideways, FORMATION_ROW apart in depth.
const FORMATION_RANK := 12 # the narrowest rank
const FORMATION_ASPECT := 4.0 # a big block is about this much wider than deep: width = sqrt(n x aspect)
const FORMATION_RANK_MAX := 60 # the widest rank, so 1500 men stand 60 wide, not 125 deep
const FORMATION_FILE := 1.5 # the line shape (SHAPES.line)
const FORMATION_ROW := 1.4
## Formation shapes (phase 3): a property of a HOLD band (`band.shape`, default "line"). A unit's shape is its band's when
## its class is in `classes` (absent = every class), else "line". file / row: metres between neighbours across and
## behind. speed: walking speed multiplier. ranged_in: arrow damage taken. charge_taken: a charge multiplier c becomes
## max(1, c x this). dmg_out: the shape's own melee damage. front_only: ranged_in and charge_taken protect against hits
## from the front arc only (Combat.hit_side), so a hit in the flank or the rear gets none of it. The order is the key
## order: F5 to F10 (Controls). The help page reads these numbers.
## Phase 4 (Ruling 9): figure: how Formations lays the band out ("square" and "ring": hollow, every unit on the edge
## facing out, HOLLOW_DEPTH ranks; "wedge": a triangle, point at the hold point; absent: ranks). all_round: every hit
## is a front hit (no flank or rear damage, standing infantry braced all round). charge_out: the unit's own charge
## multiplier is multiplied by this. flank_taken: flank hits on it do this much more. in_charge: a Charge order keeps
## the shape (the others go back to line).
const SHAPES := {
	"line": { name = "Line", file = FORMATION_FILE, row = FORMATION_ROW },
	"wall": {
		name = "Shield wall",
		classes = ["inf"],
		file = 1.0,
		row = 1.0,
		speed = 0.6,
		ranged_in = 0.5,
		charge_taken = 0.5,
		front_only = true,
		holds_ranks = true, # its men fight from their slots, they do not break out into melee (BattleSim._rank_target)
	},
	"loose": { name = "Loose", file = 3.0, row = 2.4, ranged_in = 0.6, dmg_out = 0.8 },
	"square": {
		name = "Hollow square",
		classes = ["inf", "rng"],
		figure = "square",
		holds_ranks = true,
		file = FORMATION_FILE,
		row = FORMATION_ROW,
		speed = 0.4,
		charge_taken = 0.6,
		ranged_in = 1.0,
		all_round = true,
	},
	"circle": {
		name = "Ring",
		classes = ["inf", "rng"],
		figure = "ring",
		holds_ranks = true,
		file = FORMATION_FILE,
		row = FORMATION_ROW,
		speed = 0.5,
		charge_taken = 0.7,
		all_round = true,
	},
	"wedge": {
		name = "Wedge",
		classes = ["inf", "cav"],
		figure = "wedge",
		holds_ranks = true,
		file = FORMATION_FILE,
		row = FORMATION_ROW,
		speed = 1.0,
		charge_out = 1.25,
		flank_taken = 1.2,
		in_charge = true,
	},
}
const HOLLOW_DEPTH := 0.25 # a hollow square or ring of n units stands max(1, round(sqrt(n) x this)) ranks deep (80: 2, 500: 6)
const FLANK_MARGIN := 3.5 # flank units stand this far outside the widest rank
const FLANK_STEP := 1.6 # spacing of flank units
const FLANK_FILES := 3 # flank units stand this many files deep before starting a new rank
const FORMATION_TURN := 0.8 # share of the way the follow formation turns to the threat per 0.2 s
const SLOT_TOLERANCE := 0.3 # a unit this close to its slot is there
const SHOOTER_MELEE_REACH := 1.5 # m: a shooter who fights a foe inside his min_reach steps up to him this near (BattleSim._close_foe)
## Bow or blade (owner note 22, BattleSim.set_blades): a shooter's regiment ordered to its blades fights as melee men with melee_dmg every
## BLADE_TIME seconds, about half a Recruit's blows for an Archer. The computer draws them when a regiment has no shot left or half
## its men fight hand to hand (BLADES_CLOSE), and takes the bows again with no foe within BLADES_FAR metres.
const BLADE_TIME := 1.0
const BLADES_CLOSE := 0.5
const BLADES_FAR := 20.0
const MELEE_ENGAGE_R := 6.0 # m: a melee man of a line or loose regiment leaves his slot to fight a foe this near it (Total War style). 3.5 until the owner's note of 2026-12-23: 58 to 86 % of a regiment fought, now over 90 %; at 9 the blocks walk through each other
const GIANT_ENGAGE_R := 9.0 # the same for a giant (radius GIANT_R or more): one body has a short front, so the far files need a longer way round it (40 Halberdiers: 15 % struck, now most)
const GIANT_R := 1.0
const MELEE_JOIN_R := 16.0 # m: once his regiment is in a melee, a man with no foe near his slot comes up to the nearest one this near him (owner note 66)
const MELEE_JOIN_TIME := 1.0 # s after the last man in contact that a regiment still counts as in a melee
const CAV_BURST_R := 40.0 # m: once a cavalry charge has landed, its riders leave their ranks for any man of the struck regiment this near
const BREAK_OFF_R := 12.0 # m: riders in a melee sent this far or farther let go of the foe and ride out (owner 2026-12-24)
const BREAK_OFF_CLEAR := 4.0 # m to the nearest foe at which they are out
const BREAK_OFF_TIME := 8.0 # s they try at most: shut in, they fight on
const HOLD_ENGAGE := 8.0 # in formation a unit fights enemies within max(reach, this) of its slot
const HOLD_MARGIN := 9.0 # a hold point is kept this far inside the arena edge (half a full rank)
## Timed effects (phase 7 Ruling 11). A unit carries its live effects, one entry per kind; applying one again refreshes its time, different kinds multiply (armour adds).
## time: seconds it lasts. Fields (absent = no change): attack_speed (x, 2.0 = attacks twice as fast), dmg (x damage dealt), dmg_taken (x damage taken), armour (+ armour), speed (x), reach (x), morale_loss (x every morale loss).
const EFFECTS := {
	"war_cry": { time = 5.0, attack_speed = 2.0 },
	"steadfast": { time = 8.0, armour = 2.0, morale_loss = 0.5 },
	"rot": { time = 12.0, dmg = 0.6, dmg_taken = 1.4 },
	"frenzy": { time = 8.0, speed = 1.2, dmg = 1.2 }, # the war horn's (Task 13 mage_check: dmg 1.15, radius 10, every 10 s won 0/5; 1.2, 12 m, every 8 s 3/5)
	"blind": { time = 18.0, reach = 0.6, attack_speed = 0.5 }, # phase E Task 11 mage_check: 20 s 5/5, 10 and 15 s 1/5, 18 s 3/5; the Veiled Seer's (Task 13d mage_check: the plan's x1.5 attack time for 10 s won 0/5 or 1/5 at any power; x2 for 20 s: see the Seer's dmg)
	"bulwark": { time = 10.0, armour = 2.0, dmg_taken = 0.8 }, # the Castellan's (phase 9 Part 3; the four are first guesses, see tests/hero_check.gd)
	"grave_vigour": { time = 10.0, attack_speed = 1.25, dmg_taken = 0.85 }, # the Bone Reeve's
	"tail_wind": { time = 8.0, speed = 1.35 }, # the Sky Reader's
	"chained": { time = 10.0, morale_loss = 0.25 }, # the Chain Warden's
	"pike_and_shot": { time = 9.0, attack_speed = 1.2, armour = 1.0 }, # the Captain-General's (the three are first guesses, see tests/hero_check.gd)
	"full_steam": { time = 10.0, attack_speed = 1.4, speed = 1.4 }, # the Master of Engines'
	"charge_call": { time = 8.0, speed = 1.25, dmg = 1.15 }, # the Grand Lancer's
	"quick_match": { time = 9.0, attack_speed = 1.3 }, # the Powder Master's
}
## Hero abilities (a hero block lists its keys in `abilities`). name, icon (InkIcons key), radius: own units within it of the hero get `effect` (EFFECTS key), wait: seconds until the ability is ready again, desc: the help page's words, with the same numbers.
const ABILITIES := {
	"war_cry": {
		name = "War cry",
		icon = "war_cry",
		radius = 20.0,
		wait = 20.0,
		effect = "war_cry",
		desc = "troops within 20 m of the Captain attack twice as fast for 5 s (ready again after 20 s).",
	},
	"hold_the_line": {
		name = "Hold the line",
		icon = "shield",
		radius = 20.0,
		wait = 30.0,
		effect = "steadfast",
		desc = "troops within 20 m of the hero have 2 more armour and lose half as much morale for 8 s (ready again after 30 s).",
	},
	"pike_and_shot": {
		name = "Pike and shot",
		icon = "war_cry",
		radius = 20.0,
		wait = 30.0,
		effect = "pike_and_shot",
		desc = "troops within 20 m of the hero attack and load 20 % faster and have 1 more armour for 9 s (ready again after 30 s).",
	},
	"full_steam": {
		name = "Full steam",
		icon = "charge",
		radius = 25.0,
		wait = 35.0,
		effect = "full_steam",
		guns = true, # guns and machines only, which no other ability reaches
		desc = "guns and machines within 25 m of the hero load 40 % faster and move 40 % faster for 10 s (ready again after 35 s).",
	},
	"sound_the_charge": {
		name = "Sound the charge",
		icon = "charge",
		radius = 20.0,
		wait = 30.0,
		effect = "charge_call",
		desc = "troops within 20 m of the hero move 25 % faster and deal 15 % more damage for 8 s (ready again after 30 s).",
	},
	"war_horn": {
		name = "War horn",
		icon = "charge",
		radius = 18.0,
		wait = 30.0,
		effect = "frenzy",
		desc = "troops within 18 m of the hero move 20 % faster and deal 20 % more damage for 8 s (ready again after 30 s).",
	},
	"man_the_walls": {
		name = "Man the walls",
		icon = "shield",
		radius = 18.0,
		wait = 35.0,
		effect = "bulwark",
		desc = "troops within 18 m of the hero have 2 more armour and take 20 % less damage for 10 s (ready again after 35 s).",
	},
	"bone_call": {
		name = "Bone call",
		icon = "bone",
		radius = 18.0,
		wait = 30.0,
		effect = "grave_vigour",
		desc = "troops within 18 m of the hero attack 25 % faster and take 15 % less damage for 10 s (ready again after 30 s).",
	},
	"tail_wind": {
		name = "Tail wind",
		icon = "march",
		radius = 22.0,
		wait = 30.0,
		effect = "tail_wind",
		desc = "troops within 22 m of the hero move 35 % faster for 8 s (ready again after 30 s).",
	},
	"tighten_the_chains": {
		name = "Tighten the chains",
		icon = "convert",
		radius = 20.0,
		wait = 30.0,
		effect = "chained",
		desc = "troops within 20 m of the hero lose a quarter as much morale for 10 s (ready again after 30 s).",
	},
}
## Hero skills (phase D Part 2): the level-up offers a weighted pick of the hero type's `skill_weights`. One effect per
## skill (the kinds of the plan's Global Constraints, `Heroes.effect` sums them); `max` is how many times it may be picked
## before it stops being offered. name, icon (an InkIcons key), desc: the card's words, with the same numbers.
const HERO_SKILLS := {
	"blade_master": {
		name = "Blade master",
		icon = "sword",
		max = 3,
		effect = { hero_dmg = 0.15 },
		desc = "the hero's own blows deal 15 % more damage.",
	},
	"iron_swing": {
		name = "Iron swing",
		icon = "sword",
		max = 3,
		effect = { hero_dmg = 0.1, army_dmg = 0.03 },
		desc = "the hero's blows deal 10 % more and his troops 3 % more damage.",
	},
	"hardened": {
		name = "Hardened",
		icon = "heart",
		max = 3,
		effect = { hero_hp = 0.15 },
		desc = "the hero has 15 % more health.",
	},
	"shield_drill": {
		name = "Shield-wall drill",
		icon = "shield",
		max = 2,
		effect = { army_armour = 1 },
		desc = "his troops wear 1 more armour in battle.",
	},
	"iron_resolve": {
		name = "Iron resolve",
		icon = "shield",
		max = 1,
		effect = { ability = "hold_the_line" },
		desc = "the hero gains the Hold the line ability.",
	},
	"banner_of_war": {
		name = "Banner of war",
		icon = "banner",
		max = 3,
		effect = { army_morale = 0.15 },
		desc = "his troops lose 15 % less morale.",
	},
	"forced_march": {
		name = "Forced march",
		icon = "boots",
		max = 3,
		effect = { points = 2 },
		desc = "his army gains 2 movement points a turn.",
	},
	"scout_eyes": {
		name = "Scout's eyes",
		icon = "eye",
		max = 2,
		effect = { sight = 2 },
		desc = "his army sees 2 cells farther.",
	},
	"field_rations": {
		name = "Field rations",
		icon = "food",
		max = 3,
		effect = { upkeep = 0.1 },
		desc = "his army costs 10 % less upkeep.",
	},
	"plunderer": {
		name = "Plunderer",
		icon = "lantern",
		max = 2,
		effect = { loot = 0.25 },
		desc = "camps give 25 % more gold.",
	},
	"grave_pact": {
		name = "Grave pact",
		icon = "skull",
		max = 3,
		effect = { army_dmg = 0.1, army_speed = 0.05 },
		desc = "his troops deal 10 % more damage and march 5 % faster.",
	},
	"horn_blast": {
		name = "Horn blast",
		icon = "charge",
		max = 1,
		effect = { ability = "war_horn" },
		desc = "the hero gains the War horn ability.",
	},
	"swift_march": {
		name = "Swift march",
		icon = "boots",
		max = 3,
		effect = { army_speed = 0.1 },
		desc = "his troops march 10 % faster in battle.",
	},
	"hard_to_kill": {
		name = "Hard to kill",
		icon = "heart",
		max = 1,
		effect = { deathless = 1 },
		desc = "he never dies in defeat, only wounds.",
	},
}
## Hero gear (phase D Part 2): six slots (Heroes.SLOTS), three items each. `slot` is where it goes, `value` its rough worth
## (the computer swaps by it, Heroes.value), `effect` the same kinds as a skill's, `icon` an InkIcons key.
const ITEMS := {
	"rusted_falchion": {
		name = "Rusted Falchion",
		icon = "sword",
		slot = "weapon",
		value = 100,
		effect = { hero_dmg = 0.1 },
		desc = "the hero's blows deal 10 % more damage.",
	},
	"warden_glaive": {
		name = "Warden's Glaive",
		icon = "spear",
		slot = "weapon",
		value = 220,
		effect = { hero_dmg = 0.2, army_dmg = 0.05 },
		desc = "the hero's blows deal 20 % more and his troops 5 % more damage.",
	},
	"oathbreaker_axe": {
		name = "Oathbreaker Axe",
		icon = "sword",
		slot = "weapon",
		value = 350,
		effect = { hero_dmg = 0.35 },
		desc = "the hero's blows deal 35 % more damage.",
	},
	"boiled_leather": {
		name = "Boiled Leather",
		icon = "shield",
		slot = "armour",
		value = 120,
		effect = { army_armour = 1 },
		desc = "his troops wear 1 more armour in battle.",
	},
	"mail_brigandine": {
		name = "Mail Brigandine",
		icon = "shield",
		slot = "armour",
		value = 260,
		effect = { army_armour = 1, hero_hp = 0.1 },
		desc = "his troops wear 1 more armour and the hero has 10 % more health.",
	},
	"grave_plate": {
		name = "Grave Plate",
		icon = "shield",
		slot = "armour",
		value = 400,
		effect = { army_armour = 2 },
		desc = "his troops wear 2 more armour in battle.",
	},
	"iron_helm": {
		name = "Iron Helm",
		icon = "helm",
		slot = "helmet",
		value = 90,
		effect = { hero_hp = 0.1 },
		desc = "the hero has 10 % more health.",
	},
	"crowned_helm": {
		name = "Crowned Helm",
		icon = "helm",
		slot = "helmet",
		value = 240,
		effect = { hero_hp = 0.15, army_morale = 0.05 },
		desc = "the hero has 15 % more health and his troops lose 5 % less morale.",
	},
	"death_mask": {
		name = "Death Mask",
		icon = "skull",
		slot = "helmet",
		value = 330,
		effect = { hero_hp = 0.25 },
		desc = "the hero has 25 % more health.",
	},
	"oaken_targe": {
		name = "Oaken Targe",
		icon = "shield",
		slot = "shield",
		value = 100,
		effect = { army_armour = 1 },
		desc = "his troops wear 1 more armour in battle.",
	},
	"iron_wall": {
		name = "Iron Wall",
		icon = "shield",
		slot = "shield",
		value = 230,
		effect = { army_armour = 1, army_morale = 0.1 },
		desc = "his troops wear 1 more armour and lose 10 % less morale.",
	},
	"tower_shield": {
		name = "Tower Shield",
		icon = "shield",
		slot = "shield",
		value = 320,
		effect = { army_armour = 2 },
		desc = "his troops wear 2 more armour in battle.",
	},
	"torn_standard": {
		name = "Torn Standard",
		icon = "banner",
		slot = "banner",
		value = 110,
		effect = { army_morale = 0.1 },
		desc = "his troops lose 10 % less morale.",
	},
	"blood_banner": {
		name = "Blood Banner",
		icon = "banner",
		slot = "banner",
		value = 250,
		effect = { army_morale = 0.15, army_dmg = 0.05 },
		desc = "his troops lose 15 % less morale and deal 5 % more damage.",
	},
	"ashen_banner": {
		name = "Ashen Banner",
		icon = "banner",
		slot = "banner",
		value = 360,
		effect = { army_morale = 0.2, hero_dmg = 0.1 },
		desc = "his troops lose 20 % less morale and the hero's blows deal 10 % more damage.",
	},
	"bone_charm": {
		name = "Bone Charm",
		icon = "candle",
		slot = "trinket",
		value = 80,
		effect = { upkeep = 0.1 },
		desc = "his army costs 10 % less upkeep.",
	},
	"lodestone": {
		name = "Lodestone",
		icon = "lantern",
		slot = "trinket",
		value = 200,
		effect = { points = 1 },
		desc = "his army gains 1 movement point a turn.",
	},
	"raven_eye": {
		name = "Raven Eye",
		icon = "eye",
		slot = "trinket",
		value = 300,
		effect = { sight = 2, loot = 0.2 },
		desc = "his army sees 2 cells farther and camps give 20 % more gold.",
	},
}

## Hero stories (phase 9 Part 2): per hero type a list of moments in the order they come (the record's `story` counts those done).
## trigger: { level | won | took: n } met when the record's level, battles won or towns taken reaches n (empty = at once);
## title, text; choices: [{ label, effect }], an effect holding any of `trait` (an effect dict of Heroes.EFFECT_KEYS added
## to the record's traits), `skill` (a HERO_SKILLS key, within its max), `item` (an ITEMS key, to the hero), `gold`, `xp`.
## Three moments per hero type, written for its voice; every choice is a gain and a cost of about one skill's weight.
const HERO_STORIES := {
	"hero": [
		{
			trigger = { level = 2 },
			title = "Unpaid wages",
			text = "The Lantern Holds owe the Captain's company four months of pay, and the sergeants have started to count out loud. A paymaster waits by the cart with a ledger and a tired face.",
			choices = [
				{ label = "Pay them from the strongbox", effect = { "trait": { army_morale = 0.1 }, "gold": -120 } },
				{ label = "Promise it after the next town", effect = { "trait": { army_morale = -0.05, loot = 0.15 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "The hanged man",
			text = "After the third fight the company finds a deserter swinging from a milestone, a Lantern badge pinned to his chest. Somebody must say what it means.",
			choices = [
				{ label = "Hang the next runaway too", effect = { "trait": { army_morale = 0.1, upkeep = -0.05 } } },
				{ label = "Cut him down and bury him", effect = { "trait": { army_dmg = 0.05, army_morale = -0.03 }, "xp": 60 } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The keys of the town",
			text = "The gates are open and the burghers kneel in the mud, the keys on a cushion that was once white. The soldiers want the cellars.",
			choices = [
				{ label = "Let them have the cellars", effect = { "trait": { army_dmg = 0.08, upkeep = -0.08 } } },
				{ label = "Take the tithe and keep order", effect = { "trait": { army_morale = -0.05 }, "gold": 150 } },
			],
		},
	],
	"marshal": [
		{
			trigger = { level = 2 },
			title = "The old manual",
			text = "The Marshal's staff still carries the field manual of three wars ago, every page stained. A young officer says half of it is written for armies that no longer exist.",
			choices = [
				{ label = "Drill to the manual", effect = { "trait": { army_armour = 1, army_speed = -0.05 } } },
				{ label = "Burn the manual and improvise", effect = { "trait": { army_speed = 0.1, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "A broken pike line",
			text = "After the fight the pikemen sit among their dead, and a sergeant asks if the line really had to stand where it stood.",
			choices = [
				{ label = "Own the order", effect = { "trait": { army_morale = 0.12, hero_hp = -0.05 } } },
				{ label = "Name the captain who failed", effect = { "trait": { army_dmg = 0.06 }, "xp": 80, "gold": -40 } },
			],
		},
		{
			trigger = { won = 6 },
			title = "The staff officer's letter",
			text = "A letter from the capital arrives with a wax seal and a request: send the best regiments home to defend the court. The Marshal's orders say otherwise.",
			choices = [
				{ label = "Obey the court", effect = { "trait": { army_dmg = -0.05 }, "gold": 200 } },
				{ label = "Burn the letter", effect = { "trait": { army_dmg = 0.08, upkeep = -0.08 } } },
			],
		},
	],
	"ranger": [
		{
			trigger = { level = 2 },
			title = "The wolf road",
			text = "Where the border track bends through dead pines the Ranger finds old tracks: boots, wheels, no birds. A shepherd swears the road is cursed and sells a quicker way for a coin.",
			choices = [
				{ label = "Take the cursed road", effect = { "trait": { points = 1, army_morale = -0.07 } } },
				{ label = "Pay the shepherd and go round", effect = { "trait": { sight = 1, army_speed = 0.05 }, "gold": -60 } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The hunter's cache",
			text = "In the cellar of the town they took lies a trapper's cache: furs, powder, a bundle of maps with the ink gone brown.",
			choices = [
				{ label = "Sell the furs", effect = { "trait": { sight = -1 }, "gold": 140 } },
				{ label = "Keep the maps", effect = { "trait": { sight = 2, loot = -0.1 } } },
			],
		},
		{
			trigger = { level = 3 },
			title = "Trapper's pride",
			text = "An old trapper offers the Ranger a place in the high hunting lodge. The lodge asks for his company to winter there on short rations.",
			choices = [
				{ label = "Winter at the lodge", effect = { "trait": { hero_hp = 0.15, army_speed = -0.08 } } },
				{ label = "March on through the snow", effect = { "trait": { army_speed = 0.08, army_morale = -0.07 } } },
			],
		},
	],	"castellan": [
		{
			trigger = { level = 2 },
			title = "The cracked lintel",
			text = "A mason shows the Castellan a crack over the gate of an old keep, wide enough for a hand. He swears it was not there at dusk.",
			choices = [
				{ label = "Rebuild it stone by stone", effect = { "trait": { army_armour = 1, army_speed = -0.05 } } },
				{ label = "Wedge it and march", effect = { "trait": { army_speed = 0.06, hero_hp = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "The names on the wall",
			text = "The garrison scratches the names of the fallen into the parapet, and the list has passed the last merlon. A boy asks where his own should go.",
			choices = [
				{ label = "Leave him a clean stone", effect = { "trait": { army_morale = 0.1, army_dmg = -0.03 } } },
				{ label = "Hand him a hammer and a post", effect = { "trait": { army_dmg = 0.08, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The keys of the town",
			text = "The beaten steward hands over a ring of keys and keeps one behind his back. It opens a door that is on no plan.",
			choices = [
				{ label = "Take the key and wall up the door", effect = { "trait": { army_armour = 1, loot = -0.1 } } },
				{ label = "See what is behind it", effect = { "gold": 200, "trait": { army_morale = -0.04 } } },
			],
		},
	],

	"cairn_lord": [
		{
			trigger = { level = 2 },
			title = "The oath in the stone",
			text = "A barrow that has been quiet for six hundred years opens a hand's breadth. The Cairn Lord hears a name spoken inside, and it is his own.",
			choices = [
				{ label = "Answer it", effect = { "trait": { hero_dmg = 0.15, hero_hp = -0.08 } } },
				{ label = "Seal the barrow", effect = { "trait": { hero_hp = 0.12, army_morale = -0.06 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Hungry bones",
			text = "The fallen of the last fight lie in their ranks and the Cairn Lord can feel the old oath pulling at them, asking for more than service.",
			choices = [
				{ label = "Raise them again", effect = { "trait": { army_dmg = 0.1, upkeep = -0.08 } } },
				{ label = "Let them rest", effect = { "trait": { army_morale = 0.1, army_dmg = -0.04 }, "xp": 70 } },
			],
		},
		{
			trigger = { took = 1 },
			title = "A crown in the cellar",
			text = "Beneath a town hall the Cairn Lord finds an iron crown that belonged to his own dynasty, left to rust in a toolbox.",
			choices = [
				{ label = "Wear it", effect = { "trait": { army_morale = -0.06 }, "item": "crowned_helm" } },
				{ label = "Melt it for coin", effect = { "gold": 220 } },
			],
		},
	],
	"pale_herald": [
		{
			trigger = { level = 2 },
			title = "The unread proclamation",
			text = "The Pale Herald carries a scroll sealed with grave-wax. The words are written in a script nobody has used since the kingdom fell.",
			choices = [
				{ label = "Read it aloud to the army", effect = { "trait": { army_dmg = 0.08, army_morale = -0.06 } } },
				{ label = "Read it in silence", effect = { "trait": { spell_power = 0.1, upkeep = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "A voice from the pit",
			text = "After the third battle a captured soldier whispers to the Herald that the dead in the pit have a message. The camp does not like it.",
			choices = [
				{ label = "Listen to the pit", effect = { "trait": { army_morale = -0.06 }, "xp": 100 } },
				{ label = "Silence the prisoner", effect = { "trait": { army_morale = 0.08, sight = -1 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The empty throne",
			text = "In the great hall of the town stands a throne, and the dust on its arms is disturbed in the shape of two hands.",
			choices = [
				{ label = "Announce the new king", effect = { "trait": { army_dmg = 0.1, upkeep = -0.08 } } },
				{ label = "Sweep the hall and say nothing", effect = { "trait": { spell_power = -0.05 }, "gold": 120 } },
			],
		},
	],
	"grave_warden": [
		{
			trigger = { level = 2 },
			title = "The sunken cemetery",
			text = "The graveyard the Warden swore to guard lies under a flooded field, and the water reaches the marker stones. Someone has been moving the markers.",
			choices = [
				{ label = "Stand watch over the water", effect = { "trait": { army_armour = 1, army_speed = -0.08 } } },
				{ label = "Move the dead to high ground", effect = { "trait": { army_morale = 0.1 }, "gold": -70 } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Grave robbers",
			text = "Three living men in the camp are caught with a sack of rings and a dead girl's teeth. They plead hunger.",
			choices = [
				{ label = "Hang them on the wall", effect = { "trait": { army_morale = 0.1, army_speed = -0.05 } } },
				{ label = "Let them dig in the ranks", effect = { "trait": { army_morale = -0.06 }, "gold": 80 } },
			],
		},
		{
			trigger = { level = 3 },
			title = "The long vigil",
			text = "The Warden hears the bell of a church that burned down a hundred years ago, and each toll lasts a little longer than the one before.",
			choices = [
				{ label = "Keep vigil till dawn", effect = { "trait": { hero_hp = 0.15, points = -1 } } },
				{ label = "March through the night", effect = { "trait": { points = 1, hero_hp = -0.08 } } },
			],
		},
	],	"bone_reeve": [
		{
			trigger = { level = 2 },
			title = "A tally that is off by one",
			text = "The Bone Reeve counts the ranks at midnight and finds one more than the ledger allows. The spare one stands in the third row and will not give its name.",
			choices = [
				{ label = "Enter it in the ledger", effect = { "trait": { upkeep = -0.08, army_morale = -0.05 } } },
				{ label = "Send it back to its grave", effect = { "trait": { army_morale = 0.1, hero_hp = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "The widow at the cart",
			text = "A woman follows the bone cart for two days and asks for one arm, which she would know by the ring. The Reeve has the ring in his pocket.",
			choices = [
				{ label = "Give her the arm", effect = { "xp": 70, "trait": { army_morale = 0.05, upkeep = 0.04 } } },
				{ label = "Sell her the ring", effect = { "gold": 150, "trait": { army_morale = -0.05 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The charnel house",
			text = "Under the chapel of the taken town lie nine generations, sorted by trade. The bakers have been put to the left of the thieves.",
			choices = [
				{ label = "Raise the soldiers alone", effect = { "trait": { army_dmg = 0.08, loot = -0.1 } } },
				{ label = "Raise them all and sort them later", effect = { "trait": { upkeep = -0.1, army_speed = -0.05 } } },
			],
		},
	],

	"brood_chief": [
		{
			trigger = { level = 2 },
			title = "The challenger",
			text = "A younger beast with a split horn walks into camp and demands the Brood Chief's place. The herd goes quiet and forms a ring.",
			choices = [
				{ label = "Fight him in the ring", effect = { "trait": { hero_hp = -0.1 }, "xp": 90 } },
				{ label = "Break his horn from behind", effect = { "trait": { army_dmg = 0.08, army_morale = -0.07 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Share of the kill",
			text = "The herd has driven off a fortified column and dragged the carts home. The old and the young both want the best meat.",
			choices = [
				{ label = "Feed the young", effect = { "trait": { army_morale = 0.1, upkeep = -0.05 } } },
				{ label = "Feed the strong", effect = { "trait": { army_dmg = 0.1, army_morale = -0.06 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The burned granary",
			text = "The fires are out and the town granary stands black and half full. The Chief could carry the grain, or leave the ruin as a warning.",
			choices = [
				{ label = "Carry the grain away", effect = { "trait": { loot = 0.2, army_speed = -0.07 } } },
				{ label = "Leave a burning sign", effect = { "trait": { army_dmg = 0.08, upkeep = -0.08 } } },
			],
		},
	],
	"stone_seer": [
		{
			trigger = { level = 2 },
			title = "The singing stone",
			text = "At the edge of the Seer's route a standing stone hums at dusk. The herd will not pass it. A smaller, quieter sound answers from below.",
			choices = [
				{ label = "Lay a hand on the stone", effect = { "trait": { spell_power = 0.12, hero_hp = -0.08 } } },
				{ label = "Walk round it three times", effect = { "trait": { army_morale = 0.1, army_speed = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "The omen of three crows",
			text = "After the fight three crows sit on the Seer's staff and none will leave. The camp reads the omen aloud, and nobody agrees what it is.",
			choices = [
				{ label = "Call it a victory sign", effect = { "trait": { army_morale = 0.12, army_dmg = -0.04 } } },
				{ label = "Call it a warning", effect = { "trait": { army_armour = 1, army_speed = -0.05 } } },
			],
		},
		{
			trigger = { level = 3 },
			title = "A wound that talks",
			text = "An old wound on the Seer's arm has started to whisper the names of those killed. It is accurate, and it will not stop.",
			choices = [
				{ label = "Listen and learn", effect = { "trait": { army_morale = -0.06 }, "xp": 120 } },
				{ label = "Burn it out", effect = { "trait": { hero_hp = -0.1, army_morale = 0.1 } } },
			],
		},
	],
	"howl_mother": [
		{
			trigger = { level = 2 },
			title = "The unnamed cub",
			text = "Among the camp followers is a cub with no pack. It sleeps at the Howl Mother's feet and bites the first soldier who touches it.",
			choices = [
				{ label = "Adopt the cub", effect = { "trait": { army_morale = 0.1, upkeep = -0.05 } } },
				{ label = "Drive it off", effect = { "trait": { army_speed = 0.08, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Moon-hunt",
			text = "The night after the third battle the whole herd lifts its head and sings. The sound carries for miles, and a hunting party answers from the hills.",
			choices = [
				{ label = "Answer the howl", effect = { "trait": { army_dmg = 0.08, sight = -1 } } },
				{ label = "Keep the camp silent", effect = { "trait": { sight = 2, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The collars",
			text = "In the town they took lies a kennel of chained mastiffs, bred to hunt beastfolk. They stare at the Howl Mother and do not bark.",
			choices = [
				{ label = "Free them and let them run", effect = { "trait": { army_speed = 0.08, army_armour = -1 } } },
				{ label = "Break their chains and keep them", effect = { "trait": { army_dmg = 0.1, upkeep = -0.08 } } },
			],
		},
	],	"sky_reader": [
		{
			trigger = { level = 2 },
			title = "The bird that would not fly",
			text = "A crow lands on the wind hoop and stays there through rain and drum. The Sky Reader has not slept since it began to look at him.",
			choices = [
				{ label = "Follow where it looks", effect = { "trait": { points = 1, army_morale = -0.05 } } },
				{ label = "Pluck it for the cloak", effect = { "trait": { army_morale = 0.08, sight = -1 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Red weather",
			text = "After the third battle the clouds stand still and the rain comes down the colour of rust. The herd drinks it and laughs.",
			choices = [
				{ label = "Let them drink", effect = { "trait": { army_dmg = 0.1, army_armour = -1 } } },
				{ label = "Break camp before dawn", effect = { "trait": { army_speed = 0.08, upkeep = 0.04 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The weathercock",
			text = "On the roof of the taken hall an iron cock turns against the wind. The townsfolk say it has pointed at every army that ever came for them.",
			choices = [
				{ label = "Bolt it to the staff", effect = { "trait": { sight = 2, army_speed = -0.04 } } },
				{ label = "Throw it down the well", effect = { "trait": { army_morale = 0.1, sight = -1 } } },
			],
		},
	],

	"pyre_marshal": [
		{
			trigger = { level = 2 },
			title = "The first brand",
			text = "The company gathers to be marked with ash and a lit coal. The Pyre Marshal holds the iron and the faithful wait in lines.",
			choices = [
				{ label = "Brand every man", effect = { "trait": { army_morale = 0.12, upkeep = -0.05 } } },
				{ label = "Brand only the sworn", effect = { "trait": { army_dmg = 0.08, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Penitents at the gate",
			text = "Three days after the victory a procession of strangers shows up at camp, each with a pile of wood on their back, asking to burn.",
			choices = [
				{ label = "Let them burn", effect = { "trait": { army_dmg = 0.1, army_morale = -0.07 } } },
				{ label = "Put them in the ranks", effect = { "trait": { army_morale = 0.08, upkeep = -0.08 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The reliquary",
			text = "Under the town's altar is a reliquary of a saint the Marshal does not recognise, with a bone that has gone black.",
			choices = [
				{ label = "Carry it into battle", effect = { "trait": { army_speed = -0.06 }, "item": "torn_standard" } },
				{ label = "Burn it on the square", effect = { "trait": { army_morale = 0.05 }, "gold": 100 } },
			],
		},
	],
	"ash_prophet": [
		{
			trigger = { level = 2 },
			title = "Tomorrow's ash",
			text = "The Ash Prophet wakes with soot in the mouth and a clear picture of the fire that will burn the army's camp on the fourth night.",
			choices = [
				{ label = "Move camp at once", effect = { "trait": { points = 1, upkeep = -0.07 } } },
				{ label = "Tell nobody and let it burn", effect = { "trait": { army_morale = -0.07 }, "xp": 90 } },
			],
		},
		{
			trigger = { won = 3 },
			title = "A crowd of mourners",
			text = "Villagers kneel in the road asking the Prophet to name their dead. The names come, though not always correctly.",
			choices = [
				{ label = "Name them all", effect = { "trait": { army_morale = 0.1, sight = -1 } } },
				{ label = "Name only the useful ones", effect = { "trait": { army_morale = -0.05 }, "gold": 100 } },
			],
		},
		{
			trigger = { level = 3 },
			title = "The grey sun",
			text = "For a full day the sun hangs grey and small, and the Prophet insists the world has started to forget the faith.",
			choices = [
				{ label = "Preach harder", effect = { "trait": { spell_power = 0.12, upkeep = -0.07 } } },
				{ label = "Hide in the baggage train", effect = { "trait": { hero_hp = 0.12, army_dmg = -0.05 } } },
			],
		},
	],
	"veil_mother": [
		{
			trigger = { level = 2 },
			title = "The veiled petitioner",
			text = "A woman in a veil asks the Veil Mother to take her only son into the company, and will not say what he has done.",
			choices = [
				{ label = "Take the son", effect = { "trait": { army_dmg = 0.08, army_morale = -0.05 } } },
				{ label = "Take the gold instead", effect = { "trait": { spell_power = -0.04 }, "gold": 110 } },
			],
		},
		{
			trigger = { won = 3 },
			title = "A guest in the tent",
			text = "After the third victory something sits in the Veil Mother's tent, wearing the shape of a general the army killed last month.",
			choices = [
				{ label = "Question it", effect = { "trait": { army_morale = -0.06 }, "xp": 100 } },
				{ label = "Cast it out", effect = { "trait": { hero_hp = 0.1, spell_power = -0.05 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The cellar of masks",
			text = "A town merchant kept a hundred wax masks in his cellar, each one lined with a dead person's hair.",
			choices = [
				{ label = "Wear one at the front", effect = { "trait": { spell_power = 0.1, army_morale = -0.05 } } },
				{ label = "Burn them in the square", effect = { "trait": { army_morale = 0.08, upkeep = -0.06 } } },
			],
		},
	],
	"captain_general": [
		{
			trigger = { level = 2 },
			title = "The empty purse",
			text = "The pay chest is two months behind. The pikes stand in their ranks as always, but nobody sings, and an old sergeant asks what the men should write home.",
			choices = [
				{ label = "Pay them from his own chest", effect = { "gold": -150, "trait": { army_morale = 0.1 } } },
				{ label = "Read them the articles of war", effect = { "trait": { army_dmg = 0.06, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "The flag with nine holes",
			text = "The band's flag has nine shot holes now. The bearers will not have it mended: one hole for each of them who carried it.",
			choices = [
				{ label = "Leave the holes", effect = { "trait": { army_morale = 0.08 } } },
				{ label = "Sew it whole and drill the square", effect = { "trait": { army_armour = 1, army_speed = -0.04 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "Keys on a cushion",
			text = "The town's elders bring the keys on a cushion and do not look up. Behind them the street is silent, every shutter closed.",
			choices = [
				{ label = "Give the keys back", effect = { "trait": { upkeep = -0.08 } } },
				{ label = "Hang them at the belt", effect = { "gold": 200, "trait": { army_morale = -0.03 } } },
			],
		},
	],
	"engine_master": [
		{
			trigger = { level = 2 },
			title = "The boiler that sang",
			text = "One cart hums at night with its fire out. The stokers say it is the men who burst with the last one. The Master of Engines lays an ear to the iron and says nothing.",
			choices = [
				{ label = "Take it apart to the last rivet", effect = { "trait": { upkeep = -0.08 } } },
				{ label = "Let it sing", effect = { "trait": { army_dmg = 0.08, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "Three fingers",
			text = "A valve took three fingers of the left hand. The Master of Engines asks for a hook, a file and a quiet hour.",
			choices = [
				{ label = "A hook of good steel", effect = { "trait": { hero_dmg = 0.12 } } },
				{ label = "A better valve", effect = { "trait": { army_armour = 1 } } },
			],
		},
	],
	"grand_lancer": [
		{
			trigger = { level = 2 },
			title = "The horse that would not turn",
			text = "The old charger has begun to run at the guns' smoke as if it were a hedge. It has never yet turned aside.",
			choices = [
				{ label = "Ride it still", effect = { "trait": { army_speed = 0.06, hero_hp = -0.06 } } },
				{ label = "Put it out to grass", effect = { "trait": { hero_hp = 0.1 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "A lance for a stranger",
			text = "A beaten rider asks for his lance back, to be buried with it. He is not dead yet and does not expect to be long about it.",
			choices = [
				{ label = "Give it to him", effect = { "trait": { army_morale = 0.08 } } },
				{ label = "Keep it over the tent door", effect = { "trait": { hero_dmg = 0.12 } } },
			],
		},
	],
	"navigator": [
		{
			trigger = { level = 2 },
			title = "The star that is not there",
			text = "The star ring shows a star where the sky is black. The Navigator has checked it on four nights. On the fifth it has moved nearer.",
			choices = [
				{ label = "Steer by it", effect = { "trait": { sight = 1, army_morale = -0.04 } } },
				{ label = "Scratch it off the ring", effect = { "trait": { army_morale = 0.06 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "The way home",
			text = "The men ask how far it is to the harbour they came from. The Navigator knows the number of days and knows that no harbour stands there any more.",
			choices = [
				{ label = "Tell them", effect = { "trait": { army_dmg = 0.08, army_morale = -0.04 } } },
				{ label = "Say it is not far", effect = { "trait": { army_speed = 0.06 } } },
			],
		},
	],
	"chain_warden": [
		{
			trigger = { level = 2 },
			title = "The link that opened",
			text = "One of the converted slips his chain at night and is found at dawn still sitting beside it. He says he only wanted to know if he could.",
			choices = [
				{ label = "Leave the chain off him", effect = { "trait": { army_morale = 0.1, army_armour = -1 } } },
				{ label = "Forge it shut", effect = { "trait": { army_armour = 1, army_morale = -0.05 } } },
			],
		},
		{
			trigger = { won = 3 },
			title = "What the fiend asked",
			text = "A called thing speaks to the Chain Warden in the voice of his brother and asks for one link less. He had no brother before the war.",
			choices = [
				{ label = "Take off one link", effect = { "trait": { army_dmg = 0.1, hero_hp = -0.08 } } },
				{ label = "Add ten", effect = { "trait": { army_morale = 0.08, army_speed = -0.05 } } },
			],
		},
		{
			trigger = { took = 1 },
			title = "The full cells",
			text = "The gaol of the taken town is crowded and the gaoler has run off with the bread. The prisoners look at the hooks on the wagon and grow quiet.",
			choices = [
				{ label = "Open the doors to whoever kneels", effect = { "trait": { upkeep = -0.08, army_morale = -0.04 } } },
				{ label = "Sell them back to their kin", effect = { "gold": 200, "trait": { army_morale = -0.03 } } },
			],
		},
	],

}

const SPELL_WAIT := 0.5 # seconds a mage waits before it looks again when its spell has no target (or a blast would hit as many own troops as foes)
## Spells (phase 7 Ruling 10), cast by a troop whose UNITS block has `spell`. kind: "heal" | "buff" | "area" | "curse" | "summon".
## Summon (Task 13d): unit (a `summoned` UNITS key), count called per cast within radius of the caster, max_alive of the caster's own at once, uses (0 = no limit), near (casts only with a foe this close).
## pick "shooter": a curse takes the nearest foe shooter or mage first. sacrifice: a heal takes this share of each heal from the nearest own `martyr` troop in reach. targets: how many own troops a heal mends; below: only troops under this health share; radius: metres of a buff or blast round its target; effect: an EFFECTS key it puts on; friendly: share of a blast's damage own troops take; morale: morale each foe hit loses; colour: the view's effect colour; fx: what the view draws (view/spell_fx.gd; look = motes (a heal's rising motes), pulse (a buff's ring pulse and motes), burst (an area spell: a missile {speed m/s, arc share, size m} from the caster, then fire and smoke over the radius), wisps (a curse), circle (a summon's ground circle and smoke)); ai_dps: what a cast gives on average per second (the computer's odds); desc: the help page's words.
const SPELLS := {
	"repair": {
		name = "Repair",
		kind = "heal",
		craft = true, # no magic: the panel says so
		machines = true, # machines only, which no other heal touches
		otherwise = "hand_grenade", # what he does when there is nothing to mend
		targets = 1,
		below = 0.95,
		radius = 0.0,
		effect = "",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#ffb050"),
		fx = { look = "motes" },
		ai_dps = 4.0, # a guess
		short = "mends machines, else throws grenades",
		desc = "mends the most damaged own machine in reach by his power; with none to mend he throws a grenade that hurts everyone within 2.4 m for his power, and he waits while as many own troops stand there as foes.",
	},
	"hand_grenade": {
		name = "Grenade",
		kind = "area",
		craft = true,
		targets = 0,
		below = 1.0,
		radius = 2.4,
		effect = "",
		friendly = 1.0,
		morale = 0.0,
		colour = Color("#ffb45a"),
		fx = { look = "burst", missile = { speed = 22.0, arc = 0.3, size = 0.2 } },
		ai_dps = 4.0, # a guess
		short = "bursts among the foes in front of him",
		desc = "hurts everyone within 2.4 m of a point just beyond the nearest foe in reach for his power, own troops as hard.",
	},
	"quick_match": {
		name = "Quick match",
		kind = "buff",
		craft = true,
		guns = true, # troops with `powder` only
		targets = 1,
		below = 1.0,
		radius = 11.0,
		effect = "quick_match",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#ffd890"),
		fx = { look = "pulse" },
		ai_dps = 0.0,
		short = "the guns near him load faster",
		desc = "own guns within 11 m of the own gun nearest the foe load x1.3 as fast for 9 s, the machines among them too.",
	},
	"mend": {
		name = "Mend",
		kind = "heal",
		targets = 3,
		below = 0.95,
		radius = 0.0,
		effect = "",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#ffd47a"),
		fx = { look = "motes" },
		ai_dps = 6.0, # measured 5.84 health/s at the Lamp Sister's 20 a target (mage_check 4/5)
		short = "heals the worst wounded near it",
		desc = "heals the 3 most wounded own troops in reach (the Captain too, below 95 % health) by its power each, never above full health.",
	},
	"steadfast": {
		name = "Steadfast",
		kind = "buff",
		targets = 1,
		below = 1.0,
		radius = 9.0,
		effect = "steadfast",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#9fc3ff"),
		fx = { look = "pulse" },
		ai_dps = 0.0,
		short = "armour and courage for the men nearest the foe",
		desc = "own troops within 9 m of the own troop nearest the foe get +2 armour and lose half as much morale for 8 s.",
	},
	"grave_fire": {
		name = "Grave-fire",
		kind = "area",
		targets = 0,
		below = 1.0,
		radius = 3.25,
		effect = "",
		friendly = 0.5,
		morale = 0.0, # phase E Task 11 mage_check: 3 -> 0 (3 won 5/5 in about 120 s; 0 at power 35: 3/5)
		colour = Color("#7fe05a"),
		fx = { look = "burst", missile = { speed = 30.0, arc = 0.3, size = 0.45 } },
		ai_dps = 7.0,
		short = "burns the foes in front of it",
		desc = "burns everyone within 3.25 m of a point just beyond the nearest foe in reach for its power (own troops x0.5); it waits while as many own troops stand there as foes.",
	},
	"rot": {
		name = "Rot",
		kind = "curse",
		targets = 1,
		below = 1.0,
		radius = 0.0,
		effect = "rot",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#c27ee8"),
		fx = { look = "wisps" },
		ai_dps = 3.5,
		short = "weakens the strongest foe in reach",
		desc = "strikes the foe in reach with the most health (the Captain first, one not rotting yet) for its power; it then deals x0.6 and takes x1.4 damage for 12 s.",
	},
	"war_horn": {
		name = "War horn",
		kind = "buff",
		targets = 1,
		below = 1.0,
		radius = 12.0,
		effect = "frenzy",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#e0a050"),
		fx = { look = "pulse" },
		ai_dps = 0.0,
		short = "speed and harder blows for the men nearest the foe",
		desc = "own troops within 12 m of the own troop nearest the foe move x1.2 as fast and deal x1.2 damage for 8 s.",
	},
	"ash_storm": {
		name = "Ash storm",
		kind = "area",
		targets = 0,
		below = 1.0,
		radius = 5.0,
		effect = "",
		friendly = 1.0, # the Cult burns its own as hard
		morale = 0.1, # shakes each foe regiment hit once (phase E Task 11 mage_check: 3 -> 0.1; 0 1/5, 0.05 2/5, 0.1 4/5, 0.25 5/5)
		colour = Color("#ff7a2a"),
		fx = { look = "burst", missile = { speed = 36.0, arc = 0.35, size = 0.6 } },
		ai_dps = 4.5, # measured 4.55 (mage_check)
		short = "burns and frightens the foes in front of it",
		desc = "burns everyone within 5 m of a point just beyond the nearest foe in reach for its power, own troops x1 as hard, and shakes each foe regiment hit (-0.1 morale); it waits while as many own troops stand there as foes.",
	},
	"blind": {
		name = "Blind",
		kind = "curse",
		pick = "shooter", # the nearest foe shooter or mage first (BattleSim._cursed_before), not the most health
		targets = 1,
		below = 1.0,
		radius = 0.0,
		effect = "blind",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#d8d0a8"),
		fx = { look = "wisps" },
		ai_dps = 4.0, # measured 3.97 (mage_check)
		short = "blinds foe shooters and mages",
		desc = "strikes the nearest foe shooter or mage in reach (else the nearest foe; one not blind yet) for its power; it then reaches x0.6 as far and attacks half as fast for 18 s.",
	},
	"ember_mend": {
		name = "Ember mend",
		kind = "heal",
		targets = 3,
		below = 0.95,
		radius = 0.0,
		effect = "",
		friendly = 0.0,
		morale = 0.0,
		sacrifice = 0.5, # share of each heal taken from the nearest own martyr troop in reach (UNITS martyr), never below 1 health
		colour = Color("#ff9a5a"),
		fx = { look = "motes" },
		ai_dps = 5.0, # measured 4.89 health/s (mage_check, spearmen and zealots)
		short = "heals the wounded with the life of its own zealots",
		desc = "heals the 3 most wounded own troops in reach (below 95 %) by its power, never above full; half of each heal is taken from the nearest own Zealot, Flagellant, Ashguard or Pyre Warden in reach (none: no heal) and never kills it.",
	},
	"call_fiends": {
		name = "Call fiends",
		kind = "summon",
		unit = "ash_fiend",
		count = 2, # phase E Task 11 mage_check (regiments; was 4): 4/5, 8/10 with max_alive 3
		max_alive = 3, # of this caster's own at once (phase E Task 11; was 8)
		uses = 0, # 0 = every attack_time for the whole battle
		near = 60.0, # casts only with a foe this close
		targets = 0,
		radius = 3.0,
		effect = "",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#e04a2a"),
		fx = { look = "circle" },
		ai_dps = 8.0, # a guess: the fiends it keeps alive count in the odds themselves once called
		short = "calls Ash Fiends to fight for you",
		desc = "with a foe within 60 m, calls 2 Ash Fiends within 3 m, at most 3 of its own alive.",
	},
	"bind_horror": {
		name = "Bind horror",
		kind = "summon",
		unit = "bound_horror",
		count = 1,
		max_alive = 1,
		uses = 1, # once per battle
		near = 60.0,
		targets = 0,
		radius = 3.0,
		effect = "",
		friendly = 0.0,
		morale = 0.0,
		colour = Color("#a04ae0"),
		fx = { look = "circle" },
		ai_dps = 10.0, # a guess, as call_fiends
		short = "binds one huge demon, once a battle",
		desc = "once per battle, with a foe within 60 m, binds one Bound Horror within 3 m of the caster: a huge demon whose blows hit up to 3 foes.",
	},
}


## The model key unit `key` is drawn with: its block's `model` (a hero type shares an existing model until Task 6 builds
## its own), else the key itself (view/unit_renderer.gd, view/map_view.gd, tests).
static func model_of(key: String) -> String:
	return UNITS.get(key, { }).get("model", key)


## What the shader adds to the 6-bit clip ids of a model of `rig` (CLIP_PAGE).
static func clip_page(rig: String) -> int:
	return CLIP_PAGE if rig == "engine" else 0


## The rig a troop's model is drawn with (phase 10 Part 2): its block's `rig`, else man (infantry, shooters, mages, heroes),
## engine (`engine`), none (structures), rider (cavalry: a man on a horse, a centaur); the data says beast (a horse or hound
## without a rider) and giant. GAITS names the rigs that have clips.
static func rig_of(key: String) -> String:
	var d: Dictionary = UNITS[key]
	if d.has("rig"):
		return d.rig
	if d.get("cls", "") == "structure":
		return "none"
	if d.get("engine", false):
		return "engine"
	return "rider" if d.get("cls", "") == "cav" else "man"


## What a melee blow of `key` sounds like (a pool of BattleAudio.CLIPS): its `blow`, else by its rig and clip. `side_arm` in a
## block: the model carries a short weapon a shooter takes in his fist when a foe reaches him (tools/blender/units.py gear).
static func blow_of(key: String) -> String:
	var d: Dictionary = UNITS[key]
	if d.has("blow"):
		return d.blow
	var by_rig: String = { beast = "claw", giant = "smash" }.get(rig_of(key), "")
	if by_rig != "":
		return by_rig
	if d.cls == "mage":
		return "club"
	return "spear" if attack_clip_of(key) == "thrust" else "sword"


## The ANIM clip a troop plays when it hits (a name without its rig: `clip_for` completes it): its block's `attack_clip`, else
## its missile's `clip` (arrow: shoot; bolt: crossbow; hex: hex; javelin, sling stone: throw), cast for a mage, thrust for a troop that braces
## (spear and halberd men), else strike. "" for a rig with no blow of its own (an engine without `attack_clip`).
static func attack_clip_of(key: String) -> String:
	var d: Dictionary = UNITS[key]
	if d.has("attack_clip"):
		return d.attack_clip
	if rig_of(key) in ["none", "engine"]:
		return ""
	if d.get("spell", "") != "":
		return "cast"
	if d.has("missile") and MISSILES[d.missile].has("clip"):
		return MISSILES[d.missile].clip
	return "thrust" if d.get("brace", false) else "strike"


## The one-shot clip `base` (strike, flinch, cast, fire ...) of a rig: the man's has its bare name, another rig's is
## "<rig>_<base>"; "" when the rig has none (it then plays nothing).
static func clip_for(rig: String, base: String) -> String:
	var n := base if rig == "man" else "%s_%s" % [rig, base]
	return n if ANIM.has(n) else ""


## The ABILITIES blocks of unit block `key`, in the order its `abilities` lists them (none for a troop).
static func abilities_of(key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: String in UNITS[key].get("abilities", []):
		out.append(ABILITIES[a])
	return out


## Every hero block's abilities, one entry each, in UNITS order (what the help page lists; the plates' first look).
static func hero_abilities() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: String in UNITS:
		if UNITS[u].cls == "hero":
			for a in abilities_of(u):
				if not out.has(a):
					out.append(a)
	return out


## The product of `field` over the effects `keys` (keys of `table`, EFFECTS unless a test passes its own); an effect without
## the field counts 1.0.
static func effect_product(keys: Array, field: String, table := EFFECTS) -> float:
	var m := 1.0
	for k: String in keys:
		m *= table[k].get(field, 1.0)
	return m


## The sum of `field` over the effects `keys`; an effect without the field counts 0.0.
static func effect_sum(keys: Array, field: String, table := EFFECTS) -> float:
	var m := 0.0
	for k: String in keys:
		m += table[k].get(field, 0.0)
	return m
const AI_CLASS_DPS := { "inf": 1.0, "rng": 20.0, "cav": 0.5, "mage": 1.0, "siege": 1.0 } # (phase 7 Ruling 17: a mage counts its spell's ai_dps, a sapper as infantry, an engine not at all: SideAI.power skips it) a troop's damage per second counts this much by class in the computer's odds (the weights Tasks 7 to 9 were tuned with, rng doubled in phase 4 Task 3 because bows fire half as fast: a bow counts what it did; auto-resolve's own field weights, CampaignData.AUTO_FIELD_CLASS_DPS, are fitted to fought battles and moved in Task 11)
## Weather (phase 10 Part 3, light: owner 2026-12-22). A battle's weather is a block of multipliers, read the same way for every
## kind (BattleSim.apply_weather at spawn, AutoResolve, SideAI's stall time, the campaign's map costs and sight): reach_mult x a
## shooter's reach (towers and mages too), reach_cap (0 = none) the most a shooter reaches in metres (engines keep theirs),
## ranged_dmg_mult x a shooter's damage, harm_mult x the power of a damaging (area) spell, mount_speed_mult x a rider's speed,
## engine_speed_mult x an engine's speed, impact_mult x charge impact, ai_stall_mult x the time the computer waits (AI_STALL),
## map_cost_mult x a campaign move's cost, sight cells added to an army's sight (negative = less). desc is the help page's words.
## look is what the battle view draws (WeatherFx; a key left out changes nothing, clear has none): fog_density / fog_colour (depth fog),
## sky_tint (the sky and its ambient light), light_mult x the sun and ambient energy, rain (drops per second, 0 = none), lightning
## (a flash every 8 to 20 s with thunder after it), loops (the sound clips under the battle, BattleAudio).
const WEATHER := {
	"clear": {
		name = "Clear",
		desc = "no effect.",
		reach_mult = 1.0,
		reach_cap = 0.0,
		ranged_dmg_mult = 1.0,
		misfire = 0.0,
		powder_reload = 1.0,
		harm_mult = 1.0,
		mount_speed_mult = 1.0,
		engine_speed_mult = 1.0,
		impact_mult = 1.0,
		ai_stall_mult = 1.0,
		map_cost_mult = 1.0,
		sight = 0,
		look = { },
	},
	"rain": {
		name = "Rain",
		desc = "wet strings and slick arrows: shooters reach 12 % less and hit 12 % softer, fire spells burn 15 % weaker. Guns keep both, but one shot in ten misfires and they reload 15 % slower. On the map a march costs 10 % more.",
		reach_mult = 0.88,
		reach_cap = 0.0,
		ranged_dmg_mult = 0.88,
		misfire = 0.1,
		powder_reload = 1.15,
		harm_mult = 0.85,
		mount_speed_mult = 1.0,
		engine_speed_mult = 1.0,
		impact_mult = 1.0,
		ai_stall_mult = 1.0,
		map_cost_mult = 1.1,
		sight = 0,
		look = { fog_density = 0.006, fog_colour = Color("#6a727c"), sky_tint = Color("#5c646e"), light_mult = 0.8, rain = 2400, lightning = false, loops = ["rain_loop"] },
	},
	"fog": {
		name = "Fog",
		desc = "nobody sees far: shooters and towers reach 55 m at most (engines keep their reach), and a waiting computer side waits 25 % longer. On the map armies see one cell less.",
		reach_mult = 1.0,
		reach_cap = 55.0,
		ranged_dmg_mult = 1.0,
		misfire = 0.0,
		powder_reload = 1.0,
		harm_mult = 1.0,
		mount_speed_mult = 1.0,
		engine_speed_mult = 1.0,
		impact_mult = 1.0,
		ai_stall_mult = 1.25,
		map_cost_mult = 1.0,
		sight = -1,
		look = { fog_density = 0.85, fog_span = 110.0, fog_colour = Color("#aab1b5"), sky_tint = Color("#a4abaf"), light_mult = 0.9, rain = 0, lightning = false, loops = [] },
	},
	"storm": {
		name = "Storm",
		desc = "rain's effects (guns: 15 % misfires, 25 % slower reload), and heavy mud: riders and engines move 15 % slower and a charge hits 15 % softer. On the map a march costs 30 % more.",
		reach_mult = 0.88,
		reach_cap = 0.0,
		ranged_dmg_mult = 0.88,
		misfire = 0.15,
		powder_reload = 1.25,
		harm_mult = 0.85,
		mount_speed_mult = 0.85,
		engine_speed_mult = 0.85,
		impact_mult = 0.85,
		ai_stall_mult = 1.0,
		map_cost_mult = 1.3,
		sight = 0,
		look = { fog_density = 0.01, fog_colour = Color("#454c55"), sky_tint = Color("#373e47"), light_mult = 0.6, rain = 4800, lightning = true, loops = ["wind_loop", "rain_loop"] },
	},
}
## The weather block of `kind` (clear for an unknown or empty one).
static func weather(kind: String) -> Dictionary:
	return WEATHER.get(kind, WEATHER.clear)


const AI_THINK_EVERY := 1.0 # seconds of sim time between a computer side's decisions
## The computer's field plan (phase 3, SideAI._field): it forms a line, shoots first and holds good ground. odds = its power over
## its foes' (SideAI.odds, Lanchester with AI_CLASS_DPS).
const AI_FORM_TIME := 6.0 # seconds before a strong side (odds >= AI_CHARGE_ODDS) closes: it forms up first
const AI_CHARGE_ODDS := 1.5 # at this odds, and after AI_FORM_TIME, every group charges
const AI_BROKEN := 0.35 # a foe with this routed share (or nobody fighting) is broken: every group charges
const AI_STALL := 60.0 # 30 before the battle pace (2026-11-21): the first half minute is forming up and long-range shooting now; seconds with almost no deaths (AI_STALL_SHARE) after which a waiting side closes anyway (two sides that both wait)
const AI_HOLDER_STALL := 120.0 # the same for a strong holder at a river: it waits longer for the foe to come, but not for ever (a person may sit)
## The stall rule counts a window as quiet for a side when fewer than this share of its living foes died in it (not "nobody died": at
## the battle pace a trickle of arrows kills a man every half minute and would keep two waiting sides waiting for ever).
const AI_STALL_SHARE := 0.03
const AI_HERO_LEASH := 14.0 # metres from his place behind the foot within which a computer's hero fights while his army holds or advances (SideAI._field plan.hero_at)
const AI_CART_GAP := 6.0 # metres from the end of the foot's line to the first cart that fires a fan (UNITS `volley`), and between two of them
const AI_RANGED_BEHIND := 6.0 # metres the ranged group stands behind the infantry's rear rank
const AI_WING_BEHIND := 10.0 # metres the cavalry's two wings stand behind the line's front when no wing point is free
const AI_RESERVE_WAIT := 20.0 # s a hard side's reserve holds back in engage unless half its line is in contact sooner (BUG-38)
const AI_RESERVE_BEHIND := 25.0 # metres a hard side's reserve bands hold behind the line (SideAI._field, AI_LEVELS.reserve)
const AI_ADVANCE_STEP := 8.0 # metres the infantry's anchor moves towards the foe each second while advancing
const AI_CHARGE_RANGE := 30.0 # an advancing side's infantry charge once its nearest foe is this close (the run-up)
const AI_HILL_REACH := 90.0 # a hill this near the side's centre (and nearer to it than to the foe) is good ground
const AI_HILL_ODDS := 1.0 # a side under this odds is weak: it wants a hill and stands in a shield wall (strong: not weak)
const AI_FLANK_MARGIN := 25.0 # metres beyond the foe line's end where the riders' wing point stands (SideAI._wing_point)
const AI_FLANK_ENGAGED := 0.2 # the riders charge when this share of the infantry has a foe in contact
const AI_FLANK_FOE_CAV := 40.0 # of two free wings, the one with fewer foe riders within this many metres of it wins
const AI_ENGAGED_GAP := 3.0 # a foe this close (edge to edge) is in contact
const AI_FLANK_CONTACT := 10.0 # riders waiting at the wing charge when a foe comes this close to one of them (a second's march; the wing point is AI_FLANK_MARGIN from the foe line)
const AI_ROUND_CLEAR := 8.0 # m riders riding to the wing point keep from any foe band: else they ride round it by a waypoint (SideAI._ride_round)
const AI_FLANK_STEADY := 5.0 # the wing point must move this far before the riders are sent to it again
# Regiment orders (phase E Task 7, SideAI._aim and _brace).
const HERO_AUTO_R := 30.0 # metres: a person's Captain who fights by himself (SimSide.hero_auto) goes for a foe this near; else he joins his own troops' fight
const AI_ABILITY_NEAR := 30.0 # metres: a hard side's hero uses its abilities when AI_LEVELS.ability_bands foe bands are this close (SideAI._use_abilities)
const AI_TARGET_SHARE := 1.0 # a foe band another own band already attacks counts (1 + this x those bands) times further away
const AI_BRACE_RANGE := 35.0 # metres from a braced (`brace`) foot band to foe riders at which it turns to face them while holding
const AI_BRACE_TURN := 0.7 # it turns once the riders stand outside this cosine of its ordered facing
# The river plan (phase 3 Task 9, SideAI._river_hold and _river_cross): the holder's infantry stand on dry ground in front of each crossing,
# the attacker covers it, then crosses.
const AI_BRIDGE_STANDOFF := 5.0 # metres from a crossing's edge, on the side's own bank, where its infantry holds
const AI_COVER_TIME := 10.0 # seconds the forcing side's archers cover the crossing before its infantry and riders cross
const AI_FORD_SHARE := 0.25 # share of the forcing infantry that takes the ford with the riders
const AI_BANK_EDGE := 1.5 # metres from the water's edge to the front rank of the archers on the bank (the slots stay dry)
const AI_BRIDGE_CAV_BACK := 25.0 # metres behind the holder's infantry posts where its riders wait
## Ladder columns of a besieger's Charge (phase 4 Ruling 8, phase 6 Ruling 6; BattleSim._ladder_columns for a person's
## Charge and the computer's, SideAI._attack, from the start): this share of the charging infantry goes to the ladders,
## at most AI_LADDER_COLUMN a ladder (a ladder feeds about one man every 2 s, a longer column only waits under tower
## fire), split evenly, a file out from each foot (LADDER_QUEUE_GAP); the rest and the computer's ranged troops go for
## the gate. The defender sends AI_LADDER_HELP infantry from the ground up the stairs to a ladder
## once attackers stand within AI_LADDER_ALERT metres of its foot.
const AI_LADDER_SHARE := 0.4
const AI_LADDER_COLUMN := 8
const AI_LADDER_HELP := 6
const AI_LADDER_ALERT := 10.0
## Several sides of a town (SideAI.deploy_siege, garrison_posts, _shift_walls). A computer-played besieger attacks one side for each AI_FRONT_MEN
## of his infantry (at most AI_LEVELS siege_fronts, and only sides with a gate); the main front gets AI_MAIN_FRONT times the men of another.
## The garrison counts the attackers within AI_SIEGE_NEAR metres of the town's inside; its shooters leave a quiet wall for a side with AI_WALL_FOES
## or more, each regiment at most every AI_WALL_SHIFT seconds.
const AI_FRONT_MEN := 120
const AI_MAIN_FRONT := 1.5
const AI_SIEGE_NEAR := 90.0
const AI_WALL_FOES := 20
const AI_WALL_SHIFT := 30.0

## Battle size (owner, 2026-11-14: 500 to 3000 units on the desktop, fallback about 1000). The setting multiplies every
## troop count; MAX_BATTLE_UNITS is the measured ceiling (docs/decisions.md "Battle size (phase 1)"), no battle ever
## spawns more.
## The arena grows with the unit count: ARENA_BASE holds ARENA_BASE_UNITS, the area grows in proportion.
const BATTLE_SIZES: Array[float] = [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0]
const BATTLE_SIZE_DEFAULT := 1.0
const MAX_BATTLE_UNITS := 2000
const ARENA_BASE := Vector2(160, 100)
const ARENA_BASE_UNITS := 400
## Field battles are fought on an arena this many times as long and wide as ARENA_BASE grown by the units (owner,
## 2026-11-16: room for tactics and formations); a siege keeps its arena until Phase B rebuilds the siege map. A field
## battle's terrain count grows with the area, so the ground is as crowded as before.
const FIELD_ARENA_SCALE := 2.0

## Siege: the city falls when attackers alone stand in the keep's yard for this many seconds, or when the defenders
## are all dead. The gate's strength is UNITS.gate.hp; a campaign passes its own per wall level.
const KEEP_TAKE_TIME := 10.0
## A siege that has not ended by this time (seconds) ends with the defender as winner: attackers that cannot reach
## anybody (only archers out of range of the walls) never make a battle that runs forever.
const SIEGE_TIME_LIMIT := 900.0
## The gate stands open to the defender's own units (they pass it, nobody else does); it is drawn open while one of
## them on the ground is within this many metres of its centre.
## Climbers open it from inside (BattleSim._gate_phase): GATE_OPENERS attackers who came down off the wall-top into the
## town, on the ground within GATE_OPEN_R of the inner gate point with no defender on the ground there, for
## GATE_OPEN_TIME seconds, open it for good (the way is open as after a break; the gate keeps its hit points).
const GATE_OPEN_R := 6.0
const GATE_OPENERS := 6
const GATE_OPEN_TIME := 5.0
