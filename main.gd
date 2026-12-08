extends Node2D
## ASTRO CATCH v1.0 - Juego movil de recolectar (Godot 4.2+)
## Flujo: Menu > Juego > Pausa / Fin del juego. Pantalla vertical 720 x 1280.
## Arrastra la nave para atrapar estrellas (+1) y gemas (+5), toma corazones
## (+1 vida) y esquiva las bombas (-1 vida). Todo se dibuja por codigo.

const W := 720.0
const H := 1280.0
const SAVE_PATH := "user://astrocatch.cfg"
const START_LIVES := 3
const MAX_LIVES := 5
const PLAYER_Y := 1110.0
const PLAYER_W := 170.0
const SFX_NAMES := ["catch", "gem", "heart", "hit", "over", "click"]

const GOLD := Color("#FFD54F")
const CYAN := Color("#4FC3F7")
const PINK := Color("#E040FB")
const RED := Color("#FF5252")
const WHITE := Color("#FFFFFF")
const INK := Color("#0B1026")
const NAVY_TOP := Color("#0B1026")
const NAVY_BOT := Color("#3A2A6B")

enum State { MENU, PLAY, PAUSE, OVER }


class Item:
    var kind: String = "star"
    var pos: Vector2 = Vector2.ZERO
    var vy: float = 300.0
    var sway: float = 0.0
    var phase: float = 0.0
    var rot: float = 0.0
    var spin: float = 0.0
    var r: float = 32.0


var state: int = State.MENU
var items: Array = []
var particles: Array = []
var texts: Array = []
var bg_stars: Array = []
var sfx: Dictionary = {}
var font: Font

var score: int = 0
var best: int = 0
var lives: int = START_LIVES
var combo: int = 0
var combo_timer: float = 0.0
var elapsed: float = 0.0
var spawn_t: float = 0.0
var player_x: float = W / 2.0
var target_x: float = W / 2.0
var hurt_t: float = 0.0
var shake: float = 0.0
var t_anim: float = 0.0
var sound_on: bool = true
var new_record: bool = false

var star_pts := PackedVector2Array()
var heart_pts := PackedVector2Array()
var _off := Vector2.ZERO


func _ready() -> void:
    randomize()
    font = ThemeDB.fallback_font
    _load_save()
    for n in SFX_NAMES:
        var p := AudioStreamPlayer.new()
        p.stream = load("res://audio/%s.wav" % n)
        add_child(p)
        sfx[n] = p
    for i in 70:
        bg_stars.append(Vector3(randf() * W, randf() * H, randf_range(0.2, 1.0)))
    for k in 10:
        var ang := -PI / 2.0 + TAU * k / 10.0
        var rad := 1.0 if k % 2 == 0 else 0.45
        star_pts.append(Vector2(cos(ang), sin(ang)) * rad)
    for k in 32:
        var t := TAU * k / 32.0
        var hx := 16.0 * pow(sin(t), 3.0)
        var hy := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
        heart_pts.append(Vector2(hx, hy + 2.0) / 17.0)


# ---------------------------------------------------------------- guardado
func _load_save() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        best = int(cfg.get_value("game", "best", 0))
        sound_on = bool(cfg.get_value("game", "sound", true))


func _save() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("game", "best", best)
    cfg.set_value("game", "sound", sound_on)
    cfg.save(SAVE_PATH)


func _sfx(n: String) -> void:
    if sound_on and sfx.has(n):
        var p: AudioStreamPlayer = sfx[n]
        p.play()


# ---------------------------------------------------------------- entrada
func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var st: InputEventScreenTouch = event
        if st.pressed:
            _on_press(st.position)
    elif event is InputEventScreenDrag:
        var sd: InputEventScreenDrag = event
        if state == State.PLAY:
            target_x = clampf(sd.position.x, PLAYER_W / 2.0, W - PLAYER_W / 2.0)
    elif event.is_action_pressed("ui_cancel"):
        _go_back()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        if state == State.PLAY:
            state = State.PAUSE
    elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _go_back()


func _go_back() -> void:
    match state:
        State.PLAY:
            state = State.PAUSE
        State.PAUSE:
            state = State.PLAY
        State.OVER:
            state = State.MENU
        State.MENU:
            get_tree().quit()


func _btns() -> Dictionary:
    match state:
        State.MENU:
            return {"play": Rect2(160, 700, 400, 110), "sound": Rect2(160, 840, 400, 90)}
        State.PLAY:
            return {"pause": Rect2(610, 30, 80, 80)}
        State.PAUSE:
            return {"resume": Rect2(160, 560, 400, 100), "menu": Rect2(160, 690, 400, 100)}
        State.OVER:
            return {"retry": Rect2(160, 790, 400, 100), "menu": Rect2(160, 920, 400, 90)}
    return {}


