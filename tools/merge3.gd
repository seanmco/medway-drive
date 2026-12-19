extends SceneTree
## Three-way line merge for when git is not installed:
##   godot --headless --script tools/merge3.gd -- <base> <mine> <theirs> <out>
## Writes the merged text, with <<<<<<< mine / ======= / >>>>>>> theirs markers where both sides changed the same lines.


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 4:
		print("usage: -- base mine theirs out")
		quit(2)
		return
	var base := _read(a[0])
	var mine := _read(a[1])
	var theirs := _read(a[2])
	var res := _merge(base, mine, theirs)
	var f := FileAccess.open(a[3], FileAccess.WRITE)
	f.store_string("\n".join(res[0]))
	f.close()
	print("%s: %d conflicts" % [a[3], res[1]])
	quit(0)


func _read(p: String) -> PackedStringArray:
	var t := FileAccess.get_file_as_string(p).replace("\r\n", "\n")
	if t.begins_with("\ufeff"):
		t = t.substr(1)
	return t.split("\n")


## Matching runs between x and y as [x start, y start, length], from a longest common subsequence.
func _blocks(x: PackedStringArray, y: PackedStringArray) -> Array:
	var n := x.size()
	var m := y.size()
	# trim the common start and end so the table stays small
	var pre := 0
	while pre < n and pre < m and x[pre] == y[pre]:
		pre += 1
	var suf := 0
	while suf < n - pre and suf < m - pre and x[n - 1 - suf] == y[m - 1 - suf]:
		suf += 1
	var xn := n - pre - suf
	var ym := m - pre - suf
	var ids := {}
	var xi := PackedInt32Array()
	var yi := PackedInt32Array()
	for i in xn:
		var s := x[pre + i]
		if not ids.has(s):
			ids[s] = ids.size()
		xi.append(ids[s])
	for j in ym:
		var s := y[pre + j]
		if not ids.has(s):
			ids[s] = ids.size()
		yi.append(ids[s])
	var w := ym + 1
	var tab := PackedInt32Array()
	tab.resize((xn + 1) * w)
	for i in range(xn - 1, -1, -1):
		var row := i * w
		var nxt := row + w
		var xv := xi[i]
		for j in range(ym - 1, -1, -1):
			if xv == yi[j]:
				tab[row + j] = tab[nxt + j + 1] + 1
			else:
				var d := tab[nxt + j]
				var r := tab[row + j + 1]
				tab[row + j] = d if d >= r else r
	var out: Array = []
	if pre > 0:
		out.append([0, 0, pre])
	var i := 0
	var j := 0
	var run := 0
	while i < xn and j < ym:
		if xi[i] == yi[j]:
			run += 1
			i += 1
			j += 1
		else:
			if run > 0:
				out.append([pre + i - run, pre + j - run, run])
				run = 0
			if tab[(i + 1) * w + j] >= tab[i * w + j + 1]:
				i += 1
			else:
				j += 1
	if run > 0:
		out.append([pre + i - run, pre + j - run, run])
	if suf > 0:
		out.append([n - suf, m - suf, suf])
	out.append([n, m, 0])
	return out


func _merge(base: PackedStringArray, a: PackedStringArray, b: PackedStringArray) -> Array:
	var ma := _blocks(base, a)
	var mb := _blocks(base, b)
	var regions: Array = []
	var ia := 0
	var ib := 0
	while ia < ma.size() and ib < mb.size():
		var ab: int = ma[ia][0]
		var al: int = ma[ia][2]
		var bb: int = mb[ib][0]
		var bl: int = mb[ib][2]
		var lo := maxi(ab, bb)
		var hi := mini(ab + al, bb + bl)
		if lo < hi:
			regions.append([lo, hi, ma[ia][1] + lo - ab, ma[ia][1] + hi - ab, mb[ib][1] + lo - bb, mb[ib][1] + hi - bb])
		if ab + al < bb + bl:
			ia += 1
		else:
			ib += 1
	regions.append([base.size(), base.size(), a.size(), a.size(), b.size(), b.size()])
	var res := PackedStringArray()
	var conflicts := 0
	var iz := 0
	var pa := 0
	var pb := 0
	for r in regions:
		var ca := a.slice(pa, r[2])
		var cb := b.slice(pb, r[4])
		var cz := base.slice(iz, r[0])
		if ca == cz:
			res.append_array(cb)
		elif cb == cz or ca == cb:
			res.append_array(ca)
		else:
			conflicts += 1
			res.append("<<<<<<< mine")
			res.append_array(ca)
			res.append("=======")
			res.append_array(cb)
			res.append(">>>>>>> theirs")
		res.append_array(base.slice(r[0], r[1]))
		iz = r[1]
		pa = r[3]
		pb = r[5]
	return [res, conflicts]
