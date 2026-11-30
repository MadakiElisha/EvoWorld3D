extends Control
## View-only dashboard: reads the Simulation, draws history, warnings and the outcome banner.
## Press L in game for the family view: lineage legend + family-share history (Muller plot).

const MAX_SAMPLES := 240
const SAMPLE_EVERY := 50
const MAX_HERB := 700.0
const MAX_PRED := 160.0
const FAMILY_BANDS := 8          # families drawn per species; the rest is grey "other"
const OTHER := -1

var history_h: PackedFloat32Array = PackedFloat32Array()
var history_p: PackedFloat32Array = PackedFloat32Array()
var fam_h: Array = []            # per sample: {lineage id: count}, OTHER for the rest
var fam_p: Array = []
var last_sample_tick := -999999
var _last_sim: Simulation = null

func _process(_delta: float) -> void:
	var sim := _sim()
	if sim == null:
		return
	if sim != _last_sim:   # new world: start the graphs over
		_last_sim = sim
		history_h.clear()
		history_p.clear()
		fam_h.clear()
		fam_p.clear()
		last_sample_tick = -999999
	if sim.tick_count - last_sample_tick >= SAMPLE_EVERY:
		last_sample_tick = sim.tick_count
		var ct := sim.counts()
		history_h.push_back(float(ct.x))
		history_p.push_back(float(ct.y))
		fam_h.push_back(_family_sample(sim.lineage_summary(CreatureData.Species.HERB)))
		fam_p.push_back(_family_sample(sim.lineage_summary(CreatureData.Species.PRED)))
		if history_h.size() > MAX_SAMPLES:
			history_h.remove_at(0)
			history_p.remove_at(0)
			fam_h.remove_at(0)
			fam_p.remove_at(0)
	queue_redraw()

func _family_sample(summary: Array) -> Dictionary:
	var d := {}
	var other := 0
	for i in summary.size():
		if i < FAMILY_BANDS:
			d[summary[i].id] = summary[i].count
		else:
			other += summary[i].count
	if other > 0:
		d[OTHER] = other
	return d

func _scene() -> Node:
	return get_tree().current_scene

func _sim() -> Simulation:
	var scene := _scene()
	if scene == null or not ("sim" in scene):
		return null
	return scene.get("sim")

func _draw() -> void:
	var sim := _sim()
	if sim == null:
		return
	var scene := _scene()
	draw_rect(Rect2(8, 8, 380, 282), Color(0, 0, 0, 0.55))
	var font := ThemeDB.fallback_font
	var ct := sim.counts()
	var ts: int = scene.get("time_scale")
	var tps: float = scene.get("actual_tps")
	var target := 8.0 * ts
	var speed_col := Color.WHITE if tps >= target * 0.9 or tps == 0.0 else Color(1.0, 0.75, 0.3)
	draw_string(font, Vector2(18, 28), "tick %d   %dx  (%.0f/%.0f tps)   brains %s" % [sim.tick_count, ts, tps, target, "ON" if sim.brain_mode == 1 else "off"], HORIZONTAL_ALIGNMENT_LEFT, 360, 13, speed_col)
	var gh := sim.gene_averages(0)
	var gp := sim.gene_averages(1)
	draw_string(font, Vector2(18, 46), "herb %d  spd %.2f sns %.2f met %.2f" % [ct.x, gh.x, gh.y, gh.z], HORIZONTAL_ALIGNMENT_LEFT, 360, 13, Color(0.5, 1.0, 0.55))
	draw_string(font, Vector2(18, 62), "pred %d  spd %.2f sns %.2f met %.2f" % [ct.y, gp.x, gp.y, gp.z], HORIZONTAL_ALIGNMENT_LEFT, 360, 13, Color(1.0, 0.45, 0.75))
	draw_string(font, Vector2(18, 78), "1-4 speed | space rand | N next island | H/P spawn | C/D cull", HORIZONTAL_ALIGNMENT_LEFT, 360, 11, Color(0.75, 0.75, 0.75))
	draw_string(font, Vector2(18, 92), "V follow / Tab next | L families | B brains | F7 train | F9 lab", HORIZONTAL_ALIGNMENT_LEFT, 360, 11, Color(0.75, 0.75, 0.75))
	_draw_curve(history_h, Color(0.45, 1.0, 0.55), MAX_HERB)
	_draw_curve(history_p, Color(1.0, 0.35, 0.65), MAX_PRED)
	_draw_tools(font, scene)
	_draw_follow(font, scene)
	if scene.get("color_mode") == 1:
		_draw_families(font, sim)
	_draw_outcome(font, scene, sim)

