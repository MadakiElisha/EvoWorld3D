class_name CreatureData
extends RefCounted
## One creature's entire existence: position, energy, genes, species, vigilance.

enum Species { HERB, PRED }

var species: int = Species.HERB
var x: float = 0.0
var z: float = 0.0
var energy: float = 60.0
var age: int = 0
var wander_angle: float = 0.0
var alive: bool = true
var cooldown: int = 0
var alert_ticks := 0   # vigilance memory: >0 = head up; 0 = grazing (ambushable)
var threat: CreatureData = null   # cached nearest predator (herbivores)
var target: CreatureData = null   # cached nearest prey (predators)
var scan_timer := 0
var heading: float = 0.0   # yaw the body faces (radians)
var distance_walked := 0.0
var offspring := 0         # lifetime births (fitness signal, inspector data)
var lineage := -1          # family ID: inherited from the parent, new for every founder
var generation := 0        # 0 = founder, parent's generation + 1 for babies
var cell := -1             # spatial-grid bucket (owned by Simulation)

# Genes (mutate on reproduction)
var speed: float = 1.0
var sense: float = 1.5
var metabolism: float = 1.0
var brain := PackedFloat32Array()   # Simulation.BRAIN_SIZE weights: 17 sensors -> 12 hidden -> 3 motor
var use_brain := false

# Render interpolation (previous tick's position)
var prev_x := 0.0
var prev_z := 0.0
var last_step := 0.0
var sprint_out := 0.0

## Stable, well-spread color per family (golden-ratio hue walk).
static func lineage_color(id: int, brightness := 1.0) -> Color:
	var hue := fposmod(id * 0.6180339887, 1.0)
	var sat := 0.55 + 0.35 * fposmod(id * 0.37, 1.0)
	return Color.from_hsv(hue, sat, clampf(brightness, 0.0, 1.0))
