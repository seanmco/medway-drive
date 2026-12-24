extends Resource
## The Blender body of one car style, ready to draw (2.1): what tools/bake_cars.gd makes of
## assets/models/car_<style>.glb, _lod1, _lod2 and its wheel from car_wheels*.glb. scripts/car_model.gd loads it from
## assets/cars/car_<style>.res; without the file the style keeps its lofted body.
##
## Every mesh is joined by kind of material, so a body is a handful of draw calls where the .glb has 30 to 76. A
## surface's name says what it is: "paint" (vertex colour x the style's shade texture), "trim" (everything opaque that
## is not paint: UV2.x = colour, UV = metallic, roughness; shaders/car_trim.gdshader), "head", "tail", "glass".
## Vertices are in body space (nose +Z), a door's relative to its hinge.

@export var style := ""
@export var livery := false              ## fixed colours (the bus, the police car): never tinted
@export var body: ArrayMesh              ## LOD0: the shell with bonnet, boot, cabin and lamps
@export var glass: ArrayMesh             ## LOD0: the fixed windows
@export var exhaust: ArrayMesh           ## LOD0: the tailpipe, on its own because a big tip replaces it
@export var doors := {}                  ## .glb node name -> [ArrayMesh, hinge Vector3]
@export var lod1: ArrayMesh
@export var lod2: ArrayMesh
@export var parked: ArrayMesh            ## LOD1 standing on its wheels (parked cars)
@export var far: ArrayMesh               ## LOD2 standing on its wheels (traffic far off)
@export var beacons: Array = []          ## per level of detail: [left mesh, right mesh], or empty
@export var box := AABB()
@export var lamps := PackedVector3Array()      ## head lamps: driver's side (-X), passenger's
@export var exhaust_tip := Vector3.ZERO
@export var plate_f := Vector3.ZERO      ## the middle of the plate's face
@export var plate_r := Vector3.ZERO
@export var grille_y := 0.29             ## height of the lower grille
@export var grille_z := 0.0              ## how far forward the lower grille reaches (the intercooler stands there)
@export var tyre: ArrayMesh              ## the wheel at radius 0.34, axle along Y, outer face +Y
@export var rim: ArrayMesh
@export var wheel_far: ArrayMesh
@export var sources := {}                ## .glb path -> its MD5 when this was made (tools/new_cars_test.gd compares)

# set by car_model.gd when it loads the file, not saved
var shade: Texture2D = null
var parked_paint: StandardMaterial3D = null