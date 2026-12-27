extends Node
## The one place that says how many frames a second may be drawn (docs/PLAN_2_2_OPEN_WORLD.md section 13.1). Of the limits
## that apply now the lowest counts: Frame limit always; Limit in menus while the start or pause menu is up; Limit in the
## background while another window is in front. The last two never make anything load slower, since a piece of that work is
## done in every frame: they stand aside while a place loads, and are not under BUILD while the town behind the start menu
## is built (measured, 27 Dec 2026: 60 frames a second build it as fast as a thousand; 30 took a second or two longer).
##
## A limit that somebody else has set (--max-fps, a tool) is left alone, and only the player's own Frame limit goes over it.
## Made by play_settings.gd, which calls reload() when a setting has changed.

const Settings = preload("res://scripts/settings.gd")
## [graphics] name -> standard value; 0 is none
const LIMITS := {"fps_limit": 0, "menu_limit": 60, "back_limit": 30}
const BUILD := 60
const LEAST := 10                 # a file edited by hand cannot make the game stand still
const MOST := 1000

static var _mine := 0              # what was set here last
static var outside := 0            # what somebody else has set

var game: Node = null
var background := false            # another window is in front
var own := 0
var menus := 60
var back := 30
var _hz := 0.0                     # the screen's own pace, asked for once a second
var _hz_at := -1000


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	reload()


func reload() -> void:
	own = _of("fps_limit")
	menus = _of("menu_limit")
	back = _of("back_limit")
	decide()


## The limit in the settings file as it is used, whatever was typed there.
static func _of(k: String) -> int:
	var v := int(Settings.read("graphics", k, LIMITS[k]))
	return clampi(v, LEAST, MOST) if v > 0 else 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: background = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: background = false
	else: return
	if game != null: decide()


func _process(_dt: float) -> void:
	decide()


## Is a piece of the town behind the start menu being made?
func building() -> bool:
	return game._behind_menu() and (game.jobs > 0 or game.model_jobs > 0 or not game.model_queue.is_empty() or not game.col_queue.is_empty() or game.attach_head < game.attach_queue.size())


## The limit that applies now; 0 is none.
func now() -> int:
	if outside > 0: return own if own > 0 else outside
	var least := own
	if game.waiting_spawn or not (background or game.menus.mode != ""): return least
	var new := _lower(back if background else 0, menus if game.menus.mode != "" else 0)
	if new > 0 and new < BUILD and building(): new = BUILD
	return _lower(least, _off_beat(new))


## With V-sync on the screen sets the pace. A limit of the same pace beside it makes the two drift against each other, and
## frames come late in spells (measured, 27 Dec 2026). So it stands a tenth over the screen's: V-sync keeps the pace, and
## where a graphics driver has V-sync switched off there is still a limit.
func _off_beat(n: int) -> int:
	if n <= 0 or not DisplayServer.window_get_vsync_mode() in [DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_ADAPTIVE]: return n
	if Time.get_ticks_msec() - _hz_at >= 1000:
		_hz_at = Time.get_ticks_msec()
		_hz = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	return roundi(_hz * 1.1) if n > _hz * 0.9 and n < _hz * 1.1 else n


static func _lower(a: int, b: int) -> int:
	return maxi(a, b) if a == 0 or b == 0 else mini(a, b)


func decide() -> void:
	if Engine.max_fps != _mine: outside = Engine.max_fps
	_mine = now()
	if Engine.max_fps != _mine: Engine.max_fps = _mine


## Under how many frames a second the computer itself, and not a limit, is too slow: `few` where no limit is near it, else
## clearly less than the limit (a screen's own beat makes frames under a limit come unevenly).
static func too_few(few: float) -> float:
	return few if Engine.max_fps <= 0 else minf(few, Engine.max_fps * 0.74)