func _draw_tools(font: Font, scene: Node) -> void:
	var y := 256.0
	var trainer = scene.get("trainer")
	if trainer != null:
		draw_string(font, Vector2(18, y), "training brains… %d%%" % int(trainer.progress * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 360, 12, Color(0.6, 0.85, 1.0))
		y += 14
	var lab = scene.get("lab")
	if lab != null:
		draw_string(font, Vector2(18, y), "balance lab… %d%%" % int(lab.progress * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 360, 12, Color(0.6, 0.85, 1.0))

## One line about the creature the camera is following.
func _draw_follow(font: Font, scene: Node) -> void:
	var c: CreatureData = scene.get("fp_target")
	if c == null:
		return
	var sp := "HERBIVORE" if c.species == CreatureData.Species.HERB else "PREDATOR"
	var txt := "following %s · family #%d · generation %d · age %d · energy %.0f · babies %d" % [sp, c.lineage, c.generation, c.age, c.energy, c.offspring]
	var y := get_viewport_rect().size.y - 24.0
	draw_rect(Rect2(8, y - 18, 560, 26), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(14, y - 11, 12, 12), CreatureData.lineage_color(c.lineage))
	draw_string(font, Vector2(32, y), txt, HORIZONTAL_ALIGNMENT_LEFT, 530, 13, Color.WHITE)

## Right-hand panel: who's winning, by family.
func _draw_families(font: Font, sim: Simulation) -> void:
	var w := 380.0
	var x := get_viewport_rect().size.x - w - 8.0
	var herbs := sim.lineage_summary(CreatureData.Species.HERB)
	var preds := sim.lineage_summary(CreatureData.Species.PRED)
	var h := 50.0 + (8 + 90 + 16 + 16 * mini(herbs.size(), 4)) + 10 + (8 + 50 + 16 + 16 * mini(preds.size(), 3)) - 6
	draw_rect(Rect2(x, 8, w, h), Color(0, 0, 0, 0.55))
	draw_string(font, Vector2(x + 10, 28), "FAMILIES   (L to switch back to species colors)", HORIZONTAL_ALIGNMENT_LEFT, w - 20, 13, Color.WHITE)
	var y := _draw_family_block(font, x, 50.0, "herbivores", herbs, fam_h, 90.0)
	_draw_family_block(font, x, y + 10.0, "predators", preds, fam_p, 50.0)

func _draw_family_block(font: Font, x: float, y: float, label: String, summary: Array, hist: Array, chart_h: float) -> float:
	var total := 0
	for e in summary:
		total += e.count
	draw_string(font, Vector2(x + 10, y), "%s: %d families alive" % [label, summary.size()], HORIZONTAL_ALIGNMENT_LEFT, 360, 12, Color(0.85, 0.85, 0.85))
	y += 8.0
	_draw_muller(Rect2(x + 10, y, 360, chart_h), hist)
	y += chart_h + 16.0
	for i in mini(summary.size(), 4 if chart_h > 60.0 else 3):
		var e: Dictionary = summary[i]
		draw_rect(Rect2(x + 10, y - 10, 11, 11), CreatureData.lineage_color(e.id))
		draw_string(font, Vector2(x + 28, y), "#%d   %d (%.0f%%)   up to gen %d" % [e.id, e.count, 100.0 * e.count / maxi(total, 1), e.max_gen], HORIZONTAL_ALIGNMENT_LEFT, 340, 12, Color.WHITE)
		y += 16.0
	return y

## Family share over time: each column is one sample, stacked by family.
## Bands keep a fixed order (by family ID) so a family reads as one continuous ribbon.
func _draw_muller(r: Rect2, hist: Array) -> void:
	draw_rect(r, Color(0.1, 0.1, 0.12, 0.8))
	if hist.is_empty():
		return
	var col_w := r.size.x / MAX_SAMPLES
	for i in hist.size():
		var d: Dictionary = hist[i]
		var total := 0
		for k in d:
			total += d[k]
		if total == 0:
			continue
		var ids := d.keys()
		ids.sort()                      # OTHER (-1) sorts first -> drawn at the bottom
		var yb := r.end.y
		for k in ids:
			var hgt: float = r.size.y * d[k] / total
			var col := Color(0.35, 0.35, 0.38) if k == OTHER else CreatureData.lineage_color(k)
			draw_rect(Rect2(r.position.x + i * col_w, yb - hgt, col_w + 0.5, hgt), col)
			yb -= hgt

func _draw_outcome(font: Font, scene: Node, sim: Simulation) -> void:
	var judge = scene.get("judge")
	if judge == null:
		return
	var warn: String = judge.warning(sim)
	if warn != "":
		draw_string(font, Vector2(18, 236), warn, HORIZONTAL_ALIGNMENT_LEFT, 360, 12, Color(1.0, 0.6, 0.3))
	if judge.outcome == "":
		return
	var win: bool = judge.outcome == "STEWARD"
	draw_string(font, Vector2(150, 140), judge.outcome, HORIZONTAL_ALIGNMENT_LEFT, 360, 36, Color(0.5, 1.0, 0.5) if win else Color(1.0, 0.35, 0.35))
	draw_string(font, Vector2(150, 162), judge.reason, HORIZONTAL_ALIGNMENT_LEFT, 230, 12, Color.WHITE)

func _draw_curve(history: PackedFloat32Array, color: Color, maxv: float) -> void:
	if history.size() < 2:
		return
	var pts := PackedVector2Array()
	for i in history.size():
		var x := 18.0 + i * (350.0 / MAX_SAMPLES)
		var y := 220.0 - (history[i] / maxv) * 110.0
		pts.append(Vector2(x, y))
	draw_polyline(pts, color, 2.0)