func _on_press(pos: Vector2) -> void:
    var b := _btns()
    for key in b:
        var r: Rect2 = b[key]
        if r.has_point(pos):
            _do(String(key))
            return
    if state == State.PLAY:
        target_x = clampf(pos.x, PLAYER_W / 2.0, W - PLAYER_W / 2.0)


func _do(key: String) -> void:
    match key:
        "play", "retry":
            _sfx("click")
            _start_game()
        "sound":
            sound_on = not sound_on
            _save()
            _sfx("click")
        "pause":
            _sfx("click")
            state = State.PAUSE
        "resume":
            _sfx("click")
            state = State.PLAY
        "menu":
            _sfx("click")
            items.clear()
            state = State.MENU


func _start_game() -> void:
    items.clear()
    particles.clear()
    texts.clear()
    score = 0
    lives = START_LIVES
    combo = 0
    combo_timer = 0.0
    elapsed = 0.0
    spawn_t = 0.6
    player_x = W / 2.0
    target_x = W / 2.0
    hurt_t = 0.0
    shake = 0.0
    new_record = false
    state = State.PLAY


# ---------------------------------------------------------------- logica
func _process(delta: float) -> void:
    t_anim += delta
    var boost := 2.0 if state == State.PLAY else 1.0
    for i in bg_stars.size():
        var s: Vector3 = bg_stars[i]
        s.y += (18.0 + 70.0 * s.z) * delta * boost
        if s.y > H + 5.0:
            s.y = -5.0
            s.x = randf() * W
        bg_stars[i] = s
    if state == State.PLAY:
        _update_game(delta)
    _update_fx(delta)
    queue_redraw()


func _update_game(delta: float) -> void:
    elapsed += delta
    var dir := Input.get_axis("ui_left", "ui_right")
    if dir != 0.0:
        target_x = clampf(target_x + dir * 800.0 * delta, PLAYER_W / 2.0, W - PLAYER_W / 2.0)
    player_x = lerpf(player_x, target_x, clampf(delta * 18.0, 0.0, 1.0))
    hurt_t = maxf(0.0, hurt_t - delta)
    shake = maxf(0.0, shake - delta * 30.0)
    if combo > 0:
        combo_timer -= delta
        if combo_timer <= 0.0:
            combo = 0
    spawn_t -= delta
    if spawn_t <= 0.0:
        _spawn()
        spawn_t = maxf(0.32, 0.85 - elapsed * 0.008)
    var speed_mul := 1.0 + minf(elapsed / 90.0, 1.2)
    for i in range(items.size() - 1, -1, -1):
        var it: Item = items[i]
        it.pos.y += it.vy * speed_mul * delta
        it.pos.x += sin(it.phase + elapsed * 2.0) * it.sway * delta
        it.rot += it.spin * delta
        if _hits_player(it):
            items.remove_at(i)
            _collect(it)
            if state != State.PLAY:
                return
        elif it.pos.y > H + 60.0:
            items.remove_at(i)


func _spawn() -> void:
    var it := Item.new()
    var w_star := 62.0
    var w_gem := 9.0
    var w_heart := 5.0 if lives < MAX_LIVES else 0.0
    var w_bomb := 24.0 + minf(elapsed * 0.25, 16.0)
    var roll := randf() * (w_star + w_gem + w_heart + w_bomb)
    if roll < w_star:
        it.kind = "star"
    elif roll < w_star + w_gem:
        it.kind = "gem"
    elif roll < w_star + w_gem + w_heart:
        it.kind = "heart"
    else:
        it.kind = "bomb"
    it.pos = Vector2(randf_range(60.0, W - 60.0), -60.0)
    it.vy = randf_range(250.0, 330.0) * (1.15 if it.kind == "bomb" else 1.0)
    it.sway = randf_range(0.0, 45.0)
    it.phase = randf() * TAU
    it.spin = randf_range(-2.0, 2.0)
    it.r = 36.0 if it.kind == "bomb" else 32.0
    items.append(it)


func _hits_player(it: Item) -> bool:
    var rect := Rect2(player_x - PLAYER_W / 2.0 - 10.0, PLAYER_Y - 40.0, PLAYER_W + 20.0, 70.0)
    var cx := clampf(it.pos.x, rect.position.x, rect.end.x)
    var cy := clampf(it.pos.y, rect.position.y, rect.end.y)
    return it.pos.distance_to(Vector2(cx, cy)) < it.r


func _collect(it: Item) -> void:
    match it.kind:
        "star":
            _gain(1, it.pos, GOLD)
            _sfx("catch")
        "gem":
            _gain(5, it.pos, PINK)
            _sfx("gem")
        "heart":
            if lives < MAX_LIVES:
                lives += 1
            _burst(it.pos, RED, 14)
            _text(it.pos, "+1 VIDA", RED)
            _sfx("heart")
        "bomb":
            lives -= 1
            combo = 0
            hurt_t = 0.6
            shake = 14.0
            _burst(it.pos, Color("#FF9800"), 22)
            _sfx("hit")
            if lives <= 0:
                _game_over()


