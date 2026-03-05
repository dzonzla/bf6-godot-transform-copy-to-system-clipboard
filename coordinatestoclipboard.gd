@tool
extends EditorPlugin


const MENU_LABEL := "Copy Transform (pos/rot/scale)"

const POSITION_CONTEXT_LABEL := "Copy to system clipboard"
const _POPUP_ID_COPY_POSITION := 1
const ROTATION_CONTEXT_LABEL_DEG := "Copy as degrees"
const ROTATION_CONTEXT_LABEL_RAD := "Copy as radians"
const _POPUP_ID_COPY_ROTATION_DEG := 2
const _POPUP_ID_COPY_ROTATION_RAD := 3

const _DEFAULT_MENU_ID_COPY_POSITION := 9101
const _DEFAULT_MENU_ID_COPY_SCALE := 9102
const _DEFAULT_MENU_ID_COPY_ROTATION_DEG := 9103
const _DEFAULT_MENU_ID_COPY_ROTATION_RAD := 9104
const _PROP_POSITION: StringName = &"position"
const _PROP_SCALE: StringName = &"scale"
const _PROP_ROTATION: StringName = &"rotation"
const _PROP_ROTATION_DEGREES: StringName = &"rotation_degrees"


var _inspector: EditorInspector
var _position_popup: PopupMenu
var _context_property: EditorProperty
var _default_menu: PopupMenu


func _enter_tree() -> void:
	add_tool_menu_item(MENU_LABEL, _copy_selected_transform_to_clipboard)

	_inspector = get_editor_interface().get_inspector()
	_position_popup = PopupMenu.new()
	_position_popup.hide()
	_position_popup.id_pressed.connect(_on_position_popup_id_pressed)
	var base := get_editor_interface().get_base_control()
	if base != null:
		base.add_child(_position_popup)
	else:
		_inspector.add_child(_position_popup)
	set_process_input(true)


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_LABEL)
	set_process_input(false)

	_context_property = null
	_default_menu = null
	_inspector = null

	if is_instance_valid(_position_popup):
		_position_popup.queue_free()
	_position_popup = null



func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	if event.button_index != MOUSE_BUTTON_RIGHT or not event.pressed:
		return
	if not is_instance_valid(_inspector) or not is_instance_valid(_position_popup):
		return
	var base := get_editor_interface().get_base_control()
	if base == null:
		return

	var hovered := base.get_viewport().gui_get_hovered_control()
	if hovered == null:
		return

	var editor_property := _find_parent_editor_property(hovered)
	if editor_property == null:
		return
	if not _is_in_inspector(editor_property):
		return
	var edited_prop := editor_property.get_edited_property()
	if edited_prop != _PROP_POSITION and edited_prop != _PROP_ROTATION and edited_prop != _PROP_ROTATION_DEGREES and edited_prop != _PROP_SCALE:
		return

	_context_property = editor_property

	# Defer injection so Godot can build/show the default inspector context menu first.
	call_deferred("_inject_into_default_inspector_menu", edited_prop)


func _is_in_inspector(node: Node) -> bool:
	var current: Node = node
	while current != null:
		if current == _inspector:
			return true
		current = current.get_parent()
	return false



