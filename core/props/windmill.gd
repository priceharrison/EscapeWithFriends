extends StaticBody3D
## Windmill landmark (Roadmap M1.2) — slowly rotating blades for atmosphere.
## Purely visual; the blades have no collision.

@onready var _blades: Node3D = $Blades


func _process(delta: float) -> void:
	_blades.rotate_z(delta * 0.5)
