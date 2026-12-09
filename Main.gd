extends Node2D

const SIZE := 8
const CELL := 48.0
const BOARD_X := 48.0
const BOARD_Y := 220.0
const COLORS := [Color('#32d9ff'), Color('#ff5d9e'), Color('#ffd24a'), Color('#8a6aff'), Color('#52ed9a'), Color('#ff934d')]
const SHAPES := [ [[0,0]], [[0,0],[1,0]], [[0,0],[1,0],[2,0]], [[0,0],[0,1]], [[0,0],[0,1],[0,2]], [[0,0],[1,0],[0,1],[1,1]], [[0,0],[1,0],[2,0],[1,1]], [[0,0],[0,1],[1,1]], [[1,0],[0,1],[1,1]], [[0,0],[1,0],[1,1]], [[0,0],[0,1],[0,2],[1,2]], [[0,0],[1,0],[2,0],[3,0]], [[0,0],[0,1],[0,2],[0,3]], [[0,0],[1,0],[2,0],[0,1],[1,1],[2,1]], [[0,0],[1,0],[2,0],[1,1],[1,2]] ]
const SAVE_PATH := 'user://block_fusion_save.json'
var board: Array = []
var pieces: Array = []
var score := 0
var best := 0
var combo := 0
var total_lines := 0
var dragging := -1
var drag_pos := Vector2.ZERO
var drag_offset := Vector2.ZERO
var game_over := false
var show_help := false
var toast := ''
var toast_time := 0.0
var background: Texture2D
var rng := RandomNumberGenerator.new()

func _ready() -> void:
 rng.randomize()
 background = load('res://assets/arcade_background.png')
 _load_best()
 new_game()

func new_game() -> void:
 board.clear()
 for y in SIZE:
  var row: Array = []
  for x in SIZE: row.append(-1)
  board.append(row)
 score = 0
 combo = 0
 total_lines = 0
 dragging = -1
 game_over = false
 pieces = []
 _refill()
 queue_redraw()

func _refill() -> void:
 pieces.clear()
 for i in 3:
  pieces.append({'shape': SHAPES[rng.randi_range(0, SHAPES.size()-1)].duplicate(true), 'color': rng.randi_range(0, COLORS.size()-1), 'used': false})
 if not _any_move(): game_over = true

func _any_move() -> bool:
 for piece in pieces:
  if piece['used']: continue
  for y in SIZE:
   for x in SIZE:
    if _can_place(piece['shape'], x, y): return true
 return false

func _can_place(shape: Array, gx: int, gy: int) -> bool:
 for p in shape:
  var x: int = gx + p[0]
  var y: int = gy + p[1]
  if x < 0 or y < 0 or x >= SIZE or y >= SIZE: return false
  if board[y][x] != -1: return false
 return true

func _place(index: int, gx: int, gy: int) -> void:
 var piece: Dictionary = pieces[index]
 if not _can_place(piece['shape'], gx, gy):
  _notify('No cabe aqui')
  return
 for p in piece['shape']:
  board[gy+p[1]][gx+p[0]] = piece['color']
 score += piece['shape'].size() * 10
 pieces[index]['used'] = true
 var rows: Array = []
 var cols: Array = []
 for y in SIZE:
  var full := true
  for x in SIZE:
   if board[y][x] == -1: full = false
  if full: rows.append(y)
 for x in SIZE:
  var full := true
  for y in SIZE:
   if board[y][x] == -1: full = false
  if full: cols.append(x)
 var lines: int = rows.size() + cols.size()
 if lines > 0:
  combo += 1
  total_lines += lines
  score += 100 * lines * lines * combo
  for y in rows:
   for x in SIZE: board[y][x] = -1
  for x in cols:
   for y in SIZE: board[y][x] = -1
  _notify('COMBO x%d  +%d' % [combo, 100 * lines * lines * combo])
 else: combo = 0
 if score > best:
  best = score
  _save_best()
 var all_used := true
 for p in pieces:
  if not p['used']: all_used = false
 if all_used: _refill()
 if not _any_move():
  game_over = true
  _notify('Fin de partida')
 queue_redraw()

func _save_best() -> void:
 var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
 if file: file.store_string(JSON.stringify({'best':best}))

func _load_best() -> void:
 if FileAccess.file_exists(SAVE_PATH):
  var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
  if parsed is Dictionary: best = int(parsed.get('best', 0))

func _notify(text: String) -> void:
 toast = text
 toast_time = 1.7

