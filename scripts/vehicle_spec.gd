class_name VehicleSpec
extends Resource
## One car's numbers (2.1): what it weighs, how hard it pulls, how it is sprung and what it costs. There is one
## file per car in data/cars/<style>.tres; scripts/car.gd reads its handling from the spec and nothing else.
## The body is still lofted by CarModel from the style the spec names (so traffic, doors and parked cars are
## untouched), unless body_glb names a modelled body.
## Use from other scripts with a preload, so it works whether or not the editor has listed the class yet:
##     const Spec = preload("res://scripts/vehicle_spec.gd")
##     var sp: Spec = Spec.for_style("civic")
## The files for the 2.0.0 cars were written by tools/make_car_specs.gd from CarModel.STYLES and reproduce
## 2.0.0's handling exactly (tools/vehicle_spec_test.gd). Every 2.0.0 car drove its rear wheels, so they all
## say RWD: changing a hatchback to FWD changes how it drives and is a tuning decision, not a data fix.

enum Drive { FWD, RWD, AWD }

const DIR := "res://data/cars/"
## Share of top speed at the top of each gear: the same five-speed box the engine sound uses.
const GEAR_TOPS := [0.24, 0.41, 0.59, 0.79, 1.0]
## How far the springs sag under the car's own weight: SAG_A / stiffness + SAG_B metres (measured on the
## civic: 0.0945 m at stiffness 42, 0.064 m at 68.5).
const SAG_A := 3.31
const SAG_B := 0.0157

## What the spec adds to CarModel.STYLES for the 2.0.0 cars: an invented name, a class, the lock-up's price,
## engine size (litres: under SMALL_ENGINE_L a stage 3 turbo runs hot), redline and idle (as the engine sound).
const EXTRA := {
	"hatch": {"name": "Halden Pico", "class": "city", "price": 400, "litres": 1.2, "red": 6500.0, "idle": 850.0},
	"civic": {"name": "Sorrel Vantis", "class": "hot_hatch", "price": 1500, "litres": 2.0, "red": 6500.0, "idle": 850.0},
	"fiesta": {"name": "Wexley Mote", "class": "supermini", "price": 900, "litres": 1.4, "red": 6500.0, "idle": 850.0},
	"golf": {"name": "Kessler Tor", "class": "hatch", "price": 1800, "litres": 1.8, "red": 6500.0, "idle": 850.0},
	"wedge": {"name": "Castellan V12", "class": "supercar", "price": 18000, "litres": 6.2, "red": 8200.0, "idle": 1000.0},
	"gt": {"name": "Aldermoor GT8", "class": "grand_tourer", "price": 9000, "litres": 5.0, "red": 7000.0, "idle": 750.0},
	"van": {"name": "Stroudley Hauler", "class": "van", "price": 2200, "litres": 2.2, "red": 4400.0, "idle": 750.0},
	"suv": {"name": "Garrow Ridge", "class": "suv", "price": 2600, "litres": 2.0, "red": 4400.0, "idle": 750.0},
	"estate": {"name": "Wexley Longacre", "class": "estate", "price": 1600, "litres": 1.8, "red": 6500.0, "idle": 850.0},
}
const SMALL_ENGINE_L := 2.5

@export_group("Identity")
@export var style_name := "civic"          ## the CarModel style that gives the body
@export var display_name := ""             ## invented name shown in menus
@export var car_class := "hatch"
@export var price := 1000                  ## pounds at the lock-up
@export_file("*.glb") var body_glb := ""   ## optional modelled body in place of the lofted one

@export_group("Engine")
@export var mass := 1300.0                 ## kg
@export var power_kw := 80.0               ## at the flywheel
@export var efficiency := 0.62             ## share of it that reaches the road
@export var top_speed := 55.0              ## m/s; air drag is sized so the car tops out here
@export var launch_a := 4.5                ## m/s2 the tyres can put down from rest
@export var engine_n := 7000.0             ## 2.0.0's engine figure (kept for anything that reads it)
@export var engine_litres := 1.6
@export var drive: Drive = Drive.RWD
@export var gears := 5
@export var gear_tops := PackedFloat32Array(GEAR_TOPS)
@export var redline_rpm := 6500.0
@export var idle_rpm := 850.0

@export_group("Tyres and steering")
@export var grip := 1.0
@export var front_slip := 4.6              ## VehicleWheel3D friction slip, times grip
@export var rear_slip := 4.2
@export var turn_radius := 5.25            ## m: full lock is atan(wheelbase / turn_radius)

@export_group("Suspension")
@export var susp_rest := 0.2               ## m
@export var susp_travel := 0.2             ## m
@export var susp_stiffness := 42.0
@export var susp_max_force := 25000.0
@export var damp_compression := 2.2
@export var damp_relaxation := 2.8
@export var roll_influence := 0.12

