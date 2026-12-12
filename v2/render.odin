package main

import rl "vendor:raylib"
import "core:fmt"
import "core:math"


room_bg :: proc(room: int) -> rl.Color {
    i := room - 1
    if i < 0 || i >= ROOM_COUNT { i = 0 }
    return BG_COLORS[i]
}

// Hur synligt röret är under animationen (0 = helt borta)
tube_alpha :: proc(g: ^Game) -> f32 {
    switch g.state {
        case .ZOOM_IN:
            return anim_smoothstep(g.transition_timer / ANIM_ZOOM_IN_TIME) * 255.0
        case .TUBE:
            return 255.0
        case .ZOOM_OUT:
            return (1.0 - anim_smoothstep(g.transition_timer / ANIM_ZOOM_OUT_TIME)) * 255.0
        case .PLAY:
            return 0.0
    }
    return 0.0
}


// -- Portal: mörk bas + långa tunna streck som glider in mot spelplanen --
draw_portal :: proc(portal: Portal) {
    t := f32(rl.GetTime()) / PORTAL_PULSE_PERIOD
    step := int(t)
    phase := t - f32(step)
    pulse := anim_smoothstep(phase) // 0 -> 1 under varje puls

    // Subtil glow: stora lager först, starkast närmast portalen
    for layer in 0..<PORTAL_GLOW_LAYERS {
        idx := PORTAL_GLOW_LAYERS - 1 - layer
        pad := PORTAL_GLOW_STEP * f32(idx + 1) * portal.scale
        glow := PORTAL_GLOW_COLOR
        a := f32(PORTAL_GLOW_ALPHA) * (1.0 - f32(idx) / f32(PORTAL_GLOW_LAYERS))
        a *= 0.85 + 0.15 * pulse // liten andning i takt med pulsen
        glow.a = u8(a)
        glow_rect := rl.Rectangle{
            portal.rect.x - pad,
            portal.rect.y - pad,
            portal.rect.width + 2.0 * pad,
            portal.rect.height + 2.0 * pad,
        }
        rl.DrawRectangleRounded(glow_rect, 0.3, 0, glow)
    }

    rl.DrawRectangleRounded(portal.rect, 0.2, 0, PORTAL_BASE_COLOR)

    streak_width  := PORTAL_STREAK_WIDTH * portal.scale
    streak_height := PORTAL_STREAK_HEIGHT * portal.scale
    edge_margin: f32 = streak_width / 2.0 + 2.0

    for i in 0..<PORTAL_STREAK_COUNT {
        // 0 = ytterst mot väggen, 1 = innerst mot spelplanen
        slot := (f32(i) + 0.5) / f32(PORTAL_STREAK_COUNT) + pulse * PORTAL_STREAK_INWARD
        color := PORTAL_PULSE_COLORS[(step + i) % PORTAL_STREAK_COUNT]

        if portal.dir == .UP {
            // Tak: långa horisontella streck som rör sig nedåt
            y := portal.rect.y + edge_margin + slot * (portal.rect.height - 2.0 * edge_margin)
            long_offset := (portal.rect.width - streak_height) / 2.0
            streak := rl.Rectangle{
                portal.rect.x + long_offset,
                y - streak_width / 2.0,
                streak_height,
                streak_width,
            }
            rl.DrawRectangleRec(streak, color)
        } else {
            // Vägg: långa vertikala streck som rör sig in från väggen
            span := portal.rect.width - 2.0 * edge_margin
            x := f32(0)
            if portal.dir == .LEFT {
                x = portal.rect.x + edge_margin + slot * span
            } else {
                x = portal.rect.x + portal.rect.width - edge_margin - slot * span
            }
            long_offset := (portal.rect.height - streak_height) / 2.0
            streak := rl.Rectangle{
                x - streak_width / 2.0,
                portal.rect.y + long_offset,
                streak_width,
                streak_height,
            }
            rl.DrawRectangleRec(streak, color)
        }
    }
}


