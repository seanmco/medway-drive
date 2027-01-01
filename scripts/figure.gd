extends Node3D
## The one shared humanoid for every person in the game (roadmap 1.6.0): the on-foot player, pedestrians, the
## story cast. Original, built in code from a few shared low-poly meshes (capsules, spheres, boxes) on a named
## Node3D bone hierarchy, animated procedurally by a small state machine. Nothing is copied from any other game.
##
## INTEGRATION
##   const Figure = preload("res://scripts/figure.gd")
##   var f := Figure.new()                    # builds a default figure on _ready (or call configure() first)
##   f.configure(Figure.random_look(rng))     # or {"skin": "#c68a62", "top": "#2b4a7a", "height": 1.7, ...}
##   parent.add_child(f)
##   Each physics frame, whoever moves the person calls
##       f.set_motion(horizontal_speed_m_s, on_ground, vertical_speed)
##   and turns it with f.rotation.y (the figure faces its local -Z, Godot's forward).
##   One-shot / held actions: f.play("enter_car" | "exit_car" | "sit_drive" | "punch" | "block" | "knocked_down"
##   | "get_up" | "carry" | ""), where "" returns to idle/walk/run/jump/fall chosen from the motion.
##   One-shots emit action_finished(state); enter_car ends in sit_drive by itself.
##   Carrying: f.set_carry(0 none | 1 bag on the back | 2 two hands). Props go on f.attach("carry").
##   Attach points (Node3D, follow the animation): hand_l, hand_r, foot_l, foot_r, head, seat, carry.
##   footstep(side) fires on each footfall (for the footstep sounds, later).
##   main.gd does not need to call anything here directly; scripts/player.gd owns the player's figure.
##
## Cost: about 18 MeshInstance3D within LOD_DIST (40 m) of the camera, one shared far mesh beyond it (the
## renderer swaps them with visibility ranges, no script work), no per-frame allocation, and the pose is not
## computed at all when the figure is beyond LOD_DIST (checked four times a second).
##
## SKINNED CHARACTERS (2.0.0, docs/CHARACTERS.md). With `use_skinned` (default on, falls back to the capsule
## figure if the glbs are missing) a figure is the Blender character instead: char_base.glb's skeleton and clips
## (char_sam.glb for Sam), body head/hands + clothing parts from char_parts.glb (LOD0, within LOD0_DIST 12 m) and
## char_lod1.glb (LOD1, 12..40 m), and a textured far stand-in from char_far.glb beyond 40 m, all swapped by the
## renderer's visibility ranges. Clips: idle / walk (speed_scale = speed / 1.35 k) / run (speed / 3.6 k) / sit /
## car_get_in / car_get_out / punch / fall (held: knocked_down) / get_up / jump / block / carry_heavy /
## push_pushchair. Outfits are tinted per material key (skin, hair, top, legs, shoes, accessory, gloves) with
## cached duplicates of the textured materials (texture kept, albedo_color = look colour x 1.15).
## Extra look keys (all optional): "sex" "M"|"F", "outfit": [part names], "accessory", "gloves" colours,
## "prop": "prop_shopping_bag"|"prop_handbag"|"prop_walking_stick"|"pushchair", "hand": "R"|"L",
## "prop_colour", "far": "Far_<name>", "model": "sam", "cast": cast id. A look with none of these gets an outfit
## chosen from its colours (deterministic, so a ragdoll of the same look wears the same clothes); a look whose
## "top" is a cast.json character's top (or a TOP_OUTFITS colour: police.gd's officers) gets that outfit
## (CAST_OUTFITS); an empty look is Sam.
## Overlays set by other scripts: passenger_pose (car_entry.gd: hands in the lap while sitting), hold_l
## (player.gd: the left arm holds the torch out). A one-shot started with action_t > 0 (a cancelled get-in backing
## out) starts its clip from that point.
## Static helpers for other scripts: outfit_for(look), REF_LOOKS (the eight reference pedestrians),
## far_mesh(name), far_key_mesh(name) (one-surface far mesh with the material key in COLOR.r, for MultiMeshes).
## Animation LOD: clips advance every frame within 12 m, every other frame to 40 m, not at all beyond.
## The pose channels (_c / _apply, climb.gd) still work: set_external_pose(true) makes the skeleton follow them.

##
## NEW CHARACTERS (look key "model": a name in NEW_MODELS). One glb per character, made by char_convert.py: the bones carry the
## names and rest directions of char_base.glb (plus fingers and Spine2), so the clips, every procedural layer, the ragdoll and
## the attach points work on it as they are. In the glb the game's movements are the clips mv_<name>, carried over for this
## body's lengths; the character's own clips keep their names and are played as "own/<name>" (play_own()). Look key "night":
## the night clothes. These models are made to size: the look's "height" and "build" do not change them ("scale" does). The
## cast in CAST_MODELS get theirs without a "model" key; a character whose files are missing looks as before.
## Loading takes a moment: request_new() when a loading screen comes up, load_new() before it goes.
## Sam and Kit have two looks each, chosen by SAM_LOOK and KIT_LOOK below. A character with "face" in its entry blinks by
## itself and moves its mouth while talk() lasts (voice_player.gd).

signal action_finished(state: String)
signal footstep(side: int)

const LOD_DIST := 40.0
const LOD0_DIST := 12.0
const FAR_END := 220.0
## The box of every body part and of the far stand-in, in the model's own metres. Visibility ranges are measured to its
## middle, so with one box for all the whole figure changes level at once (else feet and head change at different places).
const BODY_BOX := AABB(Vector3(-1.6, -0.7, -1.6), Vector3(3.2, 3.2, 3.2))
## Seconds for each one-shot action (enter / exit car match the 1.5 s door clips, docs/CHARACTERS.md).
const DUR := {"enter_car": 1.5, "exit_car": 1.5, "punch": 0.45, "get_up": 1.2}
## Actions that hold until play() is called with something else.
const HELD := ["sit_drive", "block", "knocked_down"]
const LOCO := ["idle", "walk", "run", "jump", "fall"]
const STATES := ["idle", "walk", "run", "jump", "fall", "enter_car", "exit_car", "sit_drive", "carry", "punch",
	"block", "knocked_down", "get_up"]
## Speed (m/s) above which the walk turns into a run.
const RUN_FROM := 2.9

# pose channels
const RY := 0         # rig height offset (m)
const RPITCH := 1     # whole rig pitch (lying down)
const SPINE := 2
const TWIST := 3
const HEAD := 4
const HIP_L := 5
const HIP_R := 6
const KNEE_L := 7
const KNEE_R := 8
const ANK_L := 9
const ANK_R := 10
const SH_L := 11
const SH_R := 12
const SHO_L := 13     # arm out to the side
const SHO_R := 14
const EL_L := 15
const EL_R := 16
const YAW := 17       # whole rig yaw
const HIPO_L := 18    # leg out to the side
const HIPO_R := 19
const RZ := 20
const NCH := 21

var state := "idle"
var action := ""          # the running one-shot or held action, "" when the motion decides
var action_t := 0.0       # 0..1 through a one-shot
var speed := 0.0
var grounded := true
var vy := 0.0
var carry := 0
var carry_hook := Callable()     # scripts/carry_pose.gd: called with the skeleton after every pose while something is carried
var crouch := false        # set by player.gd while crouched (stealth): the walk blends into a low crouch
var passenger_pose := false   # set by car_entry.gd: seated (sit_drive) with the hands in the lap, not on a wheel
## Set by scripts/karts/kart_driver.gd while seated in a kart: called with (this figure, its skeleton) after the clip and all else.
var pose_over := Callable()
var hold_l := false           # set by player.gd while a torch is in the left hand: that arm points forward
## Planted feet (2.2, the player only: player.gd sets both). A foot on the ground stays where it was put, at the height
## and slope of the ground under it (ground_probe: position -> Vector4 of the normal and the height), until the clip
## lifts it or the leg can reach no further; standing still, a foot left behind is brought up with a small step.
var foot_lock := false
var ground_probe := Callable()
var want_speed := -1.0       # the speed being made for (player.gd), so that a run starts and ends without a walk in it
var _crouch_w := 0.0
var height := 1.78
var build := 1.0
var look: Dictionary = {}

var rig: Node3D
var _hips: Node3D
var _spine: Node3D
var _chest: Node3D
var _head: Node3D
var _sh_l: Node3D
var _sh_r: Node3D
var _el_l: Node3D
var _el_r: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _kn_l: Node3D
var _kn_r: Node3D
var _an_l: Node3D
var _an_r: Node3D
var _bag: MeshInstance3D
var _far: MeshInstance3D
var _attach := {}
var _t := PackedFloat32Array()
var _c := PackedFloat32Array()
var _k := 1.0
var _phase := 0.0
var _clock := 0.0
var _lod_t := 0.0
var _near := true
var _run := 0.0
var _last_s := 0.0

static var _meshes := {}
static var _mats := {}

# ---------- skinned characters ----------
## Off: the capsule figure (tests, or if the character glbs fail to load).
static var use_skinned := true

const M_BASE := "res://assets/models/char_base.glb"
const M_PARTS := "res://assets/models/char_parts.glb"
const M_LOD1 := "res://assets/models/char_lod1.glb"
const M_SAM := "res://assets/models/char_sam.glb"
const M_FAR := "res://assets/models/char_far.glb"
const M_PROPS := "res://assets/models/char_props.glb"
const M_PUSHCHAIR := "res://assets/models/char_pushchair.glb"
const CAST_FILE := "res://data/story/cast.json"
const LOOPS := ["idle", "walk", "run", "sit", "block", "carry_heavy", "push_pushchair"]
## file (made by char_convert.py); mats: script with _material(source, near) (near: L0_ and L1_), "" for the glb's own materials; height: standing height
## to the top of the skull (m) and stride: against char_base's (char_convert.py prints both); near, mid: how far the L0_ and L1_
## meshes are drawn, L2_ from there on; day, night: the meshes (names without "L0_") worn only then, hide: never, all others always.
## Which Sam and which Kit the game shows. "old": the figures of 2.7.0. Sam "a" (the owner's choice, 31 Dec 2026); Kit "new".
const SAM_LOOK := "a"
const KIT_LOOK := "new"
## Havisham and the men in long cream coats, "old": the figures of 2.7.0 (the men: chosen by the owner, 31 Dec 2026).
const HAVISHAM_LOOK := "new"
const HAVISHAM_MEN := "new"
const NEW_SAM := {
	"a": {"file": "res://chars/sam_a.glb", "mats": "res://chars/char_mats.gd", "height": 1.766, "stride": 1.0269, "near": 9.0, "mid": 28.0, "face": true},
}
const NEW_KIT := {
	"new": {"file": "res://chars/kit.glb", "mats": "res://chars/char_mats.gd", "height": 1.726, "stride": 1.0058, "near": 9.0, "mid": 28.0, "face": true},
}
## Boz, Tay and Dex, each with a switch: "old": the figure of 2.7.0; "new": the model below. "stage": their files are read only when a
## mission has them (request_cast()) and dropped after it (drop_stage()); its value is the front of their material names.
const BOZ_LOOK := "new"
const TAY_LOOK := "new"
const DEX_LOOK := "new"
## Boz with the flat cap and checked scarf of 2.7.0 (true) or without (false).
const BOZ_CAP := false
static var NEW_CAST := {
	"boz": {"file": "res://chars/boz.glb", "mats": "res://chars/cast_mats.gd", "height": 1.735, "stride": 0.9963, "near": 9.0, "mid": 28.0, "face": true, "stage": "Boz", "hide": ["cap", "scarf", "hair_cap"]},
	"tay": {"file": "res://chars/tay.glb", "mats": "res://chars/cast_mats.gd", "height": 1.683, "stride": 0.9373, "near": 9.0, "mid": 28.0, "face": true, "stage": "Tay"},
	"dex": {"file": "res://chars/dex.glb", "mats": "res://chars/cast_mats.gd", "height": 1.816, "stride": 1.0644, "near": 9.0, "mid": 28.0, "face": true, "stage": "Dex"},
}
## The smaller story parts, all with one switch: "old": the figures of 2.7.0; "new": the models below, also with "stage".
## (Not in a release: MEDWAY_PARTS in the environment chooses instead.)
const PARTS_LOOK := "new"
const NEW_PARTS := {
	"lantern_a": {"file": "res://chars/lantern_a.glb", "mats": "res://chars/char_mats.gd", "height": 1.794, "stride": 1.0349, "near": 8.0, "mid": 26.0, "face": true, "stage": "LanternA"},
	"lantern_b": {"file": "res://chars/lantern_b.glb", "mats": "res://chars/char_mats.gd", "height": 1.723, "stride": 1.0067, "near": 8.0, "mid": 26.0, "face": true, "stage": "LanternB"},
	"lantern_c": {"file": "res://chars/lantern_c.glb", "mats": "res://chars/char_mats.gd", "height": 1.886, "stride": 1.0802, "near": 8.0, "mid": 26.0, "face": true, "stage": "LanternC"},
	"brook_a": {"file": "res://chars/brook_a.glb", "mats": "res://chars/char_mats.gd", "height": 1.802, "stride": 1.0494, "near": 8.0, "mid": 26.0, "face": true, "stage": "BrookA"},
	"brook_b": {"file": "res://chars/brook_b.glb", "mats": "res://chars/char_mats.gd", "height": 1.873, "stride": 1.0808, "near": 8.0, "mid": 26.0, "face": true, "stage": "BrookB"},
	"brook_c": {"file": "res://chars/brook_c.glb", "mats": "res://chars/char_mats.gd", "height": 1.712, "stride": 0.9906, "near": 8.0, "mid": 26.0, "face": true, "stage": "BrookC"},
	"len": {"file": "res://chars/len.glb", "mats": "res://chars/char_mats.gd", "height": 1.705, "stride": 0.9814, "near": 8.0, "mid": 26.0, "face": true, "stage": "Len"},
	"spanner": {"file": "res://chars/spanner.glb", "mats": "res://chars/char_mats.gd", "height": 1.752, "stride": 1.0116, "near": 8.0, "mid": 26.0, "face": true, "stage": "Spanner"},
	"col": {"file": "res://chars/col.glb", "mats": "res://chars/char_mats.gd", "height": 1.902, "stride": 1.1329, "near": 8.0, "mid": 26.0, "face": true, "stage": "Col"},
	"doreen": {"file": "res://chars/doreen.glb", "mats": "res://chars/char_mats.gd", "height": 1.555, "stride": 0.8421, "near": 8.0, "mid": 26.0, "face": true, "stage": "Doreen"},
	"ravi": {"file": "res://chars/ravi.glb", "mats": "res://chars/char_mats.gd", "height": 1.733, "stride": 0.9968, "near": 8.0, "mid": 26.0, "face": true, "stage": "Ravi"},
}
## The crews have three people each; the first one stands for the crew in the scenes (CAST_MODELS).
const CREW_MODELS := {"lantern_boys": ["lantern_a", "lantern_b", "lantern_c"], "brook_end": ["brook_a", "brook_b", "brook_c"]}
static var NEW_MODELS := {
	"robson": {"file": "res://robson/robson_hero.glb", "mats": "res://robson/robson_hero.gd", "height": 1.83, "stride": 1.068,
		"near": 9.0, "mid": 28.0, "day": ["shirt", "arms", "day"], "night": ["puffer", "night"]},
	"havisham": {"file": "res://chars/havisham.glb", "mats": "res://chars/char_mats.gd", "height": 1.704, "stride": 0.97, "near": 14.0, "mid": 42.0, "face": true},
	"havisham_man_a": {"file": "res://chars/hav_man_a.glb", "mats": "res://chars/char_mats.gd", "height": 1.865, "stride": 1.1073, "near": 12.0, "mid": 38.0, "face": true},
	"havisham_man_b": {"file": "res://chars/hav_man_b.glb", "mats": "res://chars/char_mats.gd", "height": 1.865, "stride": 1.0934, "near": 12.0, "mid": 38.0, "face": true},
	"havisham_man_c": {"file": "res://chars/hav_man_c.glb", "mats": "res://chars/char_mats.gd", "height": 1.865, "stride": 1.0942, "near": 12.0, "mid": 38.0, "face": true},
}
## Cast id -> NEW_MODELS name, used as soon as NEW_MODELS has it. An empty look is Sam. (The key "sam" is today's Sam: {"model": "sam"}.)
const CAST_MODELS := {"sam": "sam_ash", "kit": "kit_coty", "havisham": "havisham", "boz": "boz_guide", "tay": "tay_okafor", "dex": "dex_lomas", "mags": "mags_coat", "pete": "petal_pete",
	"lantern_boys": "lantern_a", "brook_end": "brook_a", "len": "len", "spanner": "spanner", "col": "col", "doreen": "doreen", "ravi": "ravi"}
