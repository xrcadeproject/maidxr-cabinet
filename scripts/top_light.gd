extends RefCounted
## Colours of the light box on top, one per player, sRGB 0 to 1: what the game sent last, and white
## while no game sends any.

const PLAYERS := 2
const FADE_SECONDS := 1.0
const IDLE := Vector3(0.6, 0.6, 0.6)

var shown := PackedVector3Array([IDLE, IDLE])

var _from := PackedVector3Array([IDLE, IDLE])
var _game_driving := false
var _faded := FADE_SECONDS


## New colours of the game. Those of another number of LEDs mean nothing here.
func take(colors: PackedColorArray) -> void:
	if colors.size() != PLAYERS:
		return
	_game_driving = true
	for i in PLAYERS:
		shown[i] = Vector3(colors[i].r, colors[i].g, colors[i].b)


## The game ended.
func let_go() -> void:
	if not _game_driving:
		return
	_game_driving = false
	_from = shown.duplicate()
	_faded = 0.0


## Moves the way back to white on. True while something changes.
func advance(seconds: float) -> bool:
	if _game_driving or _faded >= FADE_SECONDS:
		return false
	_faded = minf(_faded + seconds, FADE_SECONDS)
	for i in PLAYERS:
		shown[i] = IDLE if _faded >= FADE_SECONDS else _from[i].lerp(IDLE, _faded / FADE_SECONDS)
	return true
