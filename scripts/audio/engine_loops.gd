extends Resource
## The recorded loops of one engine (2.9.0), written by tools/engine_loops_bake.gd and played by engine_live.gd.
## Order in every list: idle, then pulling at each step of grid, then trailing at each step. Every loop holds whole engine
## cycles, and its mix rate is 8 x its samples per cycle: at pitch 1 all turn at 960 rpm, so they stay in step.

@export var grid := PackedFloat32Array()
@export var a: Array[AudioStreamWAV] = []      ## exhaust (on Low: both layers in one)
@export var b: Array[AudioStreamWAV] = []      ## engine bay; empty on Low
@export var gain_a := PackedFloat32Array()     ## linear
@export var gain_b := PackedFloat32Array()
@export var start: AudioStreamWAV
@export var stop: AudioStreamWAV
@export var thump: AudioStreamWAV
@export var gain_start := 1.0
@export var gain_stop := 1.0
@export var gain_thump := 1.0
@export var eq := PackedFloat32Array()         ## dB, the 21 bands of AudioEffectEQ21: the body's own tone, which stands still
@export var idle := 850.0                      ## of the engine recorded; the car's own come from data/cars
@export var redline := 6500.0
@export var params := {}                       ## how this engine is driven: see engine_live.gd DEFAULTS
