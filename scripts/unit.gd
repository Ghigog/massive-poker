class_name Unit
extends RefCounted
## One unit on the battlefield. Built from a unit type Dictionary (see units.gd).

var name: String
var family: String        # the troop it is a variant of, or its own name (Units.family)
var cost: int
var attack: int
var hp: int
var max_hp: int
var cooldown: int
var row: String           # "front" or "back"
var rows: Array           # the rows it may stand in (Units.move_row)
var ability               # "rebirth", "drunk", "wheel", "support" or null
var prefers               # name of the favourite target, or null
var rebirth: int          # % chance to be reborn (shop upgrades can raise it)
var loot: int             # % chance to drop chips when killed by your units
var charge: int
var bite: int
var bite_cooldown: int
var bite_charge := 0      # has to work up an appetite first
var shell: bool           # the Turtle's shell, until the wheel cracks it
var weakened := 0         # fights left of taking double damage (Harpy insults)
var role: String          # "support", "melee", "ranged" or "tank" (turn order, formation)
var acted := false        # had its turn in this fight (others prefer to hit those)
var taunt := false        # enemies must attack it first (tanks, the Protective Wall)
var poison := 0           # damage it takes at the start of each of its turns (Bees)
var poison_turns := 0     # ticks left before the poison wears off
var fortified := 0        # times a card fortified it (+Units.FORTIFY % max HP each)
var stunned := false      # Storm: sits out the next fight
var berserk := false      # Jungle Juice: melee deals Units.JUICE_BONUS % more next fight
var turns := 0            # turns it has had (the Frog cures every Units.CURE_EVERY)
var barrier := false
var drinking := false     # a Goblin made to drink: more damage, more misses (this fight)
var fire := 0             # the Phoenix's fire breath (back row, part B #6)      # Pietr's passive: blocks all damage for the next fight


func _init(unit_type: Dictionary, chosen_row := "") -> void:
	name = unit_type["name"]
	family = unit_type.get("base", name)
	cost = unit_type["cost"]
	attack = unit_type["attack"]
	hp = unit_type["hp"]
	max_hp = unit_type["hp"]
	cooldown = unit_type["cooldown"]
	row = chosen_row if chosen_row != "" else unit_type["rows"][0]
	rows = unit_type["rows"].duplicate()
	ability = unit_type.get("ability")
	prefers = unit_type.get("prefers")
	rebirth = unit_type.get("rebirth", Units.REBIRTH_CHANCE)
	loot = unit_type.get("loot", 0)
	fire = unit_type.get("fire", 0)
	charge = maxi(cooldown, Units.FIRE_COOLDOWN if fire else 0)  # newly recruited units are ready at once
	bite = unit_type.get("bite", 0)
	bite_cooldown = unit_type.get("bite_cooldown", 0)
	taunt = unit_type.get("taunt", false)
	shell = ability == "shell"
	role = unit_type.get("role", "melee")


func clone() -> Unit:
	# A copy for the battle preview (Units.preview_fight): changing it leaves this one alone.
	var copy := Unit.new({"name": name, "cost": cost, "attack": attack, "hp": hp,
			"cooldown": cooldown, "rows": rows})
	for property in get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value = get(property["name"])
			copy.set(property["name"], value.duplicate() if value is Array else value)
	return copy