// -- Nyckeln i rum 7: stor gul nyckel med hål, skaft och tänder --
draw_key :: proc(g: ^Game) {
    if !is_key_room(g.current_room) || g.has_key { return }

    x := KEY_RECT.x
    y := KEY_RECT.y

    // Rund ring med hål
    rl.DrawCircleV(rl.Vector2{x + 30.0, y + 30.0}, 24.0, KEY_EDGE)
    rl.DrawCircleV(rl.Vector2{x + 30.0, y + 30.0}, 21.0, KEY_COLOR)

    // Skaft med två tänder
    rl.DrawRectangleRec(rl.Rectangle{x + 50.0, y + 23.0, 115.0, 14.0}, KEY_EDGE)
    rl.DrawRectangleRec(rl.Rectangle{x + 52.0, y + 25.0, 111.0, 10.0}, KEY_COLOR)
    rl.DrawRectangleRec(rl.Rectangle{x + 120.0, y + 37.0, 11.0, 18.0}, KEY_EDGE)
    rl.DrawRectangleRec(rl.Rectangle{x + 122.0, y + 37.0, 7.0, 16.0}, KEY_COLOR)
    rl.DrawRectangleRec(rl.Rectangle{x + 145.0, y + 37.0, 11.0, 18.0}, KEY_EDGE)
    rl.DrawRectangleRec(rl.Rectangle{x + 147.0, y + 37.0, 7.0, 16.0}, KEY_COLOR)

    // Hålet ritas sist så det förblir öppet
    rl.DrawCircleV(rl.Vector2{x + 30.0, y + 30.0}, 10.0, room_bg(g.current_room))
}

// -- Kistan i rum 9: brun kista med stort nyckelhål --
draw_box :: proc(g: ^Game) {
    if !is_chest_room(g.current_room) { return }

    r := BOX_RECT
    rl.DrawRectangleRounded(r, 0.12, 0, BOX_BORDER)
    inner := rl.Rectangle{r.x + 4.0, r.y + 4.0, r.width - 8.0, r.height - 8.0}
    rl.DrawRectangleRounded(inner, 0.12, 0, BOX_COLOR)

    hole_color := rl.BLACK
    if g.box_unlocked { hole_color = KEY_COLOR }
    cx := r.x + r.width / 2.0
    cy := r.y + r.height / 2.0 - 8.0
    rl.DrawCircleV(rl.Vector2{cx, cy}, 14.0, hole_color)
    rl.DrawRectangleRec(rl.Rectangle{cx - 6.0, cy, 12.0, 30.0}, hole_color)
}


// -- Svärdet i rum 16: stillastående och centrerat, ritat med primitiver --
draw_sword :: proc(g: ^Game) {
    if !is_sword_room(g.current_room) || g.has_sword { return }

    r := SWORD_RECT
    // Klinga med kant
    rl.DrawRectangleRec(rl.Rectangle{r.x + 43.0, r.y + 16.0, 114.0, 22.0}, SWORD_EDGE)
    rl.DrawRectangleRec(rl.Rectangle{r.x + 45.0, r.y + 18.0, 110.0, 18.0}, SWORD_COLOR)
    // Spets
    rl.DrawTriangle(
        {r.x + 155.0, r.y + 9.0},
        {r.x + 179.0, r.y + 27.0},
        {r.x + 155.0, r.y + 45.0},
        SWORD_COLOR,
    )
    // Parerstång och handtag med knopp
    rl.DrawRectangleRec(rl.Rectangle{r.x + 38.0, r.y + 5.0, 10.0, 44.0}, SWORD_EDGE)
    rl.DrawRectangleRec(rl.Rectangle{r.x + 40.0, r.y + 7.0, 6.0, 40.0}, SWORD_COLOR)
    rl.DrawRectangleRec(rl.Rectangle{r.x + 18.0, r.y + 20.0, 22.0, 12.0}, SWORD_EDGE)
    rl.DrawCircleV(rl.Vector2{r.x + 18.0, r.y + 26.0}, 8.0, SWORD_COLOR)
}

