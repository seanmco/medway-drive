extends "res://chars/char_mats.gd"
## char_mats.gd for Boz, Tay and Dex: less of the sky in the eyes, or dark irises look grey by day.


func _material(src: Material, near: bool) -> Material:
	var r := super(src, near)
	if r is StandardMaterial3D and src.resource_name.ends_with("_eye"):
		(r as StandardMaterial3D).metallic_specular = 0.1
	elif r is StandardMaterial3D and src.resource_name.ends_with("_cornea"):
		(r as StandardMaterial3D).metallic_specular = 0.25
	return r