func _process(delta: float) -> void:
 if toast_time > 0:
  toast_time -= delta
  queue_redraw()

func _input(event: InputEvent) -> void:
 var pos := Vector2.ZERO
 var pressed := false
 var released := false
 var moving := false
 if event is InputEventScreenTouch:
  pos = event.position
  pressed = event.pressed
  released = not event.pressed
 elif event is InputEventScreenDrag:
  pos = event.position
  moving = true
 elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
  pos = event.position
  pressed = event.pressed
  released = not event.pressed
 elif event is InputEventMouseMotion and dragging != -1:
  pos = event.position
  moving = true
 else: return
 if pressed:
  if show_help:
   show_help = false
   queue_redraw()
   return
  if game_over:
   if Rect2(100, 490, 280, 65).has_point(pos): new_game()
   return
  if Rect2(395, 35, 60, 55).has_point(pos):
   show_help = true
   queue_redraw()
   return
  if Rect2(20, 35, 60, 55).has_point(pos):
   new_game()
   return
  for i in 3:
   if pieces[i]['used']: continue
   var box := Rect2(28 + i * 148, 655, 128, 130)
   if box.has_point(pos):
    dragging = i
    drag_pos = pos
    drag_offset = Vector2(0, 95)
    queue_redraw()
    return
 if moving and dragging != -1:
  drag_pos = pos
  queue_redraw()
 if released and dragging != -1:
  drag_pos = pos
  var shape: Array = pieces[dragging]['shape']
  var dims := _dimensions(shape)
  var top_left := pos - drag_offset - Vector2(dims.x * CELL / 2.0, dims.y * CELL / 2.0)
  var gx := roundi((top_left.x - BOARD_X) / CELL)
  var gy := roundi((top_left.y - BOARD_Y) / CELL)
  if _can_place(shape, gx, gy): _place(dragging, gx, gy)
  dragging = -1
  queue_redraw()

func _dimensions(shape: Array) -> Vector2i:
 var mx := 0
 var my := 0
 for p in shape:
  mx = maxi(mx, p[0])
  my = maxi(my, p[1])
 return Vector2i(mx+1, my+1)

func _draw() -> void:
 draw_texture_rect(background, Rect2(0,0,480,850), false)
 draw_rect(Rect2(0,0,480,850), Color(0.02,0.03,0.13,0.25))
 _text('BLOCK FUSION', Vector2(240,72), 39, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
 _text('ARCADE', Vector2(240,100), 18, Color('#48dfff'), HORIZONTAL_ALIGNMENT_CENTER, 480)
 _panel(Rect2(48,120,181,78), Color(0.08,0.13,0.32,0.91))
 _panel(Rect2(251,120,181,78), Color(0.08,0.13,0.32,0.91))
 _text('PUNTOS', Vector2(138,146), 15, Color('#9ab5e4'), HORIZONTAL_ALIGNMENT_CENTER, 181)
 _text(str(score), Vector2(138,180), 31, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 181)
 _text('RECORD', Vector2(342,146), 15, Color('#9ab5e4'), HORIZONTAL_ALIGNMENT_CENTER, 181)
 _text(str(best), Vector2(342,180), 31, Color('#ffe175'), HORIZONTAL_ALIGNMENT_CENTER, 181)
 _panel(Rect2(40,212,400,400), Color(0.035,0.065,0.19,0.94))
 var preview := Vector2i(-100,-100)
 var valid := false
 if dragging != -1:
  var shape: Array = pieces[dragging]['shape']
  var dims := _dimensions(shape)
  var tl := drag_pos - drag_offset - Vector2(dims.x*CELL/2.0,dims.y*CELL/2.0)
  preview = Vector2i(roundi((tl.x-BOARD_X)/CELL), roundi((tl.y-BOARD_Y)/CELL))
  valid = _can_place(shape, preview.x, preview.y)
 for y in SIZE:
  for x in SIZE:
   var rect := Rect2(BOARD_X+x*CELL+2,BOARD_Y+y*CELL+2,CELL-4,CELL-4)
   var value: int = board[y][x]
   _block(rect, COLORS[value] if value >= 0 else Color(0.12,0.18,0.34,0.82), value >= 0)
 if dragging != -1 and valid:
  for p in pieces[dragging]['shape']:
   var x: int = preview.x+p[0]
   var y: int = preview.y+p[1]
   _block(Rect2(BOARD_X+x*CELL+2,BOARD_Y+y*CELL+2,CELL-4,CELL-4), COLORS[pieces[dragging]['color']].lightened(0.25), true)
 _text('ARRASTRA UNA PIEZA AL TABLERO', Vector2(240,644), 16, Color('#c6d9ff'), HORIZONTAL_ALIGNMENT_CENTER, 480)
 for i in 3:
  var rect := Rect2(28+i*148,655,128,130)
  _panel(rect, Color(0.08,0.13,0.31,0.88))
  if pieces[i]['used']: continue
  var shape: Array = pieces[i]['shape']
  var dims := _dimensions(shape)
  var cell := minf(30.0, minf(106.0/dims.x, 100.0/dims.y))
  var origin := rect.position + Vector2((128-dims.x*cell)/2.0,(130-dims.y*cell)/2.0)
  for p in shape:
   _block(Rect2(origin+Vector2(p[0]*cell,p[1]*cell)+Vector2(1,1),Vector2(cell-2,cell-2)), COLORS[pieces[i]['color']], true)
 if dragging != -1:
  var shape: Array = pieces[dragging]['shape']
  var dims := _dimensions(shape)
  var origin := drag_pos-drag_offset-Vector2(dims.x*CELL/2.0,dims.y*CELL/2.0)
  for p in shape:
   _block(Rect2(origin+Vector2(p[0]*CELL,p[1]*CELL)+Vector2(2,2),Vector2(CELL-4,CELL-4)), COLORS[pieces[dragging]['color']], true)
 _text('NUEVO', Vector2(47,62), 15, Color('#b7e6ff'), HORIZONTAL_ALIGNMENT_CENTER, 94)
 _text('AYUDA', Vector2(425,62), 15, Color('#b7e6ff'), HORIZONTAL_ALIGNMENT_CENTER, 94)
 if toast_time > 0: _text(toast, Vector2(240,817), 21, Color('#ffe071'), HORIZONTAL_ALIGNMENT_CENTER, 480)
 else: _text('Completa filas y columnas. ¡Haz combos!', Vector2(240,817), 14, Color('#a5c4e7'), HORIZONTAL_ALIGNMENT_CENTER, 480)
 if game_over:
  draw_rect(Rect2(0,0,480,850), Color(0.015,0.025,0.09,0.83))
  _panel(Rect2(55,310,370,265), Color(0.09,0.14,0.32,0.98))
  _text('FIN DE PARTIDA', Vector2(240,378), 32, Color('#ffdc68'), HORIZONTAL_ALIGNMENT_CENTER, 480)
  _text('Puntuacion: %d' % score, Vector2(240,426), 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
  _panel(Rect2(100,490,280,65), Color('#18a9e9'))
  _text('JUGAR OTRA VEZ', Vector2(240,532), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
 if show_help:
  draw_rect(Rect2(0,0,480,850), Color(0.015,0.025,0.09,0.89))
  _panel(Rect2(35,240,410,365), Color(0.09,0.14,0.32,0.98))
  _text('COMO JUGAR', Vector2(240,298), 30, Color('#ffe175'), HORIZONTAL_ALIGNMENT_CENTER, 480)
  _text('1. Arrastra las piezas al tablero.', Vector2(240,360), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
  _text('2. Completa filas o columnas.', Vector2(240,405), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
  _text('3. Encadena combos para sumar mas.', Vector2(240,450), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
  _text('4. Evita quedarte sin movimientos.', Vector2(240,495), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 480)
  _text('TOCA PARA CONTINUAR', Vector2(240,562), 17, Color('#48dfff'), HORIZONTAL_ALIGNMENT_CENTER, 480)

func _panel(rect: Rect2, color: Color) -> void:
 draw_rect(rect, Color(0.35,0.6,1.0,0.3), false, 2.0)
 draw_rect(rect.grow(-2), color)

func _block(rect: Rect2, color: Color, filled: bool) -> void:
 draw_rect(rect, color)
 if filled:
  draw_rect(Rect2(rect.position+Vector2(3,3),Vector2(rect.size.x-6,maxf(3,rect.size.y*0.17))), Color(1,1,1,0.24))
  draw_rect(rect, color.darkened(0.23), false, 2)

func _text(value: String, position: Vector2, size: int, color: Color, alignment: HorizontalAlignment, width: float) -> void:
 var font := ThemeDB.fallback_font
 var text_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
 var x := position.x
 if alignment == HORIZONTAL_ALIGNMENT_CENTER: x -= text_width/2.0
 draw_string(font, Vector2(x,position.y), value, HORIZONTAL_ALIGNMENT_LEFT, width, size, color)