## Which Mags the game shows. "old": the figure of 2.7.0; "new": the model below. (Not in a release: MEDWAY_MAGS in the environment
## chooses instead.) With "old" the new files are not loaded.
const MAGS_LOOK := "new"
const NEW_MAGS := {"file": "res://chars/mags.glb", "mats": "res://chars/char_mats.gd", "height": 1.628, "stride": 0.8908, "near": 9.0, "mid": 28.0, "face": true}
static var _mags_new := _choose_mags()


static func _choose_mags() -> bool:
	var m := MAGS_LOOK
	if OS.is_debug_build() and OS.has_environment("MEDWAY_MAGS"):
		m = OS.get_environment("MEDWAY_MAGS")
	if m == "new":
		NEW_MODELS["mags_coat"] = NEW_MAGS
	return m == "new"


## Which Pete the game shows. "old": the figure of 2.7.0; "new": the model below. (Not in a release: MEDWAY_PETE in the environment
## chooses instead.) With "old" the new files are not loaded.
const PETE_LOOK := "new"
const NEW_PETE := {"file": "res://chars/pete.glb", "mats": "res://chars/char_mats.gd", "height": 1.79, "stride": 1.0469, "near": 9.0, "mid": 28.0, "face": true}
static var _pete_new := _choose_pete()


static func _choose_pete() -> bool:
	var m := PETE_LOOK
	if OS.is_debug_build() and OS.has_environment("MEDWAY_PETE"):
		m = OS.get_environment("MEDWAY_PETE")
	if m == "new":
		NEW_MODELS["petal_pete"] = NEW_PETE
	return m == "new"




## Puts the chosen Sam and Kit into NEW_MODELS. (Not in a release: MEDWAY_SAM and MEDWAY_KIT in the environment choose instead,
## so that every test can be run with the old and the new figures.)
static func _static_init() -> void:
	var sam := SAM_LOOK
	var kit := KIT_LOOK
	if OS.is_debug_build():
		sam = OS.get_environment("MEDWAY_SAM") if OS.has_environment("MEDWAY_SAM") else sam
		kit = OS.get_environment("MEDWAY_KIT") if OS.has_environment("MEDWAY_KIT") else kit
	if NEW_SAM.has(sam):
		NEW_MODELS["sam_ash"] = NEW_SAM[sam]
	if NEW_KIT.has(kit):
		NEW_MODELS["kit_coty"] = NEW_KIT[kit]
	var looks := {"boz": BOZ_LOOK, "tay": TAY_LOOK, "dex": DEX_LOOK}
	if (OS.get_environment("MEDWAY_BOZ_CAP") == "1") if OS.is_debug_build() and OS.has_environment("MEDWAY_BOZ_CAP") else BOZ_CAP:
		NEW_CAST.boz["hide"] = ["hair"]
	for id: String in looks:
		var l: String = looks[id]
		if OS.is_debug_build() and OS.has_environment("MEDWAY_" + id.to_upper()):
			l = OS.get_environment("MEDWAY_" + id.to_upper())
		if l == "new" and NEW_CAST.has(id):
			NEW_MODELS[CAST_MODELS[id]] = NEW_CAST[id]
	if (OS.get_environment("MEDWAY_PARTS") if OS.is_debug_build() and OS.has_environment("MEDWAY_PARTS") else PARTS_LOOK) == "new":
		NEW_MODELS.merge(NEW_PARTS)
	if HAVISHAM_LOOK == "old":
		NEW_MODELS.erase("havisham")
	if HAVISHAM_MEN == "old":
		for m in ["havisham_man_a", "havisham_man_b", "havisham_man_c"]:
			NEW_MODELS.erase(m)


const TORCH_AT := Vector3(0, -0.04, 0.03)
const FAR_DIV := 8                    # beyond LOD_DIST a new character's clip goes on every so many frames
const TINT_KEYS := ["skin", "hair", "top", "legs", "shoes", "accessory", "gloves"]
const TINT_GAIN := 1.15
const APOSE := 0.61           # the rest pose's arms are this far out from the sides (rad)
const HAIRS_PARTS := ["short", "short_full", "long", "bun", "braids"]
const HATS := ["beanie", "flat_cap"]
const SAM_PARTS := ["Sam_head", "Sam_hands", "Sam_hoodie", "Sam_jeans", "Sam_trainers", "Sam_short"]

## The eight reference pedestrians (docs/CHARACTERS.md, tools/blender/char_preview.py LOOKS).
const REF_LOOKS := {
	"older_woman": {"sex": "F", "height": 1.62, "build": 1.0, "skin": "#e9bf9f", "top": "#2c3753", "legs": "#26272b",
		"shoes": "#4a3a2c", "hair": "#c9c5bf", "accessory": "#8a7a66", "gloves": "#6b5a48", "hair_style": "short",
		"outfit": ["quilted_coat", "office_trousers", "shoes", "short_full", "scarf", "gloves"],
		"prop": "prop_shopping_bag", "hand": "R", "prop_colour": "#b49a6a", "far": "Far_older_woman"},
	"teen": {"sex": "M", "height": 1.75, "build": 0.95, "skin": "#5a3825", "top": "#1b1c1f", "accessory": "#5a5c60",
		"legs": "#1b1c1f", "shoes": "#2c2e33", "hair": "#141110", "hair_style": "short",
		"outfit": ["tracksuit_top", "tracksuit_bottoms", "trainers", "short"], "far": "Far_teen"},
	"worker": {"sex": "M", "height": 1.82, "build": 1.05, "skin": "#e0b090", "top": "#d4e21e", "accessory": "#1f2a44",
		"legs": "#4a4a40", "shoes": "#5a4a38", "hair": "#5a3a22", "gloves": "#8a7a5a", "hair_style": "short",
		"outfit": ["hivis", "work_trousers", "boots", "beanie", "beard", "gloves"], "far": "Far_worker"},
	"young_woman": {"sex": "F", "height": 1.66, "build": 0.92, "skin": "#a86f4c", "top": "#2b2b2e", "legs": "#1c1c1f",
		"shoes": "#5a3e2a", "hair": "#1a1210", "accessory": "#6e5a4c", "hair_style": "long",
		"outfit": ["long_coat", "leggings", "boots_tall", "long", "scarf"],
		"prop": "prop_handbag", "hand": "L", "prop_colour": "#3a2e28", "far": "Far_young_woman"},
	"elderly_man": {"sex": "M", "height": 1.72, "build": 1.0, "skin": "#f1c7a5", "top": "#4a4632", "legs": "#5a4430",
		"shoes": "#4a3020", "hair": "#cfcac2", "accessory": "#6b6050", "hair_style": "short",
		"outfit": ["tweed_coat", "office_trousers", "shoes", "flat_cap", "scarf"],
		"prop": "prop_walking_stick", "hand": "R", "prop_colour": "#5a3a22", "far": "Far_elderly_man"},
	"office_woman": {"sex": "F", "height": 1.70, "build": 0.92, "skin": "#5a3825", "top": "#1c1c20", "legs": "#1f2233",
		"shoes": "#2a1e18", "hair": "#120e0c", "hair_style": "long",
		"outfit": ["office_coat", "office_trousers", "shoes", "braids"],
		"prop": "prop_handbag", "hand": "R", "prop_colour": "#3a2a26", "far": "Far_office_woman"},
	"stocky_man": {"sex": "M", "height": 1.78, "build": 1.14, "skin": "#8a5a3c", "top": "#3b4532", "legs": "#2a3548",
		"shoes": "#2c2c2c", "hair": "#16120f", "accessory": "#2a2c30", "hair_style": "short",
		"outfit": ["puffer", "jeans", "boots", "beanie", "beard"], "far": "Far_stocky_man"},
	"mum": {"sex": "F", "height": 1.64, "build": 0.95, "skin": "#a86f4c", "top": "#5a2a3a", "legs": "#2a3a55",
		"shoes": "#4a3a30", "hair": "#1a1210", "gloves": "#4a3a30", "hair_style": "long",
		"outfit": ["parka", "jeans", "boots", "bun", "gloves"],
		"prop": "pushchair", "prop_colour": "#3a3c40", "far": "Far_mum"},
}

## Story cast (data/story/cast.json ids): clothes for each character; hair follows the look's hair_style, using
## "hair" when the look's style is the cast's own ("hs").
const CAST_OUTFITS := {
	"kit": {"sex": "M", "outfit": ["hoodie", "jeans", "trainers"], "hs": "short", "hair": "short_full"},
	"mags": {"sex": "F", "outfit": ["parka", "work_trousers", "boots", "scarf"], "hs": "long", "hair": "bun"},
	"havisham": {"sex": "F", "outfit": ["long_coat", "office_trousers", "boots_tall", "scarf"], "hs": "long", "hair": "long"},
	"brice": {"sex": "M", "outfit": ["puffer", "work_trousers", "boots"]},
	"lantern_boys": {"sex": "M", "outfit": ["tracksuit_top", "tracksuit_bottoms", "trainers"]},
	"brook_end": {"sex": "M", "outfit": ["hoodie", "jeans", "boots"]},
	"hitchhiker": {"sex": "F", "outfit": ["long_coat", "leggings", "shoes"], "hs": "long", "hair": "long"},
	"boz": {"sex": "M", "outfit": ["tweed_coat", "office_trousers", "shoes", "flat_cap", "scarf"]},
	"tay": {"sex": "F", "outfit": ["tracksuit_top", "leggings", "trainers"], "hs": "long", "hair": "braids"},
	"dex": {"sex": "M", "outfit": ["hoodie", "tracksuit_bottoms", "trainers"]},
	"pete": {"sex": "M", "outfit": ["tracksuit_top", "tracksuit_bottoms", "trainers"]},
	"len": {"sex": "M", "outfit": ["parka", "work_trousers", "boots", "beanie", "beard", "gloves"]},
	"col": {"sex": "M", "outfit": ["tracksuit_top", "jeans", "trainers"]},
	"spanner": {"sex": "M", "outfit": ["hoodie", "work_trousers", "boots", "beanie"]},
	"doreen": {"sex": "F", "outfit": ["quilted_coat", "office_trousers", "shoes", "scarf", "gloves"], "hs": "short",
		"hair": "short_full", "prop": "prop_handbag", "hand": "R"},
	"ravi": {"sex": "M", "outfit": ["puffer", "jeans", "trainers"]},
	# crews without a cast entry of their own (scripts/crews.gd sets "cast" on their looks)
	"brice_men": {"sex": "M", "outfit": ["puffer", "work_trousers", "boots", "beanie"]},
	"havisham_men": {"sex": "M", "outfit": ["long_coat", "office_trousers", "shoes"]},
	"gate_lads": {"sex": "M", "outfit": ["tracksuit_top", "jeans", "trainers"]},
	"security": {"sex": "M", "outfit": ["puffer", "work_trousers", "boots"]},
	"police": {"sex": "M", "outfit": ["hivis", "office_trousers", "boots"]},
}
## Looks from scripts that set no "cast" (and are not in cast.json), matched by their top colour.
const TOP_OUTFITS := {"1a2230": "police"}     # police.gd foot officers

const ACC_COLS := ["#2a2a2c", "#5a5c60", "#6e5a4c", "#8a7a66", "#3d3f3c", "#7a1d22", "#2b4a7a", "#4a4632"]
const GLOVE_COLS := ["#3a3430", "#1c1c1e", "#6b5a48", "#2a2d33"]

static var _lib_state := 0           # 0 not loaded, 1 ready, -1 failed
static var _lib := {}                # mesh instance name -> [Mesh, Skin]
static var _scenes := {}             # "base" | "sam" -> PackedScene (kept so the clips stay loaded)
static var _worn: Array[WeakRef] = []   # figures that were dressed as a "stage" character
static var _new_lib := {}            # NEW_MODELS name -> {"scene", "meshes": [[name, Mesh, Skin, level, [materials]]], "moves", "own", "grip"}, {} if it failed
static var _far_lib := {}            # Far_<name> -> Mesh
static var _far_key := {}            # Far_<name> -> one-surface ArrayMesh (key in COLOR.r)
static var _prop_lib := {}           # prop name -> Mesh
static var _tints := {}              # "matid|colour" -> Material
static var _cast_tops := {}          # top colour html -> cast id
static var _cast_read := false