func _inject_into_default_inspector_menu(edited_prop: StringName) -> void:
	if not is_instance_valid(_context_property):
		return
	var base := get_editor_interface().get_base_control()
	if base == null:
		return

	var menu := _find_best_popup_menu(base)
	if menu == null:
		# Fallback: show our own popup near the mouse.
		_position_popup.clear()
		if edited_prop == _PROP_ROTATION or edited_prop == _PROP_ROTATION_DEGREES:
			_position_popup.add_item(ROTATION_CONTEXT_LABEL_DEG, _POPUP_ID_COPY_ROTATION_DEG)
			_position_popup.add_item(ROTATION_CONTEXT_LABEL_RAD, _POPUP_ID_COPY_ROTATION_RAD)
		else:
			_position_popup.add_item(POSITION_CONTEXT_LABEL, _POPUP_ID_COPY_POSITION)
		_position_popup.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i.ZERO))
		return

	if _default_menu != menu:
		_default_menu = menu
		if not _default_menu.id_pressed.is_connected(_on_default_menu_id_pressed):
			_default_menu.id_pressed.connect(_on_default_menu_id_pressed)

	# Avoid duplicating items every time.
	if not _menu_has_any_custom_items(menu):
		menu.add_separator()

	if edited_prop == _PROP_POSITION:
		_menu_add_if_missing(menu, POSITION_CONTEXT_LABEL, _DEFAULT_MENU_ID_COPY_POSITION)
		return
	if edited_prop == _PROP_SCALE:
		_menu_add_if_missing(menu, POSITION_CONTEXT_LABEL, _DEFAULT_MENU_ID_COPY_SCALE)
		return
	if edited_prop == _PROP_ROTATION or edited_prop == _PROP_ROTATION_DEGREES:
		_menu_add_if_missing(menu, ROTATION_CONTEXT_LABEL_DEG, _DEFAULT_MENU_ID_COPY_ROTATION_DEG)
		_menu_add_if_missing(menu, ROTATION_CONTEXT_LABEL_RAD, _DEFAULT_MENU_ID_COPY_ROTATION_RAD)
		return


func _find_best_popup_menu(root: Node) -> PopupMenu:
	var candidates := root.find_children("*", "PopupMenu", true, false)
	var best: PopupMenu
	var best_count := -1
	for c in candidates:
		if not (c is PopupMenu):
			continue
		var pm: PopupMenu = c
		if not pm.visible:
			continue
		if pm.item_count <= 0:
			continue
		var count := pm.item_count
		if count > best_count:
			best = pm
			best_count = count
	return best


func _menu_has_any_custom_items(menu: PopupMenu) -> bool:
	for i in range(menu.item_count):
		var id := menu.get_item_id(i)
		if id == _DEFAULT_MENU_ID_COPY_POSITION:
			return true
		if id == _DEFAULT_MENU_ID_COPY_SCALE:
			return true
		if id == _DEFAULT_MENU_ID_COPY_ROTATION_DEG:
			return true
		if id == _DEFAULT_MENU_ID_COPY_ROTATION_RAD:
			return true
	return false


func _menu_add_if_missing(menu: PopupMenu, label: String, id: int) -> void:
	for i in range(menu.item_count):
		if menu.get_item_id(i) == id:
			return
	menu.add_item(label, id)


func _on_default_menu_id_pressed(id: int) -> void:
	if id == _DEFAULT_MENU_ID_COPY_POSITION:
		_on_position_popup_id_pressed(_POPUP_ID_COPY_POSITION)
		return
	if id == _DEFAULT_MENU_ID_COPY_SCALE:
		_on_position_popup_id_pressed(_POPUP_ID_COPY_POSITION)
		return
	if id == _DEFAULT_MENU_ID_COPY_ROTATION_DEG:
		_on_position_popup_id_pressed(_POPUP_ID_COPY_ROTATION_DEG)
		return
	if id == _DEFAULT_MENU_ID_COPY_ROTATION_RAD:
		_on_position_popup_id_pressed(_POPUP_ID_COPY_ROTATION_RAD)
		return


func _find_parent_editor_property(control: Control) -> EditorProperty:
	var current: Node = control
	while current != null:
		if current is EditorProperty:
			return current
		current = current.get_parent()
	return null


