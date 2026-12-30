extends Node
## Optional MV73 B finish for the menu only. Bind after Backdrop is ready.
const FACE := ["Face | original painted eyes", "Mortis | Face | original painted eyes"]
var _holder: Node
var _mesh: MeshInstance3D
var _surface := -1
var _finish: StandardMaterial3D
var _source: StandardMaterial3D
var _thread: Thread

func bind(backdrop: Node) -> void:
	var holder := backdrop.get_node_or_null("Viewport/Stage/Character")
	if not holder or holder == _holder:
		return
	unbind()
	_holder = holder
	holder.child_entered_tree.connect(_attach)
	holder.child_exiting_tree.connect(_detach)
	for model in holder.get_children():
		_attach(model)

func unbind() -> void:
	if is_instance_valid(_holder):
		_holder.child_entered_tree.disconnect(_attach)
		_holder.child_exiting_tree.disconnect(_detach)
	_holder = null
	_detach()

func _exit_tree() -> void:
	unbind()

func _attach(model: Node) -> void:
	# child_entered_tree can precede the model's descendants entering.
	if model.name != &"Model":
		return
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh:
			continue
		for i in mesh.mesh.get_surface_count():
			var src := mesh.get_active_material(i) as StandardMaterial3D
			if not src or src.resource_name not in FACE or mesh.get_surface_override_material(i):
				continue
			if not src.albedo_texture or src.albedo_texture.get_size() != Vector2(1024,1024):
				continue
			var image := src.albedo_texture.get_image()
			if not image:
				return
			_mesh = mesh
			_surface = i
			_source = src
			_thread = Thread.new()
			if _thread.start(_paint.bind(image)) != OK:
				_thread = null
				_detach()
				return
			set_process(true)
			return

func _process(_delta: float) -> void:
	if _thread and _thread.is_alive():
		return
	set_process(false)
	if not _thread:
		return
	var image := _thread.wait_to_finish() as Image
	_thread = null
	if not image or not is_instance_valid(_mesh) or _mesh.get_active_material(_surface) != _source:
		return
	_finish = _source.duplicate()
	_finish.albedo_texture = ImageTexture.create_from_image(image)
	_mesh.set_surface_override_material(_surface, _finish)

func _detach(_model: Node = null) -> void:
	set_process(false)
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	if _finish and is_instance_valid(_mesh) and _mesh.get_surface_override_material(_surface) == _finish:
		_mesh.set_surface_override_material(_surface, null)
	_finish = null
	_source = null
	_mesh = null
	_surface = -1

# Work only on a private Image. No scene or rendering calls on this thread.
static func _paint(img: Image) -> Image:
	if img.is_compressed() and img.decompress() != OK:
		return null
	img.convert(Image.FORMAT_RGBA8)
	for center in [268,755]:
		for y in range(632,775):
			for x in range(center-68,center+69):
				var p := Vector2(x-center,y-690)
				var weight := 1.0-smoothstep(0.16,1.0,(p/Vector2(68,85)).length())
				if weight == 0.0:
					continue
				var c := img.get_pixel(x,y)
				var pupil := 1.0-smoothstep(0.74,1.05,(p/Vector2(22,50)).length())
				var sparkle := 1.0-smoothstep(0.5,1.0,((p+Vector2(22,47))/Vector2(7,9)).length())
				var gain := weight*(0.065*sin(p.y/43.0)-0.155*pupil)
				var finish := (c*(1.0+gain)).lerp(Color(1,0.985,0.89),sparkle*0.25)
				finish.a=c.a
				img.set_pixel(x,y,finish)
	img.generate_mipmaps()
	return img