var skinned := false
var outfit: Dictionary = {}
var _model: Node3D
var _model_kind := ""
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _mod: SkeletonModifier3D
var _parts: Array[Node] = []
var _att_bone := {}                  # point -> bone index
var _att_off := {}                   # point -> Transform3D in bone space
var _prop: Node3D
var _prop_bone := -1
var _prop_off := Vector3.ZERO
var _bi := {}                        # bone name -> index
var _rest_g: Array[Basis] = []       # rest global basis per bone
var _rest_l: Array[Quaternion] = []  # rest local rotation per bone
var _rest_o := Vector3.ZERO          # Hips rest origin
var _clip := ""
var _clip_frac := 0.0
var _anim_acc := 0.0
var _anim_div := 1
var _dist2 := 0.0
var _ext := false
var _frozen := false
var _push := false
var _todo: Array = []                # what is left of the dressing: see _dress_start()
var _todo_cols := {}
var _stride := 1.0                   # NEW_MODELS: this body's stride against char_base's
var own_speed := 1.0                 # how fast that clip runs (pete_bike.gd: his pedalling)
var _own := ""                       # play_own(): the character's own clip that is running
var _face_keys := []                 # "face": [mesh, its blink_l, blink_r, jaw_open] of L0_ and L1_
var _blink := 2.0                    # seconds to the next blink; below 0: in one
var _jaw := 0.0
var _talk := 0.0                     # seconds the mouth still moves
var _shapes_t := -1.0                # since an own clip ended: its shape keys go back to 0 (seconds, -1: nothing to do)


func _ready() -> void:
	if rig == null:
		_build()


## Colours (Color or "#rrggbb"), height in metres, build 0.75..1.4, hair "short" | "long" | "bald",
## sleeves "short" | "long". Rebuilds the figure.
func configure(new_look: Dictionary = {}) -> void:
	look = new_look
	height = clampf(float(look.get("height", 1.78)), 1.2, 2.1)
	build = clampf(float(look.get("build", 1.0)), 0.75, 1.4)
	_build()


## configure() in small pieces, for a pooled figure nobody can see (pedestrians.gd): dress_begin(look), then
## dress_step() once a frame until it returns true. The result is the same as configure(look); until then the
## figure is half dressed and must stay hidden. A configure() in between starts afresh.
func dress_begin(new_look: Dictionary) -> void:
	look = new_look
	height = clampf(float(look.get("height", 1.78)), 1.2, 2.1)
	build = clampf(float(look.get("build", 1.0)), 0.75, 1.4)
	if use_skinned and _load_lib():
		_dress_start()
	else:
		_build()


func dress_step() -> bool:
	return _todo.is_empty() or _dress_next()


## A plain random member of the public.
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var skins := ["#f1c7a5", "#e3b08b", "#c68a62", "#a86f4c", "#7d4f33", "#5a3825"]
	var hairs := ["#1a1410", "#3b2a1d", "#6b4a2b", "#a87b45", "#d8c08a", "#8c8c8c", "#b04a28"]
	var tops := ["#2b4a7a", "#7a1d22", "#e8e6e0", "#2f5d3a", "#d9a21b", "#3a3a40", "#5d3d6b", "#c45c26", "#1d6f80",
		"#9aa3ad", "#14161a", "#b8325a"]
	var legs := ["#1f2a3d", "#2b2b2b", "#4a4a4a", "#3c4a63", "#6b5a44", "#20232a", "#55606b"]
	var shoes := ["#151515", "#e6e6e6", "#4a3322", "#2a2d33"]
	return {
		"skin": skins[rng.randi() % skins.size()], "hair": hairs[rng.randi() % hairs.size()],
		"top": tops[rng.randi() % tops.size()], "legs": legs[rng.randi() % legs.size()],
		"shoes": shoes[rng.randi() % shoes.size()],
		"height": clampf(rng.randfn(1.74, 0.08), 1.55, 1.95), "build": clampf(rng.randfn(1.0, 0.1), 0.82, 1.25),
		"hair_style": ["short", "short", "long", "bald"][rng.randi() % 4],
		"sleeves": "short" if rng.randf() < 0.4 else "long",
	}


## A named attach point (hand_l, hand_r, foot_l, foot_r, head, seat, carry), or null.
func attach(point: String) -> Node3D:
	if rig == null:
		_build()
	return _attach.get(point)


## Height of the hip joint above the feet when standing (seats are lined up with it).
func hip_height() -> float:
	return 0.94 * _k if NEW_MODELS.has(_model_kind) else 0.94 * height / 1.78


func set_motion(spd: float, on_ground: bool, vertical: float) -> void:
	speed = spd
	grounded = on_ground
	vy = vertical
	if action == "":
		state = _loco()


## Start an action; "" (or a locomotion state) hands control back to the motion. "carry" is the same as
## set_carry(2).
func play(s: String) -> void:
	if s == "carry":
		set_carry(2)
		return
	if s == "" or s in LOCO:
		action = ""
		state = _loco()
	else:
		action = s
		state = s
	action_t = 0.0
	_serial += 1


func set_carry(mode: int) -> void:
	carry = mode
	if _bag:
		_bag.visible = mode == 1 and not carry_hook.is_valid()
		if _bag.visible and _bag.mesh is BoxMesh:      # (anyone but the player: the holdall flat on the back)
			var items: GDScript = load("res://scripts/story_items.gd")
			if items.has_model("holdall"):
				_bag.mesh = items.mesh("holdall")
				_bag.material_override = items.material()
				_bag.transform = Transform3D(Basis(Vector3.RIGHT, (-PI if skinned else PI) * 0.5).scaled(Vector3.ONE * 0.9), Vector3(0.0, 0.05, -0.13 if skinned else 0.13))


func _loco() -> String:
	if not grounded:
		return "jump" if vy > 0.5 else "fall"
	if speed < 0.15:
		return "idle"
	if foot_lock and want_speed == 0.0 and state in ["walk", "run"]:
		return state                   # stopping: the stride slows down with the body, no other clip between
	var v := maxf(speed, want_speed) if foot_lock else speed
	return "walk" if v < RUN_FROM else "run"


# ---------- building ----------

static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"capsule":
			var c := CapsuleMesh.new()
			c.radius = 0.5
			c.height = 2.0
			c.radial_segments = 10
			c.rings = 2
			m = c
		"sphere":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 10
			s.rings = 6
			m = s
		"box":
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
		_:
			m = _far_mesh()
	_meshes[kind] = m
	return m


## The far figure: legs, body with arms, head; one surface each so they take the figure's colours.
static func _far_mesh() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var am := ArrayMesh.new()
	var groups := [
		[Transform3D(Basis.from_scale(Vector3(0.13, 0.9, 0.16)), Vector3(-0.09, 0.45, 0)),
			Transform3D(Basis.from_scale(Vector3(0.13, 0.9, 0.16)), Vector3(0.09, 0.45, 0))],
		[Transform3D(Basis.from_scale(Vector3(0.4, 0.56, 0.23)), Vector3(0, 1.2, 0)),
			Transform3D(Basis.from_scale(Vector3(0.09, 0.58, 0.1)), Vector3(-0.25, 1.16, 0)),
			Transform3D(Basis.from_scale(Vector3(0.09, 0.58, 0.1)), Vector3(0.25, 1.16, 0))],
		[Transform3D(Basis.from_scale(Vector3(0.2, 0.26, 0.22)), Vector3(0, 1.62, 0))],
	]
	for g in groups:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for xf in g:
			st.append_from(box, 0, xf)
		st.commit(am)
	return am


static func _mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	_mats[key] = m
	return m


func _col(key: String, def: String) -> Color:
	var v = look.get(key, def)
	if v is Color:
		return v
	return Color.html(str(v))