func _on_position_popup_id_pressed(id: int) -> void:
	if not is_instance_valid(_context_property):
		return

	var obj := _context_property.get_edited_object()
	var prop := _context_property.get_edited_property()
	if obj == null:
		return

	var value: Variant = obj.get(prop)
	var vec3 := Vector3.ZERO

	if id == _POPUP_ID_COPY_POSITION and prop == _PROP_POSITION:
		if value is Vector3:
			vec3 = value
		elif value is Vector2:
			vec3 = Vector3(value.x, value.y, 0.0)
		else:
			push_warning("CoordinatesToClipboard: Unsupported position type: %s" % [typeof(value)])
			return

	elif id == _POPUP_ID_COPY_POSITION and prop == _PROP_SCALE:
		if value is Vector3:
			vec3 = value
		elif value is Vector2:
			vec3 = Vector3(value.x, value.y, 1.0)
		else:
			push_warning("CoordinatesToClipboard: Unsupported scale type: %s" % [typeof(value)])
			return

	elif prop == _PROP_ROTATION_DEGREES:
		if value is Vector3:
			if id == _POPUP_ID_COPY_ROTATION_DEG:
				vec3 = value
			elif id == _POPUP_ID_COPY_ROTATION_RAD:
				vec3 = Vector3(deg_to_rad(value.x), deg_to_rad(value.y), deg_to_rad(value.z))
			else:
				return
		elif value is float:
			if id == _POPUP_ID_COPY_ROTATION_DEG:
				vec3 = Vector3(0.0, 0.0, value)
			elif id == _POPUP_ID_COPY_ROTATION_RAD:
				vec3 = Vector3(0.0, 0.0, deg_to_rad(value))
			else:
				return
		else:
			push_warning("CoordinatesToClipboard: Unsupported rotation_degrees type: %s" % [typeof(value)])
			return

	elif prop == _PROP_ROTATION:
		if value is Vector3:
			if id == _POPUP_ID_COPY_ROTATION_DEG:
				vec3 = Vector3(rad_to_deg(value.x), rad_to_deg(value.y), rad_to_deg(value.z))
			elif id == _POPUP_ID_COPY_ROTATION_RAD:
				vec3 = value
			else:
				return
		elif value is float:
			if id == _POPUP_ID_COPY_ROTATION_DEG:
				vec3 = Vector3(0.0, 0.0, rad_to_deg(value))
			elif id == _POPUP_ID_COPY_ROTATION_RAD:
				vec3 = Vector3(0.0, 0.0, value)
			else:
				return
		else:
			push_warning("CoordinatesToClipboard: Unsupported rotation type: %s" % [typeof(value)])
			return

	else:
		return

	DisplayServer.clipboard_set(_format_vec3(vec3))


func _copy_selected_transform_to_clipboard() -> void:
	var selection: EditorSelection = get_editor_interface().get_selection()
	var nodes: Array[Node] = selection.get_selected_nodes()
	if nodes.is_empty():
		push_warning("CoordinatesToClipboard: No node selected.")
		return

	var node: Node = nodes[0]
	var position := Vector3.ZERO
	var rotation_degrees := Vector3.ZERO
	var scale := Vector3.ONE

	if node is Node3D:
		position = node.position
		rotation_degrees = node.rotation_degrees
		scale = node.scale
	elif node is Node2D:
		position = Vector3(node.position.x, node.position.y, 0.0)
		rotation_degrees = Vector3(0.0, 0.0, node.rotation_degrees)
		scale = Vector3(node.scale.x, node.scale.y, 1.0)
	else:
		push_warning("CoordinatesToClipboard: Selected node is not Node3D/Node2D: %s" % [node.get_class()])
		return

	var text := "%s\n%s\n%s" % [
		_format_vec3(position),
		_format_vec3(rotation_degrees),
		_format_vec3(scale),
	]

	DisplayServer.clipboard_set(text)
	print("CoordinatesToClipboard: Copied transform for %s (%s)." % [node.name, node.get_path()])


func _format_vec3(value: Vector3) -> String:
	return "%s, %s, %s" % [
		_format_float(value.x),
		_format_float(value.y),
		_format_float(value.z),
	]


func _format_float(value: float) -> String:
	var v := value
	if absf(v) < 0.0000005:
		v = 0.0
	var s := "%0.6f" % v
	s = s.rstrip("0")
	s = s.rstrip(".")
	return s
