class_name SfxSynth
extends Node

const SAMPLE_RATE: int = 22050
const FALLBACK_SPECS: Dictionary = {
	"hire": [[523.25, 0.06], [659.25, 0.09]],
	"stamp_hit": [[160.0, 0.05], [784.0, 0.06], [1046.5, 0.11]],
	"stamp_miss": [[190.0, 0.10], [140.0, 0.14]],
	"swap": [[392.0, 0.04]],
	"tick": [[440.0, 0.035]],
	"betrayal": [[440.0, 0.06], [311.13, 0.06], [220.0, 0.14]],
	"victory": [[523.25, 0.07], [659.25, 0.07], [783.99, 0.07], [1046.5, 0.16]],
}

var muted: bool = false
var _is_headless: bool = false
var _player: AudioStreamPlayer = null
var _clips: Dictionary = {}


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	if _is_headless: return
	_player = AudioStreamPlayer.new()
	_player.volume_db = -6.0
	add_child(_player)
	for clip_key: Variant in FALLBACK_SPECS.keys():
		var k: String = String(clip_key)
		var ogg: AudioStream = AssetRegistry.get_sfx_stream(k)
		_clips[k] = ogg if ogg != null else _build_tones(FALLBACK_SPECS[k] as Array)


func play(clip_name: String) -> void:
	if not muted and not _is_headless and _player != null and _clips.has(clip_name):
		_player.stream = _clips[clip_name] as AudioStream
		_player.play()


func _build_tones(segments: Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	for seg: Variant in segments:
		if not (seg is Array) or (seg as Array).size() < 2: continue
		var freq: float = float((seg as Array)[0])
		var n: int = int(round(float((seg as Array)[1]) * float(SAMPLE_RATE)))
		for i: int in range(n):
			var env: float = 1.0 - (float(i) / float(maxi(1, n)))
			var s16: int = clampi(int(round(sin(TAU * freq * (float(i) / float(SAMPLE_RATE))) * env * 0.45 * 32767.0)), -32768, 32767)
			bytes.append(s16 & 0xFF); bytes.append((s16 >> 8) & 0xFF)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate = SAMPLE_RATE; wav.stereo = false; wav.data = bytes
	return wav
