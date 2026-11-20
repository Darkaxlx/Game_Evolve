@tool
class_name BiomeField
extends RefCounted




const RESOLUTION: = 256

const FEATURES: = 3.0

var tile_size: = 400.0
var image: Image
var _data: = PackedByteArray()
var _res: = RESOLUTION


func _init(tile: float = 400.0, seed_value: int = 1337, resolution: int = RESOLUTION) -> void :
	tile_size = maxf(tile, 1.0)
	_res = maxi(resolution, 8)
	var noise: = FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = FEATURES / _res
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	image = noise.get_seamless_image(_res, _res, false, false, 0.1, true)
	image.convert(Image.FORMAT_L8)
	_data = image.get_data()


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(image)




func sample(p: Vector2) -> float:
	var u: = fposmod(p.x / tile_size, 1.0) * _res - 0.5
	var v: = fposmod(p.y / tile_size, 1.0) * _res - 0.5
	var x0: = floori(u)
	var y0: = floori(v)
	var fx: = u - x0
	var fy: = v - y0
	var top: = lerpf(_px(x0, y0), _px(x0 + 1, y0), fx)
	var bottom: = lerpf(_px(x0, y0 + 1), _px(x0 + 1, y0 + 1), fx)
	return lerpf(top, bottom, fy)


func _px(x: int, y: int) -> float:
	return _data[posmod(y, _res) * _res + posmod(x, _res)] / 255.0
