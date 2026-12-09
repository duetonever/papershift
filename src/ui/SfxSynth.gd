class_name SfxSynth
extends Node

const SAMPLE_RATE: int = 22050

var muted: bool = false
var _is_headless: bool = false
var _player: AudioStreamPlayer = null
var _clips: Dictionary = {}


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	if _is_headless:
		return
	_player = AudioStreamPlayer.new()
	_player.volume_db = -8.0
	add_child(_player)
	_clips["hire"] = _build_tones([[523.25, 0.06], [659.25, 0.09]])
	_clips["stamp_hit"] = _build_tones([[160.0, 0.05], [784.0, 0.06], [1046.5, 0.11]])
	_clips["stamp_miss"] = _build_tones([[190.0, 0.10], [140.0, 0.14]])
	_clips["swap"] = _build_tones([[392.0, 0.04]])
	_clips["tick"] = _build_tones([[440.0, 0.035]])
	_clips["betrayal"] = _build_tones([[440.0, 0.06], [311.13, 0.06], [220.0, 0.14]])
	_clips["victory"] = _build_tones([[523.25, 0.07], [659.25, 0.07], [783.99, 0.07], [1046.5, 0.16]])


func play(clip_name: String) -> void:
	if muted or _is_headless or _player == null:
		return
	if _clips.has(clip_name):
		_player.stream = _clips[clip_name] as AudioStreamWAV
		_player.play()


func _build_tones(segments: Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	for seg: Variant in segments:
		if not (seg is Array) or (seg as Array).size() < 2:
			continue
		var freq: float = float((seg as Array)[0])
		var dur: float = float((seg as Array)[1])
		var num_samples: int = int(round(dur * float(SAMPLE_RATE)))
		for i: int in range(num_samples):
			var t: float = float(i) / float(SAMPLE_RATE)
			var env: float = 1.0 - (float(i) / float(maxi(1, num_samples)))
			var sample_f: float = sin(TAU * freq * t) * env * 0.45
			var sample_i16: int = clampi(int(round(sample_f * 32767.0)), -32768, 32767)
			bytes.append(sample_i16 & 0xFF)
			bytes.append((sample_i16 >> 8) & 0xFF)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
