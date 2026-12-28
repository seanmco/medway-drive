extends RefCounted
## The triangles of a few Blender models as they were imported, kept beside the model (assets/models/<name>_arrays.res):
## asking a mesh for them (Mesh.surface_get_arrays) reads them back off the graphics card, which stops the main thread for up
## to 50 ms a time while tiles are being made. tools/ld_bake.gd makes the files with the ground bake and checks them.
## Where a file is missing or does not fit the mesh, the mesh is asked as before.

const FILES := ["semi_pair", "terrace_pair", "victorian_house", "sv_hoo_houses", "sv_hoo_special", "hoo_fronts", "fort_amherst_bastion"]
const PATH := "res://assets/models/%s_arrays.res"
const GLB := "res://assets/models/%s.glb"

static var _kept := {}               # model file -> [[arrays of each surface] of each mesh, in find_children()'s order]
static var _lock := Mutex.new()


## All surfaces' arrays of the k-th mesh of the model file (without its ending).
static func of(file: String, k: int, mesh: Mesh) -> Array:
	_lock.lock()
	if not _kept.has(file):
		var r: Resource = load(PATH % file) if ResourceLoader.exists(PATH % file) else null
		_kept[file] = r.get_meta("arrays", []) if r != null else []
	var all: Array = _kept[file]
	_lock.unlock()
	var got: Array = all[k] if k < all.size() else []
	var fits := got.size() == mesh.get_surface_count()
	for s in mesh.get_surface_count():
		fits = fits and (got[s][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == (mesh as ArrayMesh).surface_get_array_len(s) \
			and (got[s][Mesh.ARRAY_INDEX] as PackedInt32Array).size() == (mesh as ArrayMesh).surface_get_array_index_len(s)
	return got if fits else read(mesh)


## Whoever has read a model for good says so: nothing of it is kept here any longer.
static func done(file: String) -> void:
	_lock.lock()
	_kept.erase(file)
	_lock.unlock()


static func read(mesh: Mesh) -> Array:
	var out := []
	for s in mesh.get_surface_count():
		out.append(mesh.surface_get_arrays(s))
	return out


## The same for every mesh of a model, asked of the meshes themselves.
static func read_all(file: String) -> Array:
	var out := []
	var inst := (load(GLB % file) as PackedScene).instantiate()
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		out.append(read(mi.mesh))
	inst.free()
	return out


## tools/ld_bake.gd: writes one file; true if it reads back the same.
static func make(file: String) -> bool:
	var r := Resource.new()
	var all := read_all(file)
	r.set_meta("arrays", all)
	r.set_meta("glb", FileAccess.get_md5(GLB % file))
	if ResourceSaver.save(r, PATH % file, ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	var back: Resource = ResourceLoader.load(PATH % file, "", ResourceLoader.CACHE_MODE_IGNORE)
	return back != null and var_to_bytes(back.get_meta("arrays")) == var_to_bytes(all)


## True if the file was made from the model as it is now (only in the project: an exported game has no .glb).
static func fresh(file: String) -> bool:
	if not FileAccess.file_exists(PATH % file):
		return false
	var r: Resource = ResourceLoader.load(PATH % file, "", ResourceLoader.CACHE_MODE_IGNORE)
	return r != null and r.get_meta("glb", "") == FileAccess.get_md5(GLB % file)