class_name HillMerchant
extends CanvasLayer
## A safe, pausable merchant window. Unaffordable goods cannot be selected;
## skip keeps your currency and the following offer uses the same fixed prices.

var game: TownGame
var root: Control
var title: Label
var skip:Button
var hint:Label
var starter:=false
var badges:Array[Control]=[]
var cards: Array[Button]=[]
var items: Array[Dictionary]=[]
var selected:=0
var _stick_latch:=true
var _thr_ready:=false
var _hold:=0.0
var _lb_latch:=true
var _rb_latch:=true


func _ready() -> void:
	add_to_group("own_pad")  # eigen stick/bumper-besturing
	layer=25
	process_mode=Node.PROCESS_MODE_ALWAYS
	root=Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme=UI.theme()
	add_child(root)
	var dim:=ColorRect.new()
	dim.color=Color(0.018,0.038,0.027,0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var vb:=VBoxContainer.new()
	vb.custom_minimum_size=Vector2(1030,0)
	vb.add_theme_constant_override("separation",18)
	center.add_child(vb)
	title=UI.neon_label("MERCHANT",34,Color("#f5cf7c"))
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	vb.add_child(row)
	for i in 3:
		var index:=i
		var b:=UI.button("",func()->void: _choose(index),20)
		b.custom_minimum_size=Vector2(330,245)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.focus_mode=Control.FOCUS_NONE
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.mouse_entered.connect(func()->void: selected=index; _restyle())
		row.add_child(b)
		cards.append(b)
		var badge:=Control.new()
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		badge.offset_bottom=64
		badge.draw.connect(func()->void:
			if index<items.size():
				SwarmIcons.draw(badge,String(items[index].icon),Vector2(badge.size.x*0.5,35),22,Color("#f5cf7c") if not b.disabled else Color("#827a6e")))
		badges.append(badge)
	skip=UI.button("SKIP  ·  KEEP GOLD",func()->void: _choose(-1),20)
	skip.custom_minimum_size=Vector2(260,50)
	skip.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	vb.add_child(skip)
	hint=UI.label("Roll / yaw to select  ·  RB or hold throttle to buy  ·  LB / E to skip  ·  1/2/3 or click",15,UI.DIM)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	root.hide()


func open(offers:Array[Dictionary], initial:=false) -> void:
	if root.visible or offers.size()!=3:
		return
	items=offers.duplicate(true)
	starter=initial
	skip.visible=not starter
	hint.text="Roll / yaw to select | RB or hold throttle | 1/2/3 or click" if starter else "Roll / yaw to select | RB / throttle to buy | LB / E to skip | 1/2/3 or click"
	selected=0
	_stick_latch=true
	_thr_ready=false
	_hold=0.0
	_lb_latch=true
	_rb_latch=true
	title.text="CHOOSE YOUR FIRST DEFENSE" if starter else "MERCHANT  |  %d GOLD"%game.wallet
	for i in 3:
		var item:Dictionary=items[i]
		var verb:="BUILD" if int(item.lv)==1 else "UPGRADE %d"%int(item.lv)
		if item.id=="repair": verb="REPAIR"
		cards[i].text="\n\n%s\n%s\n%s\n\n%s"%[String(item.name).to_upper(),verb,item.desc,"FREE" if starter else "%d GOLD"%int(item.cost)]
		cards[i].disabled=game.wallet<int(item.cost)
		badges[i].queue_redraw()
		if cards[selected].disabled and not cards[i].disabled:
			selected=i
	_restyle()
	root.show()
	get_tree().paused=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE


func _restyle() -> void:
	for i in cards.size():
		var b:=cards[i]
		var col:=Color("#f5cf7c") if not b.disabled else Color("#827a6e")
		MainMenu._accent_button(b,col,i==selected and not b.disabled)


func _choose(i:int) -> void:
	if not root.visible:
		return
	if starter:
		if i<0 or i>=items.size() or not game.choose_start_defense(String(items[i].id)): return
	elif not game.resolve_shop(i):
		return
	root.hide()
	get_tree().paused=false
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	game._shop_latch=true


func _process(dt:float) -> void:
	if not is_instance_valid(root) or not root.visible:
		return
	var st:=Calibration.get_sticks(dt)
	var yaw:float=st.get("yaw",0.0)
	var roll:float=st.get("roll",0.0)
	var side:=yaw if absf(yaw)>absf(roll) else roll
	if absf(side)<0.3:
		_stick_latch=false
	elif absf(side)>0.6 and not _stick_latch:
		selected=(selected+(1 if side>0 else 2))%3
		_stick_latch=true
		_hold=0.0
		_restyle()
	var thr:float=st.get("throttle",0.0)
	if thr<0.55: _thr_ready=true
	if _thr_ready and thr>0.85:
		_hold+=dt
		if _hold>0.6:
			_hold=0
			_choose(selected)
	else:
		_hold=0.0
	var lb:=Calibration.bumper_pressed(true)
	var rb:=Calibration.bumper_pressed(false)
	if lb and not _lb_latch:
		_choose(-1)
	elif rb and not _rb_latch:
		_choose(selected)
	_lb_latch=lb
	_rb_latch=rb


func _input(event:InputEvent) -> void:
	if not is_instance_valid(root) or not root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1,KEY_KP_1: _choose(0)
			KEY_2,KEY_KP_2: _choose(1)
			KEY_3,KEY_KP_3: _choose(2)
			KEY_E,KEY_ESCAPE: _choose(-1)
			KEY_LEFT: selected=(selected+2)%3; _restyle()
			KEY_RIGHT: selected=(selected+1)%3; _restyle()
			KEY_ENTER,KEY_SPACE: _choose(selected)
			_: return
		get_viewport().set_input_as_handled()
