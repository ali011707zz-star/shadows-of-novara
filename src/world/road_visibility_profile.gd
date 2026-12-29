class_name RoadVisibilityProfile
extends RefCounted
## Centralized Visibility Range & LOD Transition Profile (Shadows of Novara v0.15.0).
## Inspired by Godot Engine Official `3d/visibility_ranges` demo (MIT License).
## Guarantees roads, sidewalks, granite curbs, intersection markings, buildings, props & HLOD
## share a single coherent distance profile so asphalt NEVER stays visible while curbs/sidewalks vanish!

var quality_preset: String = "medium"

# Coherent road ensemble: asphalt, sidewalks & curbs ALWAYS share the exact same end distance
# so edges never reveal floating asphalt or voids during camera movement!
var road_surface_end: float = 490.0
var road_surface_margin: float = 38.0
var road_markings_end: float = 280.0
var road_markings_margin: float = 24.0
var road_manholes_end: float = 150.0

var building_detail_end: float = 450.0
var building_parapet_end: float = 410.0
var building_hvac_end: float = 340.0
var building_balcony_end: float = 240.0
var building_awning_end: float = 210.0
var landmark_end: float = 680.0

var prop_large_end: float = 185.0
var prop_small_end: float = 125.0
var tree_end: float = 230.0

var hlod_end: float = 2650.0
var fade_mode: GeometryInstance3D.VisibilityRangeFadeMode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

static func for_preset(preset: String, vis_end: float = 410.0) -> RoadVisibilityProfile:
	var p: RoadVisibilityProfile = RoadVisibilityProfile.new()
	p.quality_preset = preset.to_lower()
	var base_v: float = clampf(vis_end, 250.0, 560.0)
	# Keep road ensemble (asphalt + sidewalks + curbs) slightly BEYOND building vis_end
	# so the player never sees bare earth beneath a building or truncated sidewalk edges!
	p.road_surface_end = base_v + 90.0
	p.road_surface_margin = 35.0
	p.road_markings_end = clampf(base_v * 0.72, 190.0, 340.0)
	p.road_markings_margin = p.road_surface_margin
	p.road_manholes_end = clampf(base_v * 0.36, 105.0, 175.0)
	p.building_detail_end = base_v + 40.0
	p.building_parapet_end = base_v + 10.0
	p.building_hvac_end = base_v * 0.80
	p.building_balcony_end = clampf(base_v * 0.58, 160.0, 260.0)
	p.building_awning_end = clampf(base_v * 0.52, 145.0, 230.0)
	p.landmark_end = base_v + 260.0
	p.prop_large_end = clampf(base_v * 0.46, 130.0, 210.0)
	p.prop_small_end = clampf(base_v * 0.32, 95.0, 150.0)
	p.tree_end = clampf(base_v * 0.58, 165.0, 270.0)
	p.hlod_end = 2650.0
	# Use hysteresis margin (DISABLED fade_mode) on Mobile to prevent dither shimmer/overdraw on roads
	p.fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	p.road_markings_end = p.road_surface_end
	p.road_markings_margin = p.road_surface_margin
	return p

## Applies the exact synchronized road ensemble range to asphalt, sidewalks, and curbs.
func apply_road_ensemble(gi: GeometryInstance3D) -> void:
	if gi == null:
		return
	gi.visibility_range_begin = 0.0
	gi.visibility_range_begin_margin = 0.0
	gi.visibility_range_end = road_surface_end
	gi.visibility_range_end_margin = road_surface_margin
	gi.visibility_range_fade_mode = fade_mode

func apply_road_markings(gi: GeometryInstance3D) -> void:
	if gi == null:
		return
	gi.visibility_range_begin = 0.0
	gi.visibility_range_end = road_markings_end
	gi.visibility_range_end_margin = road_markings_margin
	gi.visibility_range_fade_mode = fade_mode

func apply_range(gi: GeometryInstance3D, end_dist: float, margin: float = 22.0) -> void:
	if gi == null:
		return
	gi.visibility_range_begin = 0.0
	gi.visibility_range_end = end_dist
	gi.visibility_range_end_margin = margin
	gi.visibility_range_fade_mode = fade_mode