// -- Monsterform som skalas: används av stora monstret och de fyra små --
draw_monster_shape :: proc(r: rl.Rectangle, phase: f32, hits: int) {
    s := r.width / MONSTER_SIZE.x
    body, border := monster_colors_for_hits(hits)
    swing := 18.0 * s * math.sin(phase * 2.0)

    // Armar först, så kroppen ritas ovanpå dem
    arm_y := r.y + 42.0 * s
    rl.DrawLineEx({r.x + 18.0*s, arm_y}, {r.x - 12.0*s, arm_y + swing}, 12.0*s, border)
    rl.DrawLineEx({r.x + r.width - 18.0*s, arm_y}, {r.x + r.width + 12.0*s, arm_y - swing}, 12.0*s, border)

    rl.DrawRectangleRounded(r, 0.3, 0, border)
    inner := rl.Rectangle{r.x + 5.0*s, r.y + 5.0*s, r.width - 10.0*s, r.height - 10.0*s}
    rl.DrawRectangleRounded(inner, 0.3, 0, body)

    eye_y := r.y + 22.0 * s
    left_x := r.x + 55.0 * s
    right_x := r.x + 125.0 * s
    rl.DrawCircleV({left_x, eye_y}, 12.0*s, MONSTER_EYE)
    rl.DrawCircleV({right_x, eye_y}, 12.0*s, MONSTER_EYE)
    rl.DrawCircleV({left_x + 3.0*s, eye_y + 2.0*s}, 5.0*s, MONSTER_PUPIL)
    rl.DrawCircleV({right_x + 3.0*s, eye_y + 2.0*s}, 5.0*s, MONSTER_PUPIL)
}

// -- Stora monstret i rum 18 --
draw_monster :: proc(g: ^Game) {
    if !is_monster_room(g.current_room) || g.monster_defeated { return }
    draw_monster_shape(monster_rect(g), g.monster_phase, g.monster_hits)
}

// -- De fyra små monstren i rum 2 --
draw_small_monsters :: proc(g: ^Game) {
    if !is_small_monster_room(g.current_room) { return }
    for i in 0..<len(g.small_monsters) {
        m := g.small_monsters[i]
        if m.defeated { continue }
        draw_monster_shape(small_monster_rect(g, i), m.phase, m.hits)
    }
}


// -- 7-segment-siffra på bakgrunden --
draw_7seg_digit :: proc(digit: int, x, y, w, h, t: f32, color: rl.Color) {
    if digit < 0 || digit > 9 { return }

    vlen := (h - 3.0 * t) / 2.0

    // a=överst, b=övre höger, c=nedre höger, d=nederst,
    // e=nedre vänster, f=övre vänster, g=mitten
    segs := [7]rl.Rectangle{
        {x + t,     y,               w - 2.0*t, t},
        {x + w - t, y + t,           t, vlen},
        {x + w - t, y + (h + t)/2.0, t, vlen},
        {x + t,     y + h - t,       w - 2.0*t, t},
        {x,         y + (h + t)/2.0, t, vlen},
        {x,         y + t,           t, vlen},
        {x + t,     y + (h - t)/2.0, w - 2.0*t, t},
    }

    mask := ROOM_SEGMENTS[digit]
    for i in 0..<7 {
        if ((mask >> u8(i)) & 1) != 0 {
            rl.DrawRectangleRec(segs[i], color)
        }
    }
}

// Rumsnummer: en siffra i level 1, två siffror i level 2
draw_room_number :: proc(room: int) {
    color := ROOM_DIGIT_COLOR
    if level_for_room(room) == 2 { color = ROOM_DIGIT_COLOR_DARK }

    if room >= 10 {
        w: f32 = 110.0
        h: f32 = 220.0
        t: f32 = 16.0
        gap: f32 = 24.0
        x := (f32(SCREEN_WIDTH) - (2.0*w + gap)) / 2.0
        y := (f32(SCREEN_HEIGHT) - h) / 2.0
        draw_7seg_digit(room / 10, x, y, w, h, t, color)
        draw_7seg_digit(room % 10, x + w + gap, y, w, h, t, color)
    } else {
        w: f32 = 200.0
        h: f32 = 340.0
        t: f32 = 26.0
        x := (f32(SCREEN_WIDTH) - w) / 2.0
        y := (f32(SCREEN_HEIGHT) - h) / 2.0
        draw_7seg_digit(room, x, y, w, h, t, color)
    }
}


