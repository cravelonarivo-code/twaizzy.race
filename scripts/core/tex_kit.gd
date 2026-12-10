class_name TexKit
extends RefCounted
## Textures de bruit partagées (créées une seule fois, en tâche de fond par Godot).

static var _noise: NoiseTexture2D
static var _detail: NoiseTexture2D


## Bruit doux à grande échelle (taches, nuages, variations de couleur).
static func noise() -> NoiseTexture2D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.02
		fn.fractal_octaves = 3
		_noise.noise = fn
	return _noise


## Grain fin (cailloux, brins d'herbe, rugosité de l'asphalte).
static func detail() -> NoiseTexture2D:
	if _detail == null:
		_detail = NoiseTexture2D.new()
		_detail.width = 256
		_detail.height = 256
		_detail.seamless = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_CELLULAR
		fn.frequency = 0.09
		fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		fn.fractal_type = FastNoiseLite.FRACTAL_FBM
		fn.fractal_octaves = 2
		_detail.noise = fn
	return _detail