func _joint(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = pos
	parent.add_child(j)
	return j


func _part(parent: Node3D, kind: String, col: Color, size: Vector3, pos: Vector3, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.material_override = _mat(col)
	mi.scale = Vector3(size.x, size.y * 0.5, size.z) if kind == "capsule" else size
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = LOD_DIST
	parent.add_child(mi)
	return mi


func _point(parent: Node3D, n: String, pos: Vector3) -> void:
	var p := _joint(parent, n, pos)
	_attach[n] = p


func _build() -> void:
	if use_skinned and _load_lib():
		_build_skinned()
		return
	if skinned:
		_drop_skinned()
	_build_legacy()


func _build_legacy() -> void:
	_todo.clear()
	if rig:
		remove_child(rig)
		rig.queue_free()
	if _far:
		remove_child(_far)
		_far.queue_free()
	_attach.clear()
	_t.resize(NCH)
	_c.resize(NCH)
	_t.fill(0.0)
	_c.fill(0.0)
	var k := height / 1.78
	_k = k
	var b := build
	var skin := _col("skin", "#e3b08b")
	var top := _col("top", "#2b4a7a")
	var legs := _col("legs", "#1f2a3d")
	var shoes := _col("shoes", "#151515")
	var hair := _col("hair", "#3b2a1d")
	var long_sleeves: bool = str(look.get("sleeves", "long")) != "short"
	rig = _joint(self, "Rig", Vector3.ZERO)
	_hips = _joint(rig, "hips", Vector3(0, 0.94 * k, 0))
	_part(_hips, "capsule", legs, Vector3(0.32 * b, 0.2, 0.2 * b) * k, Vector3.ZERO)
	_point(_hips, "seat", Vector3.ZERO)
	_spine = _joint(_hips, "spine", Vector3(0, 0.06 * k, 0))
	_part(_spine, "capsule", top, Vector3(0.3 * b, 0.26, 0.19 * b) * k, Vector3(0, 0.1 * k, 0))
	_chest = _joint(_spine, "chest", Vector3(0, 0.2 * k, 0))
	_part(_chest, "capsule", top, Vector3(0.4 * b, 0.34, 0.23 * b) * k, Vector3(0, 0.12 * k, 0))
	_point(_chest, "carry", Vector3(0, 0.0, -0.36 * k))
	_bag = _part(_chest, "box", Color(0.12, 0.13, 0.12), Vector3(0.3 * b, 0.36, 0.15) * k, Vector3(0, 0.08 * k, 0.19 * b * k))
	_bag.visible = carry == 1
	var neck := _joint(_chest, "neck", Vector3(0, 0.25 * k, 0))
	_part(neck, "capsule", skin, Vector3(0.1, 0.12, 0.1) * k, Vector3(0, 0.04 * k, 0), false)
	_head = _joint(neck, "head_bone", Vector3(0, 0.08 * k, 0))
	_part(_head, "sphere", skin, Vector3(0.2, 0.25, 0.22) * k, Vector3(0, 0.11 * k, -0.01 * k))
	_part(_head, "box", skin, Vector3(0.035, 0.05, 0.04) * k, Vector3(0, 0.1 * k, -0.12 * k), false)
	var hs := str(look.get("hair_style", "short"))
	if hs != "bald":
		_part(_head, "sphere", hair, Vector3(0.215, 0.15, 0.235) * k, Vector3(0, 0.18 * k, 0.012 * k), false)
		if hs == "long":
			_part(_head, "box", hair, Vector3(0.2, 0.24, 0.06) * k, Vector3(0, 0.07 * k, 0.1 * k), false)
	_point(_head, "head", Vector3(0, 0.11 * k, 0))
	for side in [-1.0, 1.0]:
		var sh := _joint(_chest, "shoulder_" + ("l" if side < 0 else "r"), Vector3(side * 0.2 * b * k, 0.22 * k, 0))
		_part(sh, "capsule", top, Vector3(0.1 * b, 0.31, 0.1 * b) * k, Vector3(0, -0.145 * k, 0))
		var el := _joint(sh, "elbow_" + ("l" if side < 0 else "r"), Vector3(0, -0.29 * k, 0))
		_part(el, "capsule", top if long_sleeves else skin, Vector3(0.085 * b, 0.28, 0.085 * b) * k, Vector3(0, -0.13 * k, 0))
		var hand := _joint(el, "wrist_" + ("l" if side < 0 else "r"), Vector3(0, -0.26 * k, 0))
		_part(hand, "sphere", skin, Vector3(0.075, 0.11, 0.055) * k, Vector3(0, -0.045 * k, 0), false)
		_point(hand, "hand_l" if side < 0 else "hand_r", Vector3(0, -0.06 * k, 0))
		var hip := _joint(_hips, "hip_" + ("l" if side < 0 else "r"), Vector3(side * 0.1 * b * k, -0.04 * k, 0))
		_part(hip, "capsule", legs, Vector3(0.15 * b, 0.46, 0.15 * b) * k, Vector3(0, -0.21 * k, 0))
		var kn := _joint(hip, "knee_" + ("l" if side < 0 else "r"), Vector3(0, -0.43 * k, 0))
		_part(kn, "capsule", legs, Vector3(0.12 * b, 0.45, 0.12 * b) * k, Vector3(0, -0.21 * k, 0))
		var an := _joint(kn, "ankle_" + ("l" if side < 0 else "r"), Vector3(0, -0.43 * k, 0))
		_part(an, "box", shoes, Vector3(0.11 * b, 0.08, 0.26) * k, Vector3(0, 0.0, -0.06 * k))
		_point(an, "foot_l" if side < 0 else "foot_r", Vector3(0, -0.04 * k, 0))
		if side < 0:
			_sh_l = sh; _el_l = el; _hip_l = hip; _kn_l = kn; _an_l = an
		else:
			_sh_r = sh; _el_r = el; _hip_r = hip; _kn_r = kn; _an_r = an
	_far = MeshInstance3D.new()
	_far.name = "Far"
	_far.mesh = _mesh("far")
	_far.scale = Vector3(b, k, b)
	_far.set_surface_override_material(0, _mat(legs))
	_far.set_surface_override_material(1, _mat(top))
	_far.set_surface_override_material(2, _mat(skin))
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.visibility_range_begin = LOD_DIST
	_far.visibility_range_end = FAR_END
	_far.visibility_range_end_margin = 10.0
	add_child(_far)


# ---------- animation ----------

func _process(delta: float) -> void:
	if rig == null:
		return
	_clock += delta
	if DUR.has(action):
		action_t += delta / float(DUR[action])
		if action_t >= 1.0:
			var done := action
			action_t = 0.0
			action = "sit_drive" if done == "enter_car" else ""
			state = action if action != "" else _loco()
			action_finished.emit(done)
	_lod_t -= delta
	if _lod_t <= 0.0:
		_lod_t = 0.25
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		_dist2 = cam.global_position.distance_squared_to(global_position) if cam else 0.0
		_near = cam == null or _dist2 < (LOD_DIST + 5.0) * (LOD_DIST + 5.0)
		_anim_div = 1 if _dist2 < (LOD0_DIST + 2.0) * (LOD0_DIST + 2.0) else 2
		if not _near and NEW_MODELS.has(_model_kind) and _dist2 < (FAR_END + 10.0) * (FAR_END + 10.0):
			_near = true               # (no stand-in of its own beyond LOD_DIST: its L2_ meshes go on moving, slowly)
			_anim_div = FAR_DIV
	if skinned:
		_animate(delta)
		return
	if not _near or not is_visible_in_tree():
		return
	_pose(delta)
	_apply(delta)


## Something else (scripts/climb.gd) writes the pose: pause this figure's own animation while it does.
func set_external_pose(on: bool) -> void:
	if on:
		_end_own()
	_ext = on
	set_process(not on)
	# _animate (which normally switches the modifier) does not run while external: turn it on here
	if _mod and on:
		_mod.active = true


## A NEW_MODELS character's own clip and its shape keys end at once.
func _end_own() -> void:
	if _own != "" or _shapes_t >= 0.0 or _clip.begins_with("own/"):
		_own = ""
		_shapes_t = 1.0
		_ease_shapes(0.0)
		_clip = ""
	_jaw = 0.0
	for f: Array in _face_keys:      # (nobody moves them until the clips run again: eyes open, mouth shut)
		for i in 3:
			if f[i + 1] >= 0:
				(f[0] as MeshInstance3D).set_blend_shape_value(f[i + 1], 0.0)


## Ragdolls (scripts/ragdoll.gd) set the bones themselves: no clips, no overlays.
func freeze_pose(on: bool) -> void:
	if on:
		_end_own()
	_frozen = on
	if _ap:
		_ap.active = not on
	set_process(not on)


func _pose(delta: float) -> void:
	_t.fill(0.0)
	var k := _k
	var s := state
	_crouch_w = move_toward(_crouch_w, 1.0 if (crouch and action == "" and s in LOCO and grounded) else 0.0, delta * 5.0)
	if action == "" and s in LOCO:
		_locomotion(delta)
		if _crouch_w > 0.0:      # crouch: hips down, knees bent, leaning forward; the stride stays on top
			var w := _crouch_w
			_t[RY] += -0.35 * k * w
			_t[HIP_L] += 0.95 * w
			_t[HIP_R] += 0.95 * w
			_t[KNEE_L] += -1.55 * w
			_t[KNEE_R] += -1.55 * w
			_t[ANK_L] += 0.45 * w
			_t[ANK_R] += 0.45 * w
			_t[SPINE] += -0.4 * w
			_t[HEAD] += 0.3 * w
	else:
		match s:
			"sit_drive":
				_sit(1.0)
			"enter_car":
				_car_move(action_t)
			"exit_car":
				_car_move(1.0 - action_t)
			"punch":
				_guard()
				var t := action_t
				var ext := smoothstep(0.05, 0.3, t) if t < 0.4 else 1.0 - smoothstep(0.5, 1.0, t)
				_t[SH_R] = lerpf(1.1, 1.55, ext)
				_t[EL_R] = lerpf(1.9, 0.05, ext)
				_t[SHO_R] = lerpf(-0.1, 0.05, ext)
				_t[TWIST] = 0.4 * ext
			"block":
				_guard()
				_t[SH_L] = 1.3
				_t[SH_R] = 1.3
				_t[EL_L] = 2.2
				_t[EL_R] = 2.2
				_t[SPINE] = -0.14
				_t[HEAD] = 0.15
			"knocked_down":
				_lying()
			"get_up":
				var t := action_t
				if t < 0.5:
					var u := smoothstep(0.0, 0.5, t)
					_lying()
					_t[RPITCH] = lerpf(PI * 0.5, 0.0, u)
					_t[RY] = lerpf(0.12 * k, -0.42 * k, u)
					_t[HIP_L] = lerpf(0.1, 1.7, u)
					_t[HIP_R] = lerpf(0.1, 1.7, u)
					_t[KNEE_L] = lerpf(-0.2, -2.3, u)
					_t[KNEE_R] = lerpf(-0.2, -2.3, u)
					_t[SPINE] = lerpf(0.0, -0.6, u)
					_t[SHO_L] = lerpf(1.2, 0.2, u)
					_t[SHO_R] = lerpf(1.2, 0.2, u)
				else:
					var v := 1.0 - smoothstep(0.5, 1.0, t)
					_t[RY] = -0.42 * k * v
					_t[HIP_L] = 1.7 * v
					_t[HIP_R] = 1.7 * v
					_t[KNEE_L] = -2.3 * v
					_t[KNEE_R] = -2.3 * v
					_t[SPINE] = -0.6 * v
					_t[SH_L] = 0.6 * v
					_t[SH_R] = 0.6 * v
					_t[SHO_L] = 0.2 * v + 0.07
					_t[SHO_R] = 0.2 * v + 0.07
			_:
				_locomotion(delta)
	# two-handed carry: arms forward round the load, leaning back a touch
	if carry == 2 and s not in ["sit_drive", "enter_car", "exit_car", "knocked_down", "get_up"]:
		_t[SH_L] = 0.75
		_t[SH_R] = 0.75
		_t[EL_L] = 0.9
		_t[EL_R] = 0.9
		_t[SHO_L] = -0.12
		_t[SHO_R] = -0.12
		_t[SPINE] += 0.07


func _locomotion(delta: float) -> void:
	var k := _k
	var spd := speed
	_run = move_toward(_run, clampf((spd - 2.2) / 2.0, 0.0, 1.0), delta * 3.0)
	var r := _run
	if not grounded:
		if vy > 0.5:   # jump: legs tucked, arms up and out
			_t[HIP_L] = 0.6
			_t[HIP_R] = 0.15
			_t[KNEE_L] = -1.1
			_t[KNEE_R] = -0.5
			_t[SH_L] = 0.5
			_t[SH_R] = -0.2
			_t[SHO_L] = 0.5
			_t[SHO_R] = 0.5
			_t[EL_L] = 0.5
			_t[EL_R] = 0.4
			_t[SPINE] = -0.12
		else:          # falling: legs reaching down, arms out for balance
			_t[HIP_L] = 0.25
			_t[HIP_R] = -0.1
			_t[KNEE_L] = -0.45
			_t[KNEE_R] = -0.2
			_t[SHO_L] = 1.0
			_t[SHO_R] = 1.0
			_t[SH_L] = 0.2
			_t[SH_R] = 0.2
			_t[EL_L] = 0.3
			_t[EL_R] = 0.3
			_t[SPINE] = 0.05
		return
	var cycle := lerpf(1.45, 3.2, r) * k
	_phase = fmod(_phase + TAU * spd * delta / cycle, TAU)
	var amp := clampf(spd / 1.2, 0.0, 1.0)
	var s := sin(_phase)
	var c := cos(_phase)
	if amp > 0.2 and signf(s) != signf(_last_s):
		footstep.emit(0 if s > 0.0 else 1)
	_last_s = s
	var swing := lerpf(0.42, 0.8, r) * amp
	_t[HIP_L] = s * swing
	_t[HIP_R] = -s * swing
	_t[KNEE_L] = -(maxf(c, 0.0) * lerpf(0.75, 1.5, r) + lerpf(0.08, 0.3, r)) * amp
	_t[KNEE_R] = -(maxf(-c, 0.0) * lerpf(0.75, 1.5, r) + lerpf(0.08, 0.3, r)) * amp
	_t[ANK_L] = 0.2 * s * amp
	_t[ANK_R] = -0.2 * s * amp
	var arm := lerpf(0.35, 0.75, r) * amp
	_t[SH_L] = -s * arm
	_t[SH_R] = s * arm
	_t[EL_L] = lerpf(0.2, 1.4, r) * (0.3 + 0.7 * amp)
	_t[EL_R] = _t[EL_L]
	_t[SHO_L] = 0.07
	_t[SHO_R] = 0.07
	_t[SPINE] = -lerpf(0.04, 0.25, r) * amp + 0.015 * sin(_clock * 1.6) * (1.0 - amp)
	_t[TWIST] = s * 0.12 * amp
	_t[RY] = -(lerpf(0.015, 0.05, r) * (0.5 + 0.5 * cos(2.0 * _phase))) * amp * k


func _guard() -> void:
	_t[SH_L] = 1.1
	_t[SH_R] = 1.1
	_t[EL_L] = 1.9
	_t[EL_R] = 1.9
	_t[SHO_L] = -0.1
	_t[SHO_R] = -0.1
	_t[SPINE] = -0.08
	_t[HIP_L] = 0.25
	_t[HIP_R] = -0.15
	_t[KNEE_L] = -0.25
	_t[KNEE_R] = -0.2
	_t[RY] = -0.03 * _k


func _sit(w: float) -> void:
	_t[HIP_L] = 1.5 * w
	_t[HIP_R] = 1.5 * w
	_t[KNEE_L] = -1.35 * w
	_t[KNEE_R] = -1.35 * w
	_t[ANK_L] = 0.2 * w
	_t[ANK_R] = 0.2 * w
	_t[SH_L] = 0.95 * w
	_t[SH_R] = 0.95 * w
	_t[EL_L] = 0.55 * w
	_t[EL_R] = 0.55 * w
	_t[SHO_L] = -0.08 * w
	_t[SHO_R] = -0.08 * w
	_t[SPINE] = 0.12 * w


## Getting in at t = 0..1 (getting out plays it backwards): duck, lift the leg, sit.
func _car_move(t: float) -> void:
	var duck := sin(PI * clampf(t, 0.0, 1.0))
	_sit(smoothstep(0.25, 0.9, t))
	_t[HIP_L] += 0.7 * duck
	_t[KNEE_L] -= 0.6 * duck
	_t[SPINE] -= 0.45 * duck
	_t[HEAD] = 0.3 * duck


func _lying() -> void:
	_t[RPITCH] = PI * 0.5
	_t[RY] = 0.12 * _k
	_t[SHO_L] = 1.2
	_t[SHO_R] = 1.2
	_t[SH_L] = -0.2
	_t[SH_R] = -0.2
	_t[EL_L] = 0.25
	_t[EL_R] = 0.25
	_t[HIP_L] = 0.1
	_t[HIP_R] = -0.05
	_t[HIPO_L] = 0.15
	_t[HIPO_R] = 0.15
	_t[KNEE_L] = -0.2
	_t[KNEE_R] = -0.1


func _apply(delta: float) -> void:
	if skinned:
		# the channels in _c are written onto the skeleton by _modify() while the pose is external
		_ext = not is_processing()
		if _ext and _mod:
			_mod.active = true
		return
	var a := 1.0 - exp(-(20.0 if action == "knocked_down" else 14.0) * delta)
	for i in NCH:
		_c[i] = lerpf(_c[i], _t[i], a)
	rig.position = Vector3(0.0, _c[RY], _c[RZ])
	rig.rotation = Vector3(_c[RPITCH], _c[YAW], 0.0)
	_spine.rotation = Vector3(_c[SPINE], _c[TWIST], 0.0)
	_head.rotation = Vector3(_c[HEAD], 0.0, 0.0)
	_hip_l.rotation = Vector3(_c[HIP_L], 0.0, -_c[HIPO_L])
	_hip_r.rotation = Vector3(_c[HIP_R], 0.0, _c[HIPO_R])
	_kn_l.rotation = Vector3(_c[KNEE_L], 0.0, 0.0)
	_kn_r.rotation = Vector3(_c[KNEE_R], 0.0, 0.0)
	_an_l.rotation = Vector3(_c[ANK_L], 0.0, 0.0)
	_an_r.rotation = Vector3(_c[ANK_R], 0.0, 0.0)
	_sh_l.rotation = Vector3(_c[SH_L], 0.0, -_c[SHO_L])
	_sh_r.rotation = Vector3(_c[SH_R], 0.0, _c[SHO_R])
	_el_l.rotation = Vector3(_c[EL_L], 0.0, 0.0)
	_el_r.rotation = Vector3(_c[EL_R], 0.0, 0.0)


# =====================================================================================================
# ---------- skinned characters (2.0.0, docs/CHARACTERS.md) ----------

## Runs after the clips each time the skeleton updates: figure.gd's procedural layer (_modify).
class PoseMod extends SkeletonModifier3D:
	var fig: Node = null

	func _process_modification() -> void:
		if fig != null and is_instance_valid(fig):
			fig._modify(get_skeleton())
			if fig.carry_hook.is_valid():
				fig.carry_hook.call(get_skeleton())


## Load the character glbs once: meshes + skins by node name, far stand-ins, props; the clips get their loop
## flags here (glTF does not store them). False (and the capsule figure) if anything is missing.
static func _load_lib() -> bool:
	if _lib_state != 0:
		return _lib_state == 1
	_lib_state = -1
	for p in [M_BASE, M_PARTS, M_LOD1, M_SAM, M_FAR, M_PROPS, M_PUSHCHAIR]:
		if not ResourceLoader.exists(p):
			push_warning("figure.gd: %s missing, using the capsule figures" % p)
			return false
	for p in [M_BASE, M_PARTS, M_LOD1, M_SAM, M_FAR, M_PROPS, M_PUSHCHAIR]:
		var ps: PackedScene = load(p)
		if ps == null:
			push_warning("figure.gd: %s failed to load" % p)
			return false
		if p == M_BASE:
			_scenes["base"] = ps
		elif p == M_SAM:
			_scenes["sam"] = ps
		var inst := ps.instantiate()
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var n := str(mi.name)
			if p == M_FAR:
				_far_lib[n] = (mi as MeshInstance3D).mesh
			elif p == M_PROPS or p == M_PUSHCHAIR:
				_prop_lib[n] = (mi as MeshInstance3D).mesh
			else:
				_lib[n] = [(mi as MeshInstance3D).mesh, (mi as MeshInstance3D).skin]
		for ap in inst.find_children("*", "AnimationPlayer", true, false):
			for ln in (ap as AnimationPlayer).get_animation_library_list():
				var al: AnimationLibrary = (ap as AnimationPlayer).get_animation_library(ln)
				for an in LOOPS:
					if al.has_animation(an):
						al.get_animation(an).loop_mode = Animation.LOOP_LINEAR
		inst.free()
	_lib_state = 1
	return true


static func _html(v: Variant) -> String:
	var c: Color = v if v is Color else Color.html(str(v))
	return c.to_html(false)


## The cast.json character whose top this look wears ("" if none).
static func _cast_of(lk: Dictionary) -> String:
	if not _cast_read:
		_cast_read = true
		if FileAccess.file_exists(CAST_FILE):
			var d = JSON.parse_string(FileAccess.get_file_as_string(CAST_FILE))
			if d is Dictionary and d.get("cast") is Dictionary:
				for id in d.cast:
					var c = d.cast[id]
					if c is Dictionary and c.get("look") is Dictionary and (c.look as Dictionary).has("top"):
						_cast_tops[_html(c.look.top)] = str(id)
	if not lk.has("top"):
		return ""
	var h := _html(lk.top)
	return str(_cast_tops.get(h, TOP_OUTFITS.get(h, "")))


static func _seed_of(lk: Dictionary) -> int:
	var s := ""
	for k in ["skin", "hair", "top", "legs", "shoes", "hair_style", "sleeves", "height", "build"]:
		s += str(lk.get(k, "")) + "|"
	return hash(s)


## NEW_MODELS that are there all the time (not those with "stage").
static func always_new() -> Array:
	return NEW_MODELS.keys().filter(func(k: String) -> bool: return not NEW_MODELS[k].has("stage"))


## Have the "stage" characters among these cast ids read on another thread: at the start of a mission.
static func request_cast(ids: Array) -> void:
	for id in ids:
		for kind: String in CREW_MODELS.get(str(id), [str(CAST_MODELS.get(str(id), ""))]):
			if NEW_MODELS.has(kind) and NEW_MODELS[kind].has("stage"):
				request_new([kind])


## Let go of the "stage" characters that nobody in the world wears any more: after a mission.
static func drop_stage() -> void:
	_worn = _worn.filter(func(w: WeakRef) -> bool: return w.get_ref() != null and not w.get_ref().is_queued_for_deletion())
	for kind: String in NEW_MODELS:
		var d: Dictionary = NEW_MODELS[kind]
		if not d.has("stage") or _worn.any(func(w: WeakRef) -> bool: return w.get_ref()._model_kind == kind):
			continue
		if ResourceLoader.load_threaded_get_status(d.file) == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(d.file)          # (asked for and never used)
		if not (_new_lib.get(kind, {}) as Dictionary).is_empty():
			_new_lib.erase(kind)
			var made: Dictionary = load(d.mats)._mats
			for m: String in made.keys():
				if m.begins_with(str(d.stage) + "_"):
					made.erase(m)


## Have these characters read from disk on another thread (all but the "stage" ones if none are named): at the start of a loading screen.
static func request_new(kinds: Array = []) -> void:
	for kind in (always_new() if kinds.is_empty() else kinds):
		if NEW_MODELS.has(kind) and not _new_lib.has(kind) and ResourceLoader.exists(NEW_MODELS[kind].file):
			ResourceLoader.load_threaded_request(NEW_MODELS[kind].file)


## Make them ready (waits for request_new()): before the loading screen goes. False if one of them could not be loaded.
static func load_new(kinds: Array = []) -> bool:
	var ok := true
	for kind in (always_new() if kinds.is_empty() else kinds):
		ok = NEW_MODELS.has(kind) and _load_new(kind) and ok
	return ok


## Load one of NEW_MODELS (once): its meshes with their materials, and its clips in two libraries: "" the game's movements,
## "own" the character's. False if its files are missing or were not made by char_convert.py.
static func _load_new(kind: String) -> bool:
	if _new_lib.has(kind):
		return not (_new_lib[kind] as Dictionary).is_empty()
	_new_lib[kind] = {}
	var d: Dictionary = NEW_MODELS[kind]
	var mats_file := str(d.get("mats", ""))
	if not ResourceLoader.exists(d.file) or (mats_file != "" and not ResourceLoader.exists(mats_file)):
		push_warning("figure.gd: the files of %s are missing, today's figure is used" % kind)
		return false
	var ps: PackedScene = null
	if ResourceLoader.load_threaded_get_status(d.file) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
		ps = ResourceLoader.load_threaded_get(d.file)
	else:
		ps = load(d.file)
	if ps == null:
		return false
	var inst := ps.instantiate()
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if sk == null or ap == null or sk.get_bone_name(0) != "Hips" or sk.find_bone("RightToes") < 0 or not ap.has_animation("mv_sit"):
		push_warning("figure.gd: %s has not been through char_convert.py, today's figure is used" % d.file)
		inst.free()
		return false
	var tailor: Object = (load(mats_file) as GDScript).new() if mats_file != "" else null      # (only its _material() is wanted)
	var meshes := []
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var n := str(mi.name)
		var level := ["L0_", "L1_", "L2_"].find(n.left(3))
		if level < 0:
			push_warning("figure.gd: mesh %s of %s has no level in its name, left out" % [n, kind])
			continue
		if n.substr(3) in d.get("hide", []):
			continue
		var mats := []
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			mats.append(tailor.call("_material", m, level < 2) if tailor != null else m)
		meshes.append([n, mi.mesh, mi.skin, level, mats])
	if tailor is Node:
		(tailor as Node).free()
	var moves := AnimationLibrary.new()
	var own := AnimationLibrary.new()
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		if n.begins_with("mv_"):
			var m := n.trim_prefix("mv_")
			a.loop_mode = Animation.LOOP_LINEAR if m in LOOPS else Animation.LOOP_NONE
			moves.add_animation(m, a)
		else:
			a.loop_mode = Animation.LOOP_LINEAR
			if d.get("face", false):       # its eyelids and mouth are _face()'s alone
				for t in range(a.get_track_count() - 1, -1, -1):
					if a.track_get_type(t) == Animation.TYPE_BLEND_SHAPE:
						a.remove_track(t)
			own.add_animation(n, a)
	inst.free()
	var grip := {}                # the fingers of a hand holding on to something, from the driving clip
	var sit := moves.get_animation("sit")
	for t in sit.get_track_count():
		var bn := str(sit.track_get_path(t).get_concatenated_subnames())
		if sit.track_get_type(t) == Animation.TYPE_ROTATION_3D and bn.right(1) in ["1", "2", "3"]:
			grip[bn] = sit.track_get_key_value(t, 0)
	_new_lib[kind] = {"scene": ps, "meshes": meshes, "moves": moves, "own": own, "grip": grip}
	return true


## What a look wears: {"model": "base"|"sam", "sex", "parts": [char_parts names incl. hair], "prop", "hand",
## "far"}. Deterministic for a given look.
static func outfit_for(lk: Dictionary) -> Dictionary:
	var model := str(lk.get("model", ""))
	var cast := str(lk.get("cast", ""))
	if cast == "" and not lk.has("outfit"):
		cast = _cast_of(lk)
	if CAST_MODELS.values().has(model) and cast == "":
		cast = str(CAST_MODELS.find_key(model))          # (if its files are missing: that person as before)
	var made := model
	if model == "" and not lk.has("outfit"):
		made = str(CAST_MODELS.get("sam" if lk.is_empty() else cast, ""))
	if NEW_MODELS.has(made) and _load_new(made):
		return {"model": made, "sex": str(lk.get("sex", "M")), "parts": [], "prop": str(lk.get("prop", "")),
			"hand": str(lk.get("hand", "R")), "far": str(lk.get("far", "Far_teen"))}
	if lk.is_empty() or model == "sam" or (cast == "sam" and not lk.has("outfit")):
		return {"model": "sam", "sex": "M", "parts": [], "prop": "", "hand": "R", "far": "Far_sam"}
	var c: Dictionary = CAST_OUTFITS.get(cast, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_of(lk)
	var hs := str(lk.get("hair_style", "short"))
	var sex := str(lk.get("sex", c.get("sex", "")))
	if sex != "M" and sex != "F":
		if hs == "long":
			sex = "F" if rng.randf() < 0.85 else "M"
		elif hs == "bald":
			sex = "M"
		else:
			sex = "F" if rng.randf() < 0.2 else "M"
	var explicit: bool = lk.get("outfit") is Array
	var parts: Array = []
	if explicit:
		parts = (lk.outfit as Array).duplicate()
	elif c.has("outfit"):
		parts = (c.outfit as Array).duplicate()
	else:
		var sc: Color = lk.shoes if lk.get("shoes") is Color else Color.html(str(lk.get("shoes", "#151515")))
		parts = _random_parts(rng, sex, str(lk.get("sleeves", "long")), sc)
	if not explicit:
		var h := ""
		if c.has("hair") and hs == str(c.get("hs", "")):
			h = str(c.hair)
		else:
			h = _hair_for(hs, sex, rng)
		if h != "":
			parts.append(h)
	# hats replace short hair or sit on bald; long hair, buns and braids go without
	var hat := ""
	for p in parts:
		if p in HATS:
			hat = str(p)
	if hat != "":
		if parts.has("long") or parts.has("bun") or parts.has("braids"):
			parts.erase(hat)
		else:
			parts.erase("short")
			parts.erase("short_full")
	if sex == "F":
		parts.erase("beard")
	var prop := str(lk.get("prop", c.get("prop", "")))
	var hand := str(lk.get("hand", c.get("hand", "R")))
	var far := str(lk.get("far", ""))
	if far == "":
		far = far_for(parts, sex, prop)
	return {"model": "base", "sex": sex, "parts": parts, "prop": prop, "hand": hand, "far": far}


static func _random_parts(rng: RandomNumberGenerator, sex: String, sleeves: String, shoes_col: Color) -> Array:
	var tops: Array
	if sleeves == "short":
		tops = ["hoodie", "tracksuit_top"]
	elif sex == "F":
		tops = ["hoodie", "puffer", "parka", "long_coat", "office_coat", "quilted_coat", "tracksuit_top", "puffer", "long_coat"]
	else:
		tops = ["hoodie", "tracksuit_top", "puffer", "parka", "long_coat", "tweed_coat", "hoodie", "puffer", "hivis"]
	var top: String = tops[rng.randi() % tops.size()]
	var legs: Array = ["jeans", "leggings", "office_trousers", "jeans", "tracksuit_bottoms"] if sex == "F" \
		else ["jeans", "work_trousers", "office_trousers", "jeans", "tracksuit_bottoms"]
	var leg: String = legs[rng.randi() % legs.size()]
	if top == "tracksuit_top" and rng.randf() < 0.6:
		leg = "tracksuit_bottoms"
	if top == "hivis":
		leg = "work_trousers"
	var sh: String
	if shoes_col.get_luminance() > 0.55:
		sh = "trainers"
	elif sex == "F":
		sh = ["boots", "boots_tall", "shoes", "trainers"][rng.randi() % 4]
	else:
		sh = ["boots", "shoes", "trainers", "boots"][rng.randi() % 4]
	var out := [top, leg, sh]
	if top in ["long_coat", "tweed_coat", "office_coat", "quilted_coat", "parka", "puffer"] and rng.randf() < 0.25:
		out.append("scarf")
	if rng.randf() < (0.4 if top == "hivis" else 0.08):
		out.append("gloves")
	if sex == "M":
		var r := rng.randf()
		if r < 0.12 or (top == "hivis" and r < 0.6):
			out.append("beanie")
		elif r < 0.17:
			out.append("flat_cap")
		if rng.randf() < 0.2:
			out.append("beard")
	elif rng.randf() < 0.08:
		out.append("beanie")
	return out


static func _hair_for(hs: String, sex: String, rng: RandomNumberGenerator) -> String:
	match hs:
		"bald":
			return ""
		"long":
			if sex == "M":
				return "short_full"
			return ["long", "long", "bun", "braids"][rng.randi() % 4]
		_:
			if sex == "F":
				return "short_full"
			return "short" if rng.randf() < 0.65 else "short_full"


## The far stand-in closest to an outfit (docs/CHARACTERS.md step 3).
static func far_for(parts: Array, sex: String, prop := "") -> String:
	if prop == "pushchair":
		return "Far_mum"
	if parts.has("hivis"):
		return "Far_worker"
	if parts.has("puffer"):
		return "Far_stocky_man"
	if parts.has("quilted_coat"):
		return "Far_older_woman"
	if parts.has("office_coat"):
		return "Far_office_woman"
	if parts.has("parka"):
		return "Far_mum" if sex == "F" else "Far_stocky_man"
	if parts.has("long_coat") or parts.has("tweed_coat"):
		return "Far_young_woman" if sex == "F" else "Far_elderly_man"
	return "Far_teen"


static func _gain(c: Color) -> Color:
	return Color(minf(c.r * TINT_GAIN, 1.0), minf(c.g * TINT_GAIN, 1.0), minf(c.b * TINT_GAIN, 1.0), c.a)


## A textured material with its albedo_color set to col, shared by everyone who wears that colour of it.
static func tinted(src: Material, col: Color) -> Material:
	var key := "%d|%s" % [src.get_instance_id(), col.to_html()]
	var m = _tints.get(key)
	if m != null:
		return m
	m = src.duplicate()
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).albedo_color = col
	_tints[key] = m
	return m


static func _tint_mesh(mi: MeshInstance3D, cols: Dictionary) -> void:
	if cols.is_empty() or mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m == null:
			continue
		var key := str(m.resource_name)
		if cols.has(key):
			mi.set_surface_override_material(s, tinted(m, cols[key]))


## A far stand-in (char_far.glb, facing +Z like the glb).
static func far_mesh(name: String) -> Mesh:
	if not _load_lib():
		return null
	return _far_lib.get(name)


## The far stand-in as one surface for MultiMeshes, turned to face -Z (figure.gd's forward), with the material
## key in COLOR.r * 10 (0 skin, 1 hair, 2 top, 3 legs, 4 shoes, 5 accessory, 6 gloves, 7 fixed colour) and its
## baked texture in far_texture(name).
static func far_key_mesh(name: String) -> ArrayMesh:
	if _far_key.has(name):
		return _far_key[name]
	var src := far_mesh(name)
	if src == null:
		return null
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var mat := src.surface_get_material(s)
		var key := TINT_KEYS.find(str(mat.resource_name) if mat else "")
		if key < 0:
			key = 7
		var base := verts.size()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		for i in v.size():
			verts.append(Vector3(-v[i].x, v[i].y, -v[i].z))
			norms.append(Vector3(-nn[i].x, nn[i].y, -nn[i].z) if i < nn.size() else Vector3.UP)
			uvs.append(uv[i] if i < uv.size() else Vector2.ZERO)
			cols.append(Color(key / 10.0, 0.0, 0.0))
		var ii = arr[Mesh.ARRAY_INDEX]
		if ii == null or (ii as PackedInt32Array).is_empty():
			for i in v.size():
				idx.append(base + i)
		else:
			for i in (ii as PackedInt32Array):
				idx.append(base + i)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_far_key[name] = am
	return am


static func far_texture(name: String) -> Texture2D:
	var m := far_mesh(name)
	if m == null:
		return null
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture:
			return (mat as BaseMaterial3D).albedo_texture
	return null


## The tint colours of this figure's look (already brightened by TINT_GAIN), {} for Sam (his own textures).
func tint_colours() -> Dictionary:
	return look_colours(look, str(outfit.get("model", "")) == "sam")


static func look_colours(lk: Dictionary, sam := false) -> Dictionary:
	if sam:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_of(lk) + 11
	var acc: Variant = lk.get("accessory", ACC_COLS[rng.randi() % ACC_COLS.size()])
	var glo: Variant = lk.get("gloves", GLOVE_COLS[rng.randi() % GLOVE_COLS.size()])
	var src := {"skin": lk.get("skin", "#e3b08b"), "hair": lk.get("hair", "#3b2a1d"), "top": lk.get("top", "#2b4a7a"),
		"legs": lk.get("legs", "#1f2a3d"), "shoes": lk.get("shoes", "#151515"), "accessory": acc, "gloves": glo}
	var out := {}
	for k in src:
		var v = src[k]
		var c: Color = v if v is Color else Color.html(str(v))
		# skin keeps the look's own tone (brightened, pale faces read as porcelain); clothes get the 1.15
		out[k] = c if k == "skin" else _gain(c)
	return out


## An unfinished dressing is called off: the old parts it had not taken off yet count as worn again.
func _stop_dressing() -> void:
	for piece in _todo:
		if piece is Array:
			_parts.append_array(piece)
	_todo.clear()


func _drop_skinned() -> void:
	_stop_dressing()
	for n in _parts:
		if is_instance_valid(n):
			if n.get_parent():
				n.get_parent().remove_child(n)
			n.queue_free()
	_parts.clear()
	for p in _attach:
		var n: Node = _attach[p]
		if is_instance_valid(n) and n.get_parent() == self:
			remove_child(n)
			n.queue_free()
	_attach.clear()
	if _model:
		remove_child(_model)
		_model.queue_free()
	_model = null
	_skel = null
	_ap = null
	_mod = null
	_bag = null
	_far = null
	_prop = null
	rig = null
	skinned = false
	_model_kind = ""


func _new_model(kind: String) -> void:
	var ps: PackedScene = _new_lib[kind].scene if NEW_MODELS.has(kind) else _scenes[kind]
	_model = ps.instantiate()
	_model.name = "Model"
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi)
		mi.free()
	_skel = _model.find_child("Skeleton3D", true, false)
	_ap = _model.find_child("AnimationPlayer", true, false)
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_model_kind = kind
	_own = ""
	if NEW_MODELS.has(kind):
		_ap.remove_animation_library("")
		_ap.add_animation_library("", _new_lib[kind].moves)
		_ap.add_animation_library("own", _new_lib[kind].own)
	add_child(_model)
	if NEW_MODELS.has(kind):
		_first_pose()
	_bi.clear()
	_rest_g.clear()
	_rest_l.clear()
	for i in _skel.get_bone_count():
		_bi[_skel.get_bone_name(i)] = i
		_rest_g.append(_skel.get_bone_global_rest(i).basis.orthonormalized())
		_rest_l.append(_skel.get_bone_rest(i).basis.get_rotation_quaternion())
	_rest_o = _skel.get_bone_rest(0).origin
	_mod = PoseMod.new()
	_mod.name = "Pose"
	_mod.fig = self
	_skel.add_child(_mod)
	# attach points: plain Node3Ds under the figure, put on their bones after each skeleton update (no scale, so
	# held things are never sheared by a stocky build)
	var fwd_fig := Basis(Vector3.UP, PI)      # figure axes (-Z forward) in skeleton space
	var pts := {
		"hand_l": ["LeftHand", null], "hand_r": ["RightHand", null],
		"foot_l": ["LeftFoot", "ground"], "foot_r": ["RightFoot", "ground"],
		"head": ["Head", Vector3(0.0, 0.10, 0.0)], "seat": ["Hips", Vector3.ZERO],
		"carry": ["Hips", "carry"],
	}
	for p in pts:
		var bn: String = pts[p][0]
		var i: int = _bi.get(bn, 0)
		var rg := _skel.get_bone_global_rest(i)
		var off := Transform3D()
		if pts[p][1] == null:
			# hands: -Y back up the arm, -Z the character's forward (the capsule figure's wrist axes)
			var y := Vector3(0, -1, 0)
			var fb := rg.basis.inverse() * Vector3(0, 0, 1)
			var z := -(fb - y * fb.dot(y)).normalized()
			off = Transform3D(Basis(y.cross(z).normalized(), y, z), Vector3(0, 0.075, 0))
		else:
			var at: Vector3
			if pts[p][1] is String and pts[p][1] == "ground":
				at = Vector3(rg.origin.x, 0.0, rg.origin.z)
			elif pts[p][1] is String:
				at = Vector3(0.0, rg.origin.y + 0.09, 0.35)      # (1.04 on char_base; the hands keep their place to the hips)
			else:
				at = rg.origin + (pts[p][1] as Vector3)
			off = Transform3D(rg.basis.inverse() * fwd_fig, rg.affine_inverse() * at)
		var n := Node3D.new()
		n.name = "at_" + p
		add_child(n)
		_attach[p] = n
		_att_bone[p] = i
		_att_off[p] = off
	if not _skel.skeleton_updated.is_connected(_sync_attach):
		_skel.skeleton_updated.connect(_sync_attach)
	# the bag on the back (set_carry(1))
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Chest"
	_skel.add_child(ba)
	_bag = MeshInstance3D.new()
	_bag.mesh = _mesh("box")
	_bag.material_override = _mat(Color(0.12, 0.13, 0.12))
	_bag.scale = Vector3(0.3, 0.36, 0.15)
	_bag.position = Vector3(0.0, 0.1, -0.17)
	_bag.visibility_range_end = LOD_DIST
	ba.add_child(_bag)


func _build_skinned() -> void:
	_dress_start()
	while not _dress_next():
		pass


## Everything but the meshes: the outfit, the skeleton (kept if it is the right kind) and the list of pieces to
## do, in order: old parts off (Array of nodes), then each mesh by name, "@far" and "@prop".
func _dress_start() -> void:
	outfit = outfit_for(look)
	var kind: String = outfit.model
	if kind == "sam" and not look.has("height"):
		height = 1.76
	var made: Dictionary = NEW_MODELS.get(kind, {})
	if not made.is_empty():            # made to size
		height = float(made.height) * float(look.get("scale", 1.0))
		build = 1.0
	if made.has("stage"):
		_worn.append(weakref(self))
	_own = ""
	_shapes_t = -1.0
	_face_keys = []
	_stride = made.get("stride", 1.0)
	var k: float = height / float(made.get("height", 1.78))
	_k = k
	var b := build
	_t.resize(NCH)
	_c.resize(NCH)
	_t.fill(0.0)
	_c.fill(0.0)
	if rig != null and not skinned:
		remove_child(rig)
		rig.queue_free()
		rig = null
		if _far:
			remove_child(_far)
			_far.queue_free()
			_far = null
		_attach.clear()
	if _model == null or _model_kind != kind:
		_drop_skinned()
		_new_model(kind)
	_stop_dressing()
	for i in range(0, _parts.size(), 4):
		_todo.append(_parts.slice(i, i + 4))
	_parts.clear()
	_far = null
	_prop = null
	skinned = true
	rig = _model
	_model.rotation = Vector3(0.0, PI, 0.0)
	_model.scale = Vector3(b * k, k, b * k)
	var names: Array[String] = []
	if not made.is_empty():
		for i in (_new_lib[kind].meshes as Array).size():
			names.append("@new%d" % i)
	elif kind == "sam":
		for n in SAM_PARTS:
			names.append(n)
	else:
		var sx: String = outfit.sex
		var parts: Array = outfit.parts
		names.append("Body_%s_head" % sx)
		if not parts.has("gloves"):
			names.append("Body_%s_hands" % sx)
		for p in parts:
			names.append(str(p))
	_todo_cols = look_colours(look, kind == "sam")
	_todo.append_array(names)
	_todo.append("@far")
	_todo.append("@prop")
	_clip = ""
	_ext = false


## The next piece of the list. True when the figure is complete.
func _dress_next() -> bool:
	var what = _todo.pop_front()
	if what is Array:
		for n in what:
			if is_instance_valid(n):
				if n.get_parent():
					n.get_parent().remove_child(n)
				n.queue_free()
	elif what == "@far":
		_add_far()
	elif (what as String).begins_with("@new"):
		_add_new(_new_lib[_model_kind].meshes[int((what as String).substr(4))])
		if not str(_todo[0]).begins_with("@new"):
			_ap.clear_caches()             # the last one: the shape key tracks must find these meshes, not those taken off
	elif what == "@prop":
		_add_prop()
		set_carry(carry)
	else:
		_add_mesh(what, 0, _todo_cols)
		_add_mesh(what + "_lod1", 1, _todo_cols)
	return _todo.is_empty()


## One mesh of a NEW_MODELS character: [name, Mesh, Skin, level, materials].
func _add_new(e: Array) -> void:
	var d: Dictionary = NEW_MODELS[_model_kind]
	var mi := MeshInstance3D.new()
	mi.name = e[0]
	mi.mesh = e[1]
	mi.skin = e[2]
	for s in (e[4] as Array).size():
		mi.set_surface_override_material(s, e[4][s])
	_skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = BODY_BOX
	var l: int = e[3]
	mi.visibility_range_begin = [0.0, d.near, d.mid][l]
	mi.visibility_range_end = [d.near, d.mid, FAR_END][l]
	if l == 2:
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visible = _worn_now(str(e[0]), look.get("night", false))
	_parts.append(mi)
	if d.get("face", false) and l < 2 and mi.find_blend_shape_by_name("blink_l") >= 0:
		_face_keys.append([mi, mi.find_blend_shape_by_name("blink_l"), mi.find_blend_shape_by_name("blink_r"), mi.find_blend_shape_by_name("jaw_open")])


func _worn_now(n: String, night: bool) -> bool:
	var d: Dictionary = NEW_MODELS[_model_kind]
	return not (n.substr(3) in d.get("day" if night else "night", []))


## Day or night clothes of a NEW_MODELS character (nothing happens to any other figure).
func wear_night(on: bool) -> void:
	if not NEW_MODELS.has(_model_kind):
		return
	look = look.duplicate()            # (looks are shared between figures)
	look["night"] = on
	for n in _parts:
		if n is MeshInstance3D and str(n.name).left(3) in ["L0_", "L1_", "L2_"]:
			(n as MeshInstance3D).visible = _worn_now(str(n.name), on)


## A NEW_MODELS character's own clip ("arms_folded" ...) in place of standing about, by night "<clip>_night" if there is one.
## It goes on until play_own(""), or until any movement or action, and does not come back by itself. False if there is no such clip.
func play_own(clip: String) -> bool:
	_own = clip if _ap != null and _ap.has_animation("own/" + clip) else ""
	return _own != ""


## The mouth moves for this long, as in speech (0: it closes). Only a character with a face does anything.
func talk(seconds: float) -> void:
	_talk = maxf(seconds, 0.0)


## Blinking and speech of a character with "face".
func _face(delta: float) -> void:
	_talk = maxf(_talk - delta, 0.0)
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.8, 5.5)
	var lid := sin(PI * clampf(-_blink / 0.16, 0.0, 1.0))
	# syllables, about five a second, uneven, with short rests between the words
	var open := 0.0
	if _talk > 0.0:
		open = (0.10 + 0.42 * absf(sin(_clock * 14.3 + sin(_clock * 3.1) * 1.7))) * smoothstep(-0.75, -0.35, sin(_clock * 5.3) + 0.4 * sin(_clock * 2.3))
	_jaw = lerpf(_jaw, open, 1.0 - exp(-22.0 * delta))
	if _jaw < 0.004:
		_jaw = 0.0
	for k: Array in _face_keys:
		var mi: MeshInstance3D = k[0]
		for i in 3:
			var v: float = _jaw if i == 2 else lid
			if k[i + 1] >= 0 and mi.get_blend_shape_value(k[i + 1]) != v:
				mi.set_blend_shape_value(k[i + 1], v)