// Tunn ram runt hela rummet. Ritas efter bakgrunden men före portalerna,
// så att portaler som möter väggen täcker ramen (ingen ram runt portalen).
draw_room_border :: proc() {
    w := f32(SCREEN_WIDTH)
    h := f32(SCREEN_HEIGHT)
    t: f32 = ROOM_BORDER_THICKNESS

    rl.DrawRectangleRec(rl.Rectangle{0, 0, w, t}, ROOM_BORDER_COLOR)                 // topp
    rl.DrawRectangleRec(rl.Rectangle{0, h - t, w, t}, ROOM_BORDER_COLOR)             // botten
    rl.DrawRectangleRec(rl.Rectangle{0, t, t, h - 2.0*t}, ROOM_BORDER_COLOR)         // vänster
    rl.DrawRectangleRec(rl.Rectangle{w - t, t, t, h - 2.0*t}, ROOM_BORDER_COLOR)     // höger
}


/////////////////////////////////////////////
// -- Ritlogik (Grafik) --
draw_game :: proc(g: ^Game) {
    rl.BeginDrawing()

    // Bakgrund: pastell i spel -> mörk i röret -> pastell igen
    bg := room_bg(g.current_room)
    switch g.state {
        case .ZOOM_IN:
            t := anim_smoothstep(g.transition_timer / ANIM_ZOOM_IN_TIME)
            bg = rl.ColorLerp(bg, ANIM_BG_DARK, t)
        case .TUBE:
            bg = ANIM_BG_DARK
        case .ZOOM_OUT:
            t := anim_smoothstep(g.transition_timer / ANIM_ZOOM_OUT_TIME)
            bg = rl.ColorLerp(ANIM_BG_DARK, room_bg(g.pending_room), t)
        case .PLAY:
            // Oförändrat
    }
    rl.ClearBackground(bg)
    draw_room_border()

    // Stort rumsnummer på bakgrunden: nuvarande rum, mål-rum när röret börjar
    number := g.current_room
    if g.state == .TUBE || g.state == .ZOOM_OUT { number = g.pending_room }
    draw_room_number(number)

    // Allt i världen ritas genom kameran (zoom bara under animationen)
    rl.BeginMode2D(g.camera)

    // -- Röret med studsande boll --
    alpha := tube_alpha(g)
    if alpha > 0.0 {
        cx := g.tube_center.x
        cy := g.tube_center.y
        wall_len: f32 = 500.0
        wall_w: f32 = ANIM_TUBE_WALL_THICKNESS
        glow_w: f32 = wall_w * 0.375 // Glow-remsan skalar med väggens tjocklek

        wall_color := rl.ColorLerp(rl.DARKGRAY, rl.WHITE, g.tube_flash)
        wall_color.a = u8(alpha)
        glow_color := rl.Color{255, 255, 210, u8(alpha * 0.35)}

        if g.tube_dir == .UP {
            // Vertikalt rör: väggar till vänster och höger
            rl.DrawRectangleRounded(rl.Rectangle{cx - ANIM_TUBE_HALF_WIDTH - wall_w, cy - wall_len/2, wall_w, wall_len}, 0.3, 0, wall_color)
            rl.DrawRectangleRounded(rl.Rectangle{cx + ANIM_TUBE_HALF_WIDTH, cy - wall_len/2, wall_w, wall_len}, 0.3, 0, wall_color)
            rl.DrawRectangleRec(rl.Rectangle{cx - ANIM_TUBE_HALF_WIDTH - glow_w, cy - wall_len/2, glow_w, wall_len}, glow_color)
            rl.DrawRectangleRec(rl.Rectangle{cx + ANIM_TUBE_HALF_WIDTH, cy - wall_len/2, glow_w, wall_len}, glow_color)
        } else {
            // Horisontellt rör: tak och golv
            rl.DrawRectangleRounded(rl.Rectangle{cx - wall_len/2, cy - ANIM_TUBE_HALF_WIDTH - wall_w, wall_len, wall_w}, 0.3, 0, wall_color)
            rl.DrawRectangleRounded(rl.Rectangle{cx - wall_len/2, cy + ANIM_TUBE_HALF_WIDTH, wall_len, wall_w}, 0.3, 0, wall_color)
            rl.DrawRectangleRec(rl.Rectangle{cx - wall_len/2, cy - ANIM_TUBE_HALF_WIDTH - glow_w, wall_len, glow_w}, glow_color)
            rl.DrawRectangleRec(rl.Rectangle{cx - wall_len/2, cy + ANIM_TUBE_HALF_WIDTH, wall_len, glow_w}, glow_color)
        }
    }

    // -- Portaler: mörk bas med pulserande färgstreck --
    for portal in g.portals {
        draw_portal(portal)
    }

    // -- Nyckel (7), svärd (16), kista (9), monster (18) och rum 2:s små monster --
    draw_key(g)
    draw_sword(g)
    draw_box(g)
    draw_monster(g)
    draw_small_monsters(g)

    // -- Rita Paddel --
    rect_pad := rl.Rectangle{g.paddle_x, g.paddle_y, PADDLE_WIDTH, PADDLE_HEIGHT}
    rl.DrawRectangleRounded(rect_pad, 0.6, 0, rl.BLACK)
    rect_pad2 := rl.Rectangle{g.paddle_x+5, g.paddle_y+5, PADDLE_WIDTH-10, PADDLE_HEIGHT-10}
    rl.DrawRectangleRounded(rect_pad2, 0.6, 0, rl.GREEN)

    // Rita Boll
    rl.DrawCircleV(g.ball_pos, BALL_RADIUS+5, rl.BLACK)
    rl.DrawCircleV(g.ball_pos, BALL_RADIUS, rl.WHITE)

    // Rita alla aktiva block
    for block in g.blocks {
        if block.active {
            // stor svart rektangel (skapar svart kant)
            rect := rl.Rectangle{block.pos.x-5, block.pos.y-5, block.size.x+10, block.size.y+10}
            rl.DrawRectangleRounded(rect, 0.2, 0, rl.BLACK)
            // mitten med färg
            rect2 := rl.Rectangle{block.pos.x, block.pos.y, block.size.x, block.size.y}
            rl.DrawRectangleRounded(rect2, 0.2, 0, block.color)
        }
    }

    // Partiklar: små fyrkanter som flyger iväg och fadear ut
    for p in g.particles {
        a := p.life / p.max_life
        if a < 0 { a = 0 }
        c := p.color
        c.a = u8(f32(255) * a)
        rl.DrawRectangleRec(rl.Rectangle{p.pos.x - p.size/2.0, p.pos.y - p.size/2.0, p.size, p.size}, c)
    }

    rl.EndMode2D()

    // HUD ritas utanför kameran så den inte zoomas
    hud_color := rl.DARKGRAY
    if g.state != .PLAY { hud_color = rl.WHITE }

    // Liv: röda transparenta bollar uppe till vänster
    for i in 0..<g.lives {
        pos := rl.Vector2{LIFE_HUD_X + f32(i) * LIFE_HUD_SPACING, LIFE_HUD_Y}
        rl.DrawCircleV(pos, LIFE_BALL_RADIUS + 2.0, LIFE_BORDER)
        rl.DrawCircleV(pos, LIFE_BALL_RADIUS, LIFE_COLOR)
    }

    score_text := fmt.ctprintf("Score: %d", g.score)
    score_w := rl.MeasureText(score_text, 24)
    rl.DrawText(score_text, i32(SCREEN_WIDTH) - score_w - 10, 10, 24, hud_color)

    // Starttips: visas en kort stund när spelet börjar
    if g.start_hint_timer > 0 {
        hint: cstring = "SPACE / P = PAUSE"
        hint_size: i32 = 20
        w := rl.MeasureText(hint, hint_size)
        rl.DrawText(hint, i32(SCREEN_WIDTH)/2 - w/2, 12, hint_size, rl.DARKGRAY)
    }

    // Påminnelse om nyckeln eller svärdet (utanför kameran)
    if g.missing_key_timer > 0 {
        msg: cstring = "Nyckel saknas"
        if is_monster_room(g.current_room) { msg = "Svärd saknas" }
        w := rl.MeasureText(msg, 24)
        rl.DrawText(msg, i32(SCREEN_WIDTH)/2 - w/2, 240, 24, rl.DARKGRAY)
    }

    // Startfönster / meny ritas sist, ovanpå allt
    if g.difficulty_select { draw_difficulty_select(g) }
    if g.menu_open { draw_menu(g) }
    rl.EndDrawing()
}