@export_group("Wheels")
@export var wheel_radius := 0.325          ## m
@export var wheel_x := 0.76                ## m from the centre line to each wheel
@export var wheel_y := 0.52                ## m: height of the suspension's top mount in the car
@export var wheel_z_front := 1.365         ## m from the middle of the car to the front axle
@export var wheel_z_rear := 1.365          ## and back to the rear axle
@export var underside_y := 0.19            ## m: the lowest part of the body between the wheels (under the sills)

static var _cache := {}


## Power at the road, watts.
func power_w() -> float:
	return power_kw * 1000.0 * efficiency


## Air drag coefficient (force = drag * speed squared) that makes top_speed the top speed.
func drag_c() -> float:
	return power_w() / pow(top_speed, 3.0)


func wheelbase() -> float:
	return wheel_z_front + wheel_z_rear


func is_small_engine() -> bool:
	return engine_litres < SMALL_ENGINE_L


## How far the springs sag under the car at rest, for a given stiffness.
static func sag(stiffness: float) -> float:
	return SAG_A / maxf(stiffness, 1.0) + SAG_B


## Height of the car's origin above the road at rest on the standard suspension (negative: just under it).
func rest_origin_y() -> float:
	return wheel_radius - wheel_y + susp_rest - sag(susp_stiffness)


## Air under the sills at rest on the standard suspension, metres.
func ground_clearance() -> float:
	return underside_y + rest_origin_y()


## The spec for a style: data/cars/<style>.tres, or (no file) the same numbers straight from CarModel.
static func for_style(style: String) -> Resource:
	if _cache.has(style):
		return _cache[style]
	var sp: Resource = null
	var path := DIR + style + ".tres"
	if ResourceLoader.exists(path):
		sp = load(path)
	if sp == null or not (sp.get("style_name") is String):
		sp = from_style(style)
	sp.call("make_safe")
	_cache[style] = sp
	return sp


## Keep a hand-edited file from breaking the car: car.gd divides by these, and one zero there becomes a NaN
## that the physics never loses. Every shipped file is already inside these limits, so this changes nothing.
func make_safe() -> void:
	mass = maxf(mass, 50.0)
	power_kw = maxf(power_kw, 1.0)
	efficiency = clampf(efficiency, 0.05, 1.0)
	top_speed = maxf(top_speed, 5.0)
	launch_a = maxf(launch_a, 0.5)
	grip = maxf(grip, 0.1)
	turn_radius = maxf(turn_radius, 1.0)
	wheel_radius = maxf(wheel_radius, 0.05)
	susp_stiffness = maxf(susp_stiffness, 1.0)
	idle_rpm = maxf(idle_rpm, 100.0)
	redline_rpm = maxf(redline_rpm, idle_rpm + 500.0)
	if gear_tops.is_empty():
		gear_tops = PackedFloat32Array(GEAR_TOPS)
	for i in gear_tops.size():
		gear_tops[i] = clampf(gear_tops[i], 0.05, 1.0) if is_finite(gear_tops[i]) else 1.0


## Build a spec from CarModel's numbers for a style (the generator for the 2.0.0 cars, and the fallback).
static func from_style(style: String) -> Resource:
	var st: Dictionary = CarModel.spec(style)
	var ex: Dictionary = EXTRA.get(style, {})
	var sp: Resource = (load("res://scripts/vehicle_spec.gd") as GDScript).new()
	sp.style_name = style
	sp.display_name = String(ex.get("name", st.get("name", style)))
	sp.car_class = String(ex.get("class", "hatch"))
	sp.price = int(ex.get("price", 1000))
	sp.mass = float(st.mass)
	sp.power_kw = float(st.get("kw", 80.0))
	sp.efficiency = float(st.get("eff", 0.62))
	sp.top_speed = float(st.top)
	sp.launch_a = float(st.get("launch", 4.5))
	sp.engine_n = float(st.engine)
	sp.engine_litres = float(ex.get("litres", 1.6))
	sp.redline_rpm = float(ex.get("red", 6500.0))
	sp.idle_rpm = float(ex.get("idle", 850.0))
	sp.drive = Drive.RWD
	sp.grip = float(st.grip)
	sp.turn_radius = 5.9 if style in ["wedge", "gt"] else 5.25
	sp.wheel_radius = float(st.wr)
	sp.wheel_x = float(st.hw) - 0.14
	sp.wheel_z_front = float(st.wz)
	sp.wheel_z_rear = CarModel.rear_axle(st)
	sp.underside_y = float(st.get("sill_y", 0.225)) - 0.035
	return sp