## Shape keys an own clip has set (cloth, eyelids) go back to 0 once the next clip has taken over: the game's clips have none.
func _ease_shapes(delta: float) -> void:
	_shapes_t += delta
	if _shapes_t < 0.17:
		return                         # (the own clip is still being faded out and writes them)
	var left := 0.0 if _shapes_t > 0.4 else exp(-14.0 * delta)
	var found := false
	for n in _parts:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			for i in (n as MeshInstance3D).get_blend_shape_count():
				var v := (n as MeshInstance3D).get_blend_shape_value(i)
				if v != 0.0:
					found = true
					(n as MeshInstance3D).set_blend_shape_value(i, v * left)
	if left == 0.0 and (not found or delta == 0.0):      # (not before the old clip has stopped writing them)
		_shapes_t = -1.0


## The first pose of standing about, set at once: seen before its first animation step the skeleton would stand with its arms out.
func _first_pose() -> void:
	var a := (_new_lib[_model_kind].moves as AnimationLibrary).get_animation("idle")
	for t in a.get_track_count():
		var i := _skel.find_bone(str(a.track_get_path(t).get_concatenated_subnames()))
		if i < 0 or a.track_get_key_count(t) == 0:
			continue
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_skel.set_bone_pose_rotation(i, a.track_get_key_value(t, 0))
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
			_skel.set_bone_pose_position(i, a.track_get_key_value(t, 0))


