extends Node

var player: AudioStreamPlayer
var enabled := true
const SOUNDS := {
	"click": "res://audio/click.wav",
	"blocked": "res://audio/blocked.wav",
	"board": "res://audio/board.wav",
	"depart": "res://audio/depart.wav",
	"victory": "res://audio/victory.wav",
	"defeat": "res://audio/defeat.wav"
}

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Master"
	add_child(player)

func play(sound_name: String) -> void:
	if not enabled or not SOUNDS.has(sound_name): return
	var stream := load(SOUNDS[sound_name]) as AudioStream
	if stream == null: return
	player.stream = stream
	player.play()

func set_enabled(value: bool) -> void:
	enabled = value
