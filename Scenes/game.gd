extends Node2D

@onready var progress_bar: ProgressBar = $ProgressBar
var spectrum: AudioEffectSpectrumAnalyzerInstance

const MIN_FREQ = 70.0   # Опустили до 70 Гц, чтобы ловить 6-ю басовую струну (82 Гц)
const MAX_FREQ = 1200.0 # Верхняя граница основного тона
const STEP = 12.0       # Чуть мельче шаг для точности на низких нотах

func _ready() -> void:
	var bus_idx = AudioServer.get_bus_index("Input")
	spectrum = AudioServer.get_bus_effect_instance(bus_idx, 1)

func _process(delta: float) -> void:
	if spectrum == null:
		return
		
	var magnitudes: Array[float] = []
	var sum_energy = 0.0
	
	# 1. Собираем громкость всех частотных кусочков в массив
	var freq = MIN_FREQ
	while freq < MAX_FREQ:
		var mag = spectrum.get_magnitude_for_frequency_range(freq, freq + STEP).length()
		magnitudes.append(mag)
		sum_energy += mag
		freq += STEP
		
	# Сортируем от самого громкого столбика к самому тихому
	magnitudes.sort()
	magnitudes.reverse()
	
	var max_peak = magnitudes[0]
	
	# 2. Отсекаем тишину
	if max_peak < 0.005:
		progress_bar.value = move_toward(progress_bar.value, 0.0, 150.0 * delta)
		return
		
	# 3. Защита от крика и шуршания (подняли нижний порог до 3500 Гц, чтобы не глушить звон струн)
	var scream_noise = spectrum.get_magnitude_for_frequency_range(3500.0, 7000.0).length()
	var scream_ratio = scream_noise / max(max_peak, 0.0001)
	
	if scream_ratio > 0.45:
		progress_bar.value = move_toward(progress_bar.value, 0.0, 200.0 * delta)
		return
		
	# 4. Складываем 4 самых громких пика (это спасёт и басовые обертоны, и аккорды!)
	var harmonic_energy = magnitudes[0] + magnitudes[1] + magnitudes[2] + magnitudes[3]
	
	# Считаем долю "полезных" нот в общем звуке (от 0.0 до 1.0)
	var musicality = harmonic_energy / max(sum_energy, 0.0001)
	
	# Переводим музыкальность (обычно от 0.25 до 0.65) в проценты шкалы
	var target_percent = clamp((musicality - 0.25) / (0.65 - 0.25), 0.0, 1.0) * progress_bar.max_value
	progress_bar.value = move_toward(progress_bar.value, target_percent, 120.0 * delta)