func _add_far() -> void:
	if NEW_MODELS.has(_model_kind):
		return                         # its L2_ meshes are the far figure
	var k := _k
	var b := build
	var fm = _far_lib.get(str(outfit.far))
	if fm == null:
		fm = _far_lib.get("Far_teen")
	_far = MeshInstance3D.new()
	_far.name = "Far"
	_far.mesh = fm
	_far.rotation.y = PI
	_far.scale = Vector3(b * k, k, b * k)
	_far.custom_aabb = BODY_BOX
	_tint_mesh(_far, _todo_cols)
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.visibility_range_begin = LOD_DIST
	_far.visibility_range_end = FAR_END
	_far.visibility_range_end_margin = 10.0
	add_child(_far)
	_parts.append(_far)


func _add_mesh(n: String, lod: int, cols: Dictionary) -> void:
	var e = _lib.get(n)
	if e == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = e[0]
	mi.skin = e[1]
	_skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = BODY_BOX
	if lod == 0:
		mi.visibility_range_end = LOD0_DIST
	else:
		mi.visibility_range_begin = LOD0_DIST
		mi.visibility_range_end = LOD_DIST
	_tint_mesh(mi, cols)
	_parts.append(mi)


func _add_prop() -> void:
	_prop = null
	_prop_bone = -1
	_push = false
	var pn: String = outfit.get("prop", "")
	if pn == "" or not _prop_lib.has(pn):
		return
	var mi := MeshInstance3D.new()
	mi.name = "Prop"
	mi.mesh = _prop_lib[pn]
	_tint_mesh(mi, {"accessory": _gain(_col("prop_colour", "#3a3c40"))})
	mi.visibility_range_end = LOD_DIST
	if pn == "pushchair":
		# handlebar (1.0 m, origin under its middle) at the push_pushchair grips: 0.50 m ahead, 0.96 m up
		_model.add_child(mi)
		mi.position = Vector3(0.0, 0.0, 0.5)
		mi.scale = Vector3(1.0, 0.96, 1.0)
		_push = true
	else:
		add_child(mi)
		_prop = mi
		_prop_bone = _bi.get("LeftHand" if str(outfit.get("hand", "R")) == "L" else "RightHand", -1)
	_parts.append(mi)