func _gain(base: int, pos: Vector2, col: Color) -> void:
    combo += 1
    combo_timer = 2.5
    var mult := mini(1 + int(combo / 5.0), 4)
    var pts := base * mult
    score += pts
    _burst(pos, col, 10)
    _text(pos, "+%d" % pts, col)


func _game_over() -> void:
    state = State.OVER
    shake = 0.0
    new_record = score > best
    if new_record:
        best = score
    _save()
    _sfx("over")


func _burst(pos: Vector2, col: Color, n: int) -> void:
    for i in n:
        var a := randf() * TAU
        var sp := randf_range(80.0, 320.0)
        particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * sp,
                "life": randf_range(0.35, 0.7), "max": 0.7, "col": col})


func _text(pos: Vector2, s: String, col: Color) -> void:
    texts.append({"pos": pos, "text": s, "life": 0.8, "col": col})


func _update_fx(delta: float) -> void:
    for i in range(particles.size() - 1, -1, -1):
        var p: Dictionary = particles[i]
        p["life"] = float(p["life"]) - delta
        p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
        if float(p["life"]) <= 0.0:
            particles.remove_at(i)
    for i in range(texts.size() - 1, -1, -1):
        var t: Dictionary = texts[i]
        t["life"] = float(t["life"]) - delta
        t["pos"] = Vector2(t["pos"]) + Vector2(0.0, -70.0 * delta)
        if float(t["life"]) <= 0.0:
            texts.remove_at(i)


# ---------------------------------------------------------------- dibujo
func _draw() -> void:
    _off = Vector2.ZERO
    if shake > 0.0:
        _off = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
    _draw_bg()
    if state == State.MENU:
        _draw_menu()
        return
    _draw_world()
    _draw_hud()
    if state == State.PAUSE:
        _draw_pause()
    elif state == State.OVER:
        _draw_over()


