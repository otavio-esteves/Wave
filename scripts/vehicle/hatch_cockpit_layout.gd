extends RefCounted

# All points use the car body's local coordinates in metres.
const DRIVER_EYE := Vector3(-0.334, 0.742, 0.431)
const MIRROR_CENTER := Vector3(0.0, 0.819, -0.150)
const MIRROR_GLASS_SIZE := Vector2(0.220, 0.053)
const MIRROR_GLASS_DEPTH := 0.015
const REAR_SIGHT := Vector3(0.0, -0.080, 1.0)
const DIAL_CENTER := Vector3(-0.340, 0.546, -0.350)
# Same aspect ratio as the printed scale, so each radial mark meets its pointer.
const DIAL_SIZE := Vector2(0.312, 0.121875)
const IGNITION_LIP_DEPTH := 0.0047
const KEY_RING_EYE := Vector3(0.008, 0, 0)


static func ignition_mount() -> Transform3D:
	var axis := Vector3(0.67, 0.03, 0.74).normalized()
	return Transform3D(Basis.looking_at(-axis, Vector3.UP), Vector3(-0.273, 0.464, -0.226))


static func ignition_key() -> Transform3D:
	var lip := ignition_mount().translated_local(Vector3.BACK * IGNITION_LIP_DEPTH)
	return lip.translated_local(Vector3.BACK * 0.0022).rotated_local(Vector3.BACK, -0.42)


static func ignition_bow() -> Transform3D:
	return ignition_key().rotated_local(Vector3.UP, -PI * 0.5).translated_local(Vector3(0.025, 0, 0))


static func mirror_mount() -> Transform3D:
	# Bisect the two sight lines so the glass faces the driver and the rear window.
	var normal := ((DRIVER_EYE - MIRROR_CENTER).normalized() + REAR_SIGHT.normalized()).normalized()
	return Transform3D(Basis.looking_at(-normal, Vector3.UP), MIRROR_CENTER)
