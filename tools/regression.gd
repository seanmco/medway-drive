extends SceneTree
# Headless regression checks for sat nav projection and UK roundabout exits.
class RingTraffic extends Traffic:
	var branches := {}
	func links(p: Vector2) -> Array:
		return branches.get(p,[])

func segment(a:Vector2,b:Vector2,ring:bool) -> Dictionary:
	return {"a":a,"b":b,"ha":0,"hb":0,"road":["","","secondary",7,1,1,ring]}

func _init():
	call_deferred("run")

func run():
	var nav := Nav.new()
	nav.load_all()
	assert(nav.ready and nav.places.size()>2500)
	var original := [nav.nodes.size(),nav.e_a.size(),nav.pts.size(),hash(nav.adj)]
	for i in 5:
		var path := nav.route(Vector2(-4055.498,1056.173),Vector2(0.5,0.8),Vector2(-3318.949,2113.656))
		assert(absf(path.length-1300.0)<1.0)
		var tunnel := nav.route(Vector2(-300,-1199),Vector2.RIGHT,Vector2(-150,-1184))
		assert(tunnel.length<160 and tunnel.length>140)
		assert(original==[nav.nodes.size(),nav.e_a.size(),nav.pts.size(),hash(nav.adj)])
	var sys := RingTraffic.new()
	root.add_child(sys)
	sys.set_physics_process(false)
	var car := TrafficCar.new(sys,Color.WHITE,0)
	sys.add_child(car)
	var other := TrafficCar.new(sys,Color.BLACK,1)
	sys.add_child(other)
	var ring := [Vector2(0,-10),Vector2(10,0),Vector2(0,10),Vector2(-10,0)]
	for i in 4:
		sys.branches[ring[i]]=[segment(ring[i],ring[(i+1)%4],true),segment(ring[i],ring[i]*3,false)]
	var entry := segment(Vector2(0,-20),ring[0],false)
	for exit_number in [1,2,3]:
		var cur := sys.next_seg(entry,car)
		car.rb_exit=exit_number
		for j in exit_number:
			assert(Traffic.is_rb(cur.road))
			cur=sys.next_seg(cur,car)
		assert(not Traffic.is_rb(cur.road) and cur.b==ring[exit_number]*3)
	car.route=[entry,sys.branches[ring[0]][0]]
	car.s=8
	car.position=Vector3(0,0,-12)
	other.route=[sys.branches[ring[3]][0]]
	other.position=Vector3(-6,0,-4)
	other.speed=6
	other.rotation.y=PI*0.75
	other.cur_rb=true
	other.f2=Vector2(1,-1).normalized()
	sys.cars.append(car)
	sys.cars.append(other)
	sys._cache()
	assert(sys._target_speed(car,0,Vector3(100,0,100))==0)
	sys.cars.pop_back()
	sys._cache()
	assert(sys._target_speed(car,0,Vector3(100,0,100))>0)
	print("PASS navigation graph, M2, tunnel, exits 1-3, give way and release")
	quit()