func _xf(pts: PackedVector2Array, c: Vector2, rot: float, sc: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in pts:
        out.append(c + _off + p.rotated(rot) * sc)
    return out


func _txt(s: String, y: float, size: int, col: Color) -> void:
    draw_string(font, Vector2(0.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, col)


func _txt_c(s: String, c: Vector2, size: int, col: Color) -> void:
    draw_string(font, Vector2(c.x - 200.0, c.y + size * 0.35), s,
            HORIZONTAL_ALIGNMENT_CENTER, 400.0, size, col)


func _btn(r: Rect2, label: String, col: Color, size: int = 44) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = col
    sb.set_corner_radius_all(26)
    draw_style_box(sb, r)
    _txt_c(label, r.get_center(), size, INK)


func _draw_bg() -> void:
    var bands := 24
    for i in bands:
        var c := NAVY_TOP.lerp(NAVY_BOT, float(i) / float(bands - 1))
        draw_rect(Rect2(0.0, i * H / bands, W, H / bands + 1.0), c)
    draw_circle(Vector2(560.0, 230.0), 70.0, Color(1, 1, 1, 0.07))
    for s in bg_stars:
        var v: Vector3 = s
        var a := 0.25 + 0.55 * v.z * (0.6 + 0.4 * sin(t_anim * 2.0 + v.x))
        draw_circle(Vector2(v.x, v.y), 1.0 + 1.8 * v.z, Color(1, 1, 1, a))


func _draw_world() -> void:
    for o in items:
        var it: Item = o
        var c := it.pos + _off
        match it.kind:
            "star":
                draw_circle(c, it.r * 1.3, Color(GOLD, 0.15))
                draw_colored_polygon(_xf(star_pts, it.pos, it.rot, it.r * 1.25), GOLD)
            "gem":
                var dia := PackedVector2Array([Vector2(0, -1), Vector2(0.8, -0.15), Vector2(0, 1), Vector2(-0.8, -0.15)])
                var top := PackedVector2Array([Vector2(0, -1), Vector2(0.8, -0.15), Vector2(-0.8, -0.15)])
                draw_colored_polygon(_xf(dia, it.pos, it.rot * 0.3, it.r * 1.1), PINK)
                draw_colored_polygon(_xf(top, it.pos, it.rot * 0.3, it.r * 1.1), PINK.lightened(0.4))
            "heart":
                draw_colored_polygon(_xf(heart_pts, it.pos, 0.0, it.r * 1.05), RED)
            "bomb":
                draw_circle(c, it.r, Color("#2B2F3A"))
                draw_arc(c, it.r, 0.0, TAU, 32, RED, 4.0)
                draw_line(c + Vector2(it.r * 0.45, -it.r * 0.85), c + Vector2(it.r * 0.8, -it.r * 1.25), Color("#BCAAA4"), 5.0)
                draw_circle(c + Vector2(it.r * 0.8, -it.r * 1.25), 6.0 + 3.0 * sin(t_anim * 20.0), Color("#FF9800"))
                _txt_c("!", c, 44, RED)
    # nave
    var pc := Vector2(player_x, PLAYER_Y) + _off
    var body := CYAN
    if hurt_t > 0.0 and int(hurt_t * 20.0) % 2 == 0:
        body = RED
    var fl := 16.0 + 8.0 * sin(t_anim * 25.0)
    draw_colored_polygon(PackedVector2Array([pc + Vector2(-22, 38), pc + Vector2(22, 38), pc + Vector2(0, 58.0 + fl)]), Color("#FF9800"))
    draw_circle(pc + Vector2(0, 10), 30.0, Color("#B3E5FC"))
    draw_colored_polygon(PackedVector2Array([pc + Vector2(-85, 12), pc + Vector2(85, 12), pc + Vector2(58, 44), pc + Vector2(-58, 44)]), body)
    draw_rect(Rect2(pc.x - 85.0, pc.y + 6.0, 170.0, 10.0), body.lightened(0.35))
    # efectos
    for p in particles:
        var d: Dictionary = p
        var a := clampf(float(d["life"]) / float(d["max"]), 0.0, 1.0)
        var col: Color = d["col"]
        draw_circle(Vector2(d["pos"]) + _off, 5.0 * a + 1.0, Color(col, a))
    for tx in texts:
        var d2: Dictionary = tx
        var a2 := clampf(float(d2["life"]) / 0.8, 0.0, 1.0)
        var col2: Color = d2["col"]
        _txt_c(String(d2["text"]), Vector2(d2["pos"]), 36, Color(col2, a2))


func _draw_hud() -> void:
    draw_string(font, Vector2(30.0, 76.0), str(score), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 64, WHITE)
    for i in MAX_LIVES:
        var col := RED if i < lives else Color(1, 1, 1, 0.18)
        draw_colored_polygon(_xf(heart_pts, Vector2(44.0 + i * 42.0, 126.0), 0.0, 17.0), col)
    if combo >= 5:
        var mult := mini(1 + int(combo / 5.0), 4)
        draw_string(font, Vector2(30.0, 196.0), "COMBO x%d" % mult, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 34, GOLD)
    draw_string(font, Vector2(30.0, 1250.0), "RECORD %d" % best, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 26, Color(1, 1, 1, 0.6))
    var pb := Rect2(610, 30, 80, 80)
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(1, 1, 1, 0.18)
    sb.set_corner_radius_all(20)
    draw_style_box(sb, pb)
    draw_rect(Rect2(632, 50, 10, 40), WHITE)
    draw_rect(Rect2(658, 50, 10, 40), WHITE)


func _draw_menu() -> void:
    var bob := sin(t_anim * 2.0) * 12.0
    draw_circle(Vector2(360.0, 200.0 + bob), 110.0, Color(GOLD, 0.12))
    draw_colored_polygon(_xf(star_pts, Vector2(360.0, 200.0 + bob), t_anim * 0.6, 80.0), GOLD)
    _txt("ASTRO", 420.0, 110, GOLD)
    _txt("CATCH", 530.0, 110, CYAN)
    _txt("Atrapa estrellas y esquiva las bombas", 600.0, 30, Color(1, 1, 1, 0.85))
    _btn(Rect2(160, 700, 400, 110), "JUGAR", GOLD, 54)
    _btn(Rect2(160, 840, 400, 90), "SONIDO: SI" if sound_on else "SONIDO: NO", CYAN, 36)
    _txt("RECORD: %d" % best, 1010.0, 40, WHITE)
    _txt("v1.0", 1240.0, 24, Color(1, 1, 1, 0.5))


func _draw_pause() -> void:
    draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
    _txt("PAUSA", 460.0, 80, WHITE)
    _btn(Rect2(160, 560, 400, 100), "REANUDAR", GOLD, 44)
    _btn(Rect2(160, 690, 400, 100), "MENU", CYAN, 44)


func _draw_over() -> void:
    draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
    _txt("FIN DEL JUEGO", 380.0, 72, RED)
    _txt("PUNTOS", 470.0, 36, Color(1, 1, 1, 0.8))
    _txt(str(score), 590.0, 120, GOLD)
    if new_record:
        _txt("¡NUEVO RECORD!", 680.0, 44, PINK)
    else:
        _txt("RECORD: %d" % best, 680.0, 40, WHITE)
    _btn(Rect2(160, 790, 400, 100), "JUGAR DE NUEVO", GOLD, 38)
    _btn(Rect2(160, 920, 400, 90), "MENU", CYAN, 40)
