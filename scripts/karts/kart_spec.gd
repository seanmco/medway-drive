extends "res://scripts/vehicle_spec.gd"
## The numbers of a hire kart (2.8.0): a VehicleSpec (so the names are the cars') with what a kart has besides: its own rear
## wheels, brakes and clutch. data/karts/<name>.tres. No class_name: an updated game keeps the old exe's list of classes.
## mass is kart and driver together.

@export_group("Kart")
@export var wheel_radius_rear := 0.14
@export var wheel_x_rear := 0.59
@export var brake_a := 6.5                 ## m/s2 with the pedal down on dry tarmac
@export var push_back := 1.6               ## m/s backwards: no reverse gear, the driver pushes himself off with his feet
@export var clutch_rpm := 2100.0           ## the centrifugal clutch has taken up by here
@export var hold_a := 11.8                 ## m/s2 sideways that the steering asks for at most
@export var lock_deg := 24.0               ## the front wheels at full lock
@export var roll_a := 0.16                 ## m/s2 lost to the tyres rolling
@export var grass_grip := 0.55
@export var grass_drag := 2.2              ## m/s2 lost on grass, at speed


## Air drag that makes top_speed the top speed with the rolling drag taken off as well.
func drag_c() -> float:
	return maxf(power_w() / top_speed - mass * roll_a, 1.0) / (top_speed * top_speed)


## Push at speed v (m/s) with the pedal down, N.
func push_at(v: float) -> float:
	return minf(mass * launch_a, power_w() / maxf(v, 1.0))