func _sync_attach() -> void:
	if _skel == null or not is_inside_tree():
		return
	var sg := _skel.global_transform
	for p in _att_bone:
		var n: Node3D = _attach[p]
		var t: Transform3D = sg * _skel.get_bone_global_pose(_att_bone[p]) * (_att_off[p] as Transform3D)
		n.global_transform = Transform3D(t.basis.orthonormalized(), t.origin)
	if _holding_l() and not _face_keys.is_empty() and _bi.has("LeftMiddle1") and _bi.has("LeftMiddle3"):
		# the torch (torch.gd puts it at TORCH_AT from hand_l) in the hollow of the closed hand
		var h: Node3D = _attach["hand_l"]
		h.global_position = sg * ((_skel.get_bone_global_pose(_bi["LeftMiddle1"]).origin + _skel.get_bone_global_pose(_bi["LeftMiddle3"]).origin) * 0.5) - h.global_basis * TORCH_AT
	if _prop and _prop_bone >= 0:
		var hp: Vector3 = sg * (_skel.get_bone_global_pose(_prop_bone) * Vector3(0.0, 0.075, 0.0))
		_prop.global_transform = Transform3D(_model.global_basis, hp)


## The skeleton (skinned figures), or null.
func skeleton() -> Skeleton3D:
	return _skel


## Bone index by name (skinned figures), -1 if none.
func bone(bname: String) -> int:
	return _bi.get(bname, -1)


## Metres a second at which a planted foot goes back in each clip (1.78 m tall, build 1), measured from the clips.
const PACE := {"walk": 1.35, "run": 3.6, "carry_heavy": 1.10, "push_pushchair": 1.23}
## Where in the stride a clip begins when starting from a stand: one foot under the body, the other coming through.
const START_AT := {"walk": 0.2, "run": 0.11, "carry_heavy": 0.2}
## Part of the stride each foot is on the ground for.
const STANCE := {"walk": 0.44, "run": 0.24}


## The place in clip `to`'s stride that matches place f (0..1) in clip `from`'s: planted stays planted.
static func _same_step(from: String, to: String, f: float) -> float:
	if from == to or not STANCE.has(from) or not STANCE.has(to):
		return f
	var a: float = STANCE[from]
	var b: float = STANCE[to]
	var half := 0.5 if f >= 0.5 else 0.0
	var h := f - half
	return half + (h * b / a if h < a else b + (h - a) * (0.5 - b) / (0.5 - a))


func _pick_clip() -> Array:
	var s := state
	var k := maxf(_k * build * _stride, 0.3)     # the model is scaled by both, so the stride is as well (2.2: it was the height alone)
	var clip := "idle"
	var sc := 1.0
	if action == "" and s in LOCO:
		match s:
			"walk", "run":
				if carry == 2:
					clip = "carry_heavy"
					sc = speed / (PACE.carry_heavy * k)
				elif _push:
					clip = "push_pushchair"
					sc = speed / (PACE.push_pushchair * k)
				elif s == "run":
					clip = "run"
					sc = speed / (PACE.run * k * lerpf(1.0, SPRINT_STRIDE, _sprint_w))
				else:
					clip = "walk"
					sc = speed / (PACE.walk * k * (lerpf(1.0, CROUCH_STRIDE, _crouch_w) if foot_lock else 1.0))
			"jump", "fall":
				clip = "jump"
			_:
				if _push:
					clip = "push_pushchair"
					sc = 0.0
	else:
		match s:
			"sit_drive":
				clip = "sit"
			"enter_car":
				clip = "car_get_in"
				sc = 1.5 / float(DUR.enter_car)
			"exit_car":
				clip = "car_get_out"
				sc = 1.5 / float(DUR.exit_car)
			"punch":
				clip = "punch"
				sc = 0.6 / float(DUR.punch)
			"block":
				clip = "block"
			"knocked_down":
				clip = "fall"
				sc = 1.5
			"get_up":
				clip = "get_up"
				sc = 1.8 / float(DUR.get_up)
	if _own != "":
		if clip != "idle" or action != "" or carry == 2 or crouch:
			_own = ""
		else:
			clip = "own/" + _own
			sc = own_speed
			if look.get("night", false) and _ap.has_animation(clip + "_night"):
				clip += "_night"
	return [clip, sc]


static func _loops(clip: String) -> bool:
	return clip in LOOPS or clip.begins_with("own/")


var _played_serial := -1
var _serial := 0


func _animate(delta: float) -> void:
	if _ap == null or _frozen:
		return
	if not _near or not is_visible_in_tree():
		_anim_acc = 0.0
		return
	_crouch_w = move_toward(_crouch_w, 1.0 if (crouch and action == "" and state in LOCO and grounded) else 0.0, delta * 5.0)
	_sprint_w = move_toward(_sprint_w, smoothstep(4.6, 6.4, speed) if foot_lock and state == "run" and carry != 2 else 0.0, delta * 5.0)
	_foot_dt += delta
	var pc := _pick_clip()
	var clip: String = pc[0]
	var sc: float = pc[1]
	if clip != _clip or (_played_serial != _serial and not _loops(clip)):
		var was := _ap.current_animation_position if _clip.begins_with("own/") else 0.0
		var blend := 0.1 if clip in ["punch", "block", "jump"] else 0.15
		if clip == "fall" and _clip == "":
			blend = 0.0
		if _clip.begins_with("own/") != clip.begins_with("own/"):
			_shapes_t = 0.0 if _clip.begins_with("own/") else -1.0
			blend *= maxf(sc, 0.05)            # (AnimationPlayer counts it in the clip's own time: a slow step would keep the arms folded)
		_ap.play(clip, blend)
		if clip != _clip or not _loops(clip):
			# a one-shot started part way (car_entry.gd sets action_t when backing out of a cancelled get-in)
			var na := _ap.get_animation(clip)
			var at := action_t * na.length if na != null and action != "" and not _loops(clip) else 0.0
			if START_AT.has(clip) or clip == "push_pushchair":
				# the stride goes on from where it was, or begins with a foot under the body (2.2: it began again)
				var f: float = _same_step(_clip, clip, _clip_frac) if _clip in PACE else float(START_AT.get(clip, 0.0))
				at = f * na.length
			if clip.begins_with("own/") and _clip.trim_suffix("_night") == clip.trim_suffix("_night"):
				at = was                       # only the clothes have changed
			_ap.seek(at, false)
		if clip == "jump":
			_ap.seek(0.18 if state == "jump" else 0.42, false)
		_clip = clip
		_played_serial = _serial
		_clip_frac = fposmod(_ap.current_animation_position / maxf(_ap.current_animation_length, 0.01), 1.0) if clip in PACE else 0.0
	var a := _ap.get_animation(clip)
	var ln := a.length if a else 1.0
	var pos := _ap.current_animation_position
	if clip == "jump":
		# in the air: hold the tucked part of the jump until landing
		sc = 0.0 if pos >= 0.5 else 1.0
	elif not _loops(clip) and pos >= ln - 0.03:
		sc = 0.0                       # one-shots hold their last frame
	_ap.speed_scale = maxf(sc, 0.0)
	_mod.active = _ext or _crouch_w > 0.001 or (carry == 2 and clip != "carry_heavy") or _prop != null \
		or (passenger_pose and clip == "sit") or _holding_l() or _feet_on() or carry_hook.is_valid() or pose_over.is_valid()
	_anim_acc += delta
	if _anim_div > 1 and (Engine.get_process_frames() + get_instance_id()) % _anim_div != 0:
		return
	_ap.advance(_anim_acc)
	if not _face_keys.is_empty():
		_face(_anim_acc)
	elif _shapes_t >= 0.0:
		_ease_shapes(_anim_acc)
	_anim_acc = 0.0
	# footfalls: walk-type clips strike at 0 (left) and half way (right)
	if clip in ["walk", "run", "carry_heavy", "push_pushchair"] and sc > 0.05:
		var f := fposmod(_ap.current_animation_position, ln) / ln
		if _clip_frac < 0.5 and f >= 0.5:
			footstep.emit(1)
		elif f < _clip_frac:
			footstep.emit(0)
		_clip_frac = f


## The procedural layer on top of the clip (figure_skin PoseMod calls this after each animation update).
func _modify(sk: Skeleton3D) -> void:
	if _frozen or sk == null or _rest_g.is_empty():
		return
	if _ext:
		_channels(sk, _c, false)
		return
	var feet := _feet_on()
	if feet:
		_read_feet(sk)
	if _crouch_w > 0.001 and feet:
		# (the legs fold by themselves, _plant_feet(): the feet keep the clip's own steps)
		_t.fill(0.0)
		_t[RY] = -lerpf(0.35, 0.27, clampf(speed, 0.0, 1.0)) * _k * _crouch_w
		_t[SPINE] = -0.4 * _crouch_w
		_t[HEAD] = 0.3 * _crouch_w
		_channels(sk, _t, true)
	elif _crouch_w > 0.001:
		var w := _crouch_w
		_t.fill(0.0)
		_t[RY] = -0.35 * _k * w
		_t[HIP_L] = 0.95 * w
		_t[HIP_R] = 0.95 * w
		_t[KNEE_L] = -1.55 * w
		_t[KNEE_R] = -1.55 * w
		_t[ANK_L] = 0.45 * w
		_t[ANK_R] = 0.45 * w
		_t[SPINE] = -0.4 * w
		_t[HEAD] = 0.3 * w
		_channels(sk, _t, true)
	if carry == 2 and _clip != "carry_heavy" and not (state in ["sit_drive", "enter_car", "exit_car", "knocked_down", "get_up"]):
		# two-handed carry standing still: arms forward round the load
		_rot(sk, "LeftUpperArm", Vector3(0.75, 0.0, -(-0.12 - APOSE)), false)
		_rot(sk, "RightUpperArm", Vector3(0.75, 0.0, -0.12 - APOSE), false)
		_rot(sk, "LeftLowerArm", Vector3(0.9, 0.0, 0.0), false)
		_rot(sk, "RightLowerArm", Vector3(0.9, 0.0, 0.0), false)
	if _prop != null:
		if _new_lib.has(_model_kind):
			var side := "Left" if str(outfit.get("hand", "R")) == "L" else "Right"
			for bn: String in _new_lib[_model_kind].grip:
				if bn.begins_with(side):
					sk.set_bone_pose_rotation(_bi[bn], _new_lib[_model_kind].grip[bn])
		var fb: int = _bi.get("LeftFingers" if str(outfit.get("hand", "R")) == "L" else "RightFingers", -1)
		if fb >= 0:
			sk.set_bone_pose_rotation(fb, _rest_l[fb] * Quaternion(Vector3.RIGHT, 1.2))
	if passenger_pose and _clip == "sit":
		# a passenger: forearms resting on the thighs instead of reaching for a wheel
		_rot(sk, "LeftUpperArm", Vector3(0.3, 0.0, -(0.1 - APOSE)), false)
		_rot(sk, "RightUpperArm", Vector3(0.3, 0.0, 0.1 - APOSE), false)
		_rot(sk, "LeftLowerArm", Vector3(1.1, 0.0, 0.0), false)
		_rot(sk, "RightLowerArm", Vector3(1.1, 0.0, 0.0), false)
	if _holding_l():
		# torch held out in front at chest height (the beam itself is aimed by player.gd)
		_rot(sk, "LeftUpperArm", Vector3(0.85, 0.0, -(0.05 - APOSE)), false)
		_rot(sk, "LeftLowerArm", Vector3(0.55, 0.0, 0.0), false)
		if _new_lib.has(_model_kind) and NEW_MODELS[_model_kind].get("face", false):
			for bn: String in _new_lib[_model_kind].grip:
				if bn.begins_with("Left"):
					sk.set_bone_pose_rotation(_bi[bn], _new_lib[_model_kind].grip[bn])      # (the fingers close round it)
	if feet:
		_plant_feet(sk)
	if pose_over.is_valid():
		pose_over.call(self, sk)


# ---------- planted feet (2.2) ----------

