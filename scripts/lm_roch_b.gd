class_name LmRochB
## The middle of Rochester High Street (tile "-2_-1"): the mapped outlines redrawn by lm_sv_roch_west.gd and
## lm_sv_roch_west2.gd, and the place their models are made round.

## First point of each mapped outline these models replace.
const SKIP: Array[Vector2] = [
	Vector2(-1933.1, -136.1),   # B7
	Vector2(-1924.4, -126.3),   # B6
	Vector2(-1936.4, -115.8),   # B5
	Vector2(-1921.0, -122.4),   # B40 white gabled house
	Vector2(-1915.8, -120.4),   # B39 timbered gable
	Vector2(-1913.6, -116.8),   # B38 timbered gable
	Vector2(-1911.3, -113.2),   # B36 Royal Victoria and Bull Hotel
	Vector2(-1898.1, -93.0),    # B35
	Vector2(-1894.4, -87.6),    # B34
	Vector2(-1890.5, -81.8),    # B33
	Vector2(-1898.4, -69.3),    # B32
	Vector2(-1885.6, -73.7),    # B31
	Vector2(-1883.3, -69.3),    # B30
	Vector2(-1888.1, -50.5),    # B29 leaning timber house
	Vector2(-1885.3, -52.4),    # B28 white weatherboard house
	Vector2(-1900.9, -117.8),   # B11 stone front
	Vector2(-1868.0, -88.8),    # B42 yellow bookshop
	Vector2(-1879.1, -76.8),    # B12 columned front
	Vector2(-1872.3, -70.3),    # B13 pediment front
]

const ORIGIN := Vector3(-1895.0, 0.0, -90.0)
const NEAR := 170.0          # the detailed models are drawn this far, the plain ones beyond it
const FAR := 1800.0