const SPRINT_STRIDE := 1.25   # the run clip's stride is this much longer at a full sprint (and its steps slower to match)
const CROUCH_STRIDE := 0.7    # crouched, steps are shorter (and quicker), so that the back knee keeps off the ground
const SPRINT_BACK := 0.05     # ... and lies this much further back (m): the foot still comes down near the body
const LIFT := 0.012           # m: a foot no higher than this above its place on the flat is on the ground
const STEP_FROM := 0.09       # m: standing, a foot further than this from its place steps to it
const STEP_T := 0.2           # s for that step
const STEP_UP := 0.05         # m it is lifted

var _sprint_w := 0.0
var _foot_dt := 0.0
var _fc_ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # this frame's feet as the clip has them (skeleton space)
var _fc_ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _fc_basis: Array[Basis] = [Basis(), Basis()]
var _f_on: Array[bool] = [false, false]                           # planted
var _f_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]          # planted: where the ball of the foot stands (world, on the ground)
var _f_n: Array[Vector3] = [Vector3.UP, Vector3.UP]               # the slope under it
var _f_yaw: Array[float] = [0.0, 0.0]                             # the way it was put down (world)
var _f_off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]         # not planted: still this far from the clip's place (level, world)
var _f_turn: Array[float] = [0.0, 0.0]
var _f_step: Array[float] = [-1.0, -1.0]                          # 0..1 through a small step, -1: none
var _f_lift: Array[float] = [0.0, 0.0]     # how high the clip had it last time
var _f_gy: Array[float] = [NAN, NAN]                              # ground height under it, eased while it is in the air
var _drop := 0.0


func _feet_on() -> bool:
	return foot_lock and not _ext and action == "" and state in LOCO and not _push and _model != null \
		and _model.global_basis.determinant() > 0.0


## The clip's own feet, before anything is laid over it; at a sprint with a longer stride.
func _read_feet(sk: Skeleton3D) -> void:
	for i in 2:
		var side := "Left" if i == 0 else "Right"
		var ft := sk.get_bone_global_pose(_bi[side + "Foot"])
		var toe := sk.get_bone_global_pose(_bi[side + "Toes"]).origin
		var dz := (ft.origin.z * (SPRINT_STRIDE - 1.0) - SPRINT_BACK) * _sprint_w + ft.origin.z * (CROUCH_STRIDE - 1.0) * _crouch_w
		_fc_ankle[i] = ft.origin + Vector3(0.0, 0.0, dz)
		_fc_ball[i] = toe + Vector3(0.0, 0.0, dz)
		_fc_basis[i] = ft.basis.orthonormalized()


func _plant_feet(sk: Skeleton3D) -> void:
	var dt := _foot_dt
	_foot_dt = 0.0
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	var base := global_position
	var yaw := global_rotation.y
	var air := not grounded
	var still := speed < 0.15
	var braking := want_speed == 0.0
	var rest_a: float = _skel.get_bone_global_rest(_bi["LeftFoot"]).origin.y
	var rest_b: float = _skel.get_bone_global_rest(_bi["LeftToes"]).origin.y
	if _sprint_w > 0.0:
		_t.fill(0.0)
		_t[RY] = -0.02 * _k * _sprint_w
		_t[SPINE] = -0.1 * _sprint_w
		_t[HEAD] = 0.08 * _sprint_w
		_channels(sk, _t, true)
	var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var foot: Array[Basis] = [Basis(), Basis()]
	for i in 2:
		var lift := minf(_fc_ankle[i].y - rest_a, _fc_ball[i].y - rest_b)
		# (a foot on its way down is taken a little earlier: stopping, it would come in with the speed of the body)
		var down := lift < (LIFT if _f_on[i] or lift >= _f_lift[i] else 0.02) and not air
		_f_lift[i] = lift
		var clip_at: Vector3 = xf * Vector3(_fc_ball[i].x, 0.0, _fc_ball[i].z)
		var up := 0.0
		if _f_on[i]:
			var d := _f_at[i] - clip_at
			d.y = 0.0
			var far := d.length()
			var turned := absf(wrapf(_f_yaw[i] - yaw, -PI, PI))
			if far > 1.0 or air:
				_f_on[i] = false           # moved somewhere else, or jumping
				_f_off[i] = Vector3.ZERO if far > 1.0 else d
				_f_turn[i] = 0.0 if far > 1.0 else wrapf(_f_yaw[i] - yaw, -PI, PI)
			elif braking and not _f_on[1 - i] and far < 0.45:
				pass                       # stopping: the last foot down stays down till the other one is
			elif not down or (_f_step[1 - i] < 0.0 and ((still and (far > STEP_FROM or turned > 0.5)) or far > 0.3 or turned > 0.9)):
				_f_on[i] = false
				_f_off[i] = d
				_f_turn[i] = wrapf(_f_yaw[i] - yaw, -PI, PI)
				_f_step[i] = 0.0 if down else -1.0
		if not _f_on[i]:
			if _f_step[i] >= 0.0:
				var u0 := smoothstep(0.2, 0.85, _f_step[i])        # (up first, then across)
				_f_step[i] = minf(_f_step[i] + dt / (STEP_T if still else STEP_T * 0.6), 1.0)
				var u1 := smoothstep(0.2, 0.85, _f_step[i])
				var left := (1.0 - u1) / maxf(1.0 - u0, 0.001)
				# (from the spot it stood on, which stays behind while the body moves on)
				_f_off[i] = Vector3(_f_at[i].x - clip_at.x, 0.0, _f_at[i].z - clip_at.z).limit_length(1.0)
				if u0 < 1.0:
					_f_off[i] *= 1.0 - u1
					if u1 >= 1.0:
						_f_at[i] = clip_at         # straight down from here
				_f_turn[i] *= left
				up = STEP_UP * sqrt(maxf(sin(PI * _f_step[i]), 0.0))
				if _f_step[i] >= 1.0 and not down:
					_f_step[i] = -1.0          # the clip has it in the air by now: on with that
			else:
				_f_off[i] *= exp(-12.0 * dt)
				_f_turn[i] *= exp(-12.0 * dt)
			if air:
				_f_step[i] = -1.0
			var at := clip_at + _f_off[i]
			var g := _probe(Vector3(at.x, base.y, at.z)) if not air else Vector4(0.0, 1.0, 0.0, base.y)
			if is_nan(_f_gy[i]) or absf(_f_gy[i] - g.w) > 0.8:
				_f_gy[i] = g.w
			if down and (_f_step[i] < 0.0 or _f_step[i] >= 1.0):
				_f_on[i] = true
				_f_step[i] = -1.0
				_f_at[i] = Vector3(at.x, g.w, at.z)
				_f_n[i] = Vector3(g.x, g.y, g.z)
				_f_yaw[i] = yaw + _f_turn[i]
				_f_gy[i] = g.w
			else:
				_f_gy[i] = move_toward(_f_gy[i], g.w, (9.0 if g.w > _f_gy[i] else 2.5) * dt)      # (never through a kerb)
				_f_n[i] = _f_n[i].lerp(Vector3(g.x, g.y, g.z), 1.0 - exp(-12.0 * dt)).normalized()
				clip_at = Vector3(at.x, _f_gy[i], at.z)
		var turn := _f_turn[i]
		if _f_on[i]:
			clip_at = _f_at[i]
			turn = clampf(wrapf(_f_yaw[i] - yaw, -PI, PI), -0.9, 0.9)
		var tilt := Basis()
		var n: Vector3 = (_model.global_basis.orthonormalized().inverse() * _f_n[i]).normalized()
		var lean := Vector3.UP.angle_to(n)
		if lean > 0.01:
			tilt = Basis(Vector3.UP.cross(n).normalized(), minf(lean, 0.45))
		var rot := tilt * Basis(Vector3.UP, turn)
		var ball: Vector3 = inv * clip_at + Vector3(0.0, _fc_ball[i].y + up, 0.0)
		ankle[i] = ball + rot * (_fc_ankle[i] - _fc_ball[i])
		foot[i] = rot * _fc_basis[i]
	# the hips come down as far as a standing leg needs
	var need := 0.0
	var hip := sk.get_bone_global_pose(0)
	var legs: Array[float] = [0.0, 0.0]
	for i in 2:
		var side := "Left" if i == 0 else "Right"
		var a := sk.get_bone_global_pose(_bi[side + "UpperLeg"]).origin
		var b := sk.get_bone_global_pose(_bi[side + "LowerLeg"]).origin
		var c := sk.get_bone_global_pose(_bi[side + "Foot"]).origin
		legs[i] = (a.distance_to(b) + b.distance_to(c)) * 0.998
		if _f_on[i]:
			var h2 := Vector2(ankle[i].x - a.x, ankle[i].z - a.z).length_squared()
			need = maxf(need, a.y - ankle[i].y - sqrt(maxf(legs[i] * legs[i] - h2, 0.04)))
	need = clampf(need, 0.0, 0.3)
	_drop = maxf(need, lerpf(_drop, need, 1.0 - exp(-10.0 * dt)))
	if _drop > 0.0005:
		sk.set_bone_pose_position(0, sk.get_bone_pose_position(0) + Vector3(0.0, -_drop, 0.0))
	for i in 2:
		_leg(sk, "Left" if i == 0 else "Right", ankle[i], foot[i], legs[i])


func _probe(at: Vector3) -> Vector4:
	if ground_probe.is_valid():
		var g: Vector4 = ground_probe.call(at)
		if not is_nan(g.w):
			return g
	return Vector4(0.0, 1.0, 0.0, at.y)


## Bend one leg so that the ankle is at `to` with the foot turned to `fb` (skeleton space), the knee forward.
func _leg(sk: Skeleton3D, side: String, to: Vector3, fb: Basis, reach: float) -> void:
	var iu: int = _bi[side + "UpperLeg"]
	var il: int = _bi[side + "LowerLeg"]
	var it: int = _bi[side + "Foot"]
	var gu := sk.get_bone_global_pose(iu)
	var gl := sk.get_bone_global_pose(il)
	var a := gu.origin
	var b := gl.origin
	var c := sk.get_bone_global_pose(it).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var v := to - a
	var d := clampf(v.length(), 0.1, reach)
	var dir := v.normalized()
	to = a + dir * d
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var h := sqrt(maxf(la * la - x * x, 0.0))
	# the knee goes the way the clip bends it, and always forward of the leg
	var pole := (b - a) - dir * (b - a).dot(dir)
	pole = pole * 2.0 + Vector3(0.0, 0.0, 0.2) + fb * (_rest_g[it].inverse() * Vector3(0.0, 0.0, 0.05))
	pole = (pole - dir * pole.dot(dir)).normalized()
	var k := a + dir * x + pole * h
	var nu := Basis(Quaternion((b - a).normalized(), (k - a).normalized())) * gu.basis.orthonormalized()
	sk.set_bone_pose_rotation(iu, (sk.get_bone_global_pose(0).basis.orthonormalized().inverse() * nu).get_rotation_quaternion())
	gl = sk.get_bone_global_pose(il)
	# the knee is a hinge: the calf follows the thigh as at rest and is only bent. (The run clip rolls it half round about its own
	# length in mid stride, which wrung the knee thin when the leg was nearly straight.)
	var cb := nu * (sk.get_bone_global_rest(iu).basis.orthonormalized().inverse() * sk.get_bone_global_rest(il).basis.orthonormalized())
	var nl := Basis(Quaternion((cb * sk.get_bone_rest(it).origin).normalized(), (to - gl.origin).normalized())) * cb
	sk.set_bone_pose_rotation(il, (nu.inverse() * nl).get_rotation_quaternion())
	sk.set_bone_pose_rotation(it, (nl.inverse() * fb).get_rotation_quaternion())


func _holding_l() -> bool:
	return hold_l and action == "" and state in LOCO and grounded and carry != 2


## Write pose channels (the capsule figure's joint angles, figure axes) onto the skeleton: absolute from the rest
## pose (arms brought down from the A-pose), or added on top of the clip.
func _channels(sk: Skeleton3D, ch: PackedFloat32Array, add: bool) -> void:
	var k := maxf(_k, 0.3)
	var tr := Vector3(0.0, ch[RY] / k, -ch[RZ] / k)
	if add:
		sk.set_bone_pose_position(0, sk.get_bone_pose_position(0) + tr)
	else:
		var rs := Basis.from_euler(Vector3(-ch[RPITCH], ch[YAW], 0.0))
		sk.set_bone_pose_position(0, rs * _rest_o + tr)
		sk.set_bone_pose_rotation(0, (rs * Basis(_rest_l[0])).get_rotation_quaternion())
	_rot(sk, "Spine", Vector3(ch[SPINE], ch[TWIST], 0.0), add)
	_rot(sk, "Head", Vector3(ch[HEAD], 0.0, 0.0), add)
	_rot(sk, "LeftUpperLeg", Vector3(ch[HIP_L], 0.0, -ch[HIPO_L]), add)
	_rot(sk, "RightUpperLeg", Vector3(ch[HIP_R], 0.0, ch[HIPO_R]), add)
	_rot(sk, "LeftLowerLeg", Vector3(ch[KNEE_L], 0.0, 0.0), add)
	_rot(sk, "RightLowerLeg", Vector3(ch[KNEE_R], 0.0, 0.0), add)
	_rot(sk, "LeftFoot", Vector3(ch[ANK_L], 0.0, 0.0), add)
	_rot(sk, "RightFoot", Vector3(ch[ANK_R], 0.0, 0.0), add)
	var ap := 0.0 if add else APOSE
	_rot(sk, "LeftUpperArm", Vector3(ch[SH_L], 0.0, -(ch[SHO_L] - ap)), add)
	_rot(sk, "RightUpperArm", Vector3(ch[SH_R], 0.0, ch[SHO_R] - ap), add)
	_rot(sk, "LeftLowerArm", Vector3(ch[EL_L], 0.0, 0.0), add)
	_rot(sk, "RightLowerArm", Vector3(ch[EL_R], 0.0, 0.0), add)


## Turn a bone by figure-axes Euler angles e about axes fixed in its rest frame (the capsule rig's joints).
func _rot(sk: Skeleton3D, bname: String, e: Vector3, add: bool) -> void:
	var i: int = _bi.get(bname, -1)
	if i < 0:
		return
	var rs := Basis.from_euler(Vector3(-e.x, e.y, -e.z))
	var g := _rest_g[i]
	var d := g.inverse() * rs * g
	var base := Basis(sk.get_bone_pose_rotation(i)) if add else Basis(_rest_l[i])
	sk.set_bone_pose_rotation(i, (base * d).get_rotation_quaternion())
