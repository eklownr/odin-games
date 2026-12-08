package main

import rl "vendor:raylib"


// -- Portaler: mörka block med pulserande streck i tak/vägg --
clear_portals :: proc(g: ^Game) {
    resize(&g.portals, 0)
}

portal_scale_for :: proc(g: ^Game) -> f32 {
    // I rum 2 växer portalerna när alla små monster är borta
    if is_small_monster_room(g.current_room) {
        for m in g.small_monsters {
            if !m.defeated { return 1.0 }
        }
        return PORTAL_CLEAR_SCALE
    }
    if len(g.blocks) == 0 { return PORTAL_CLEAR_SCALE }
    return 1.0
}

portal_rect :: proc(dir: Tube_Direction, scale: f32) -> rl.Rectangle {
    cx := f32(SCREEN_WIDTH) / 2.0
    cy := f32(SCREEN_HEIGHT) / 2.0
    thick: f32 = 4.0 * scale
    length: f32 = PORTAL_STREAK_HEIGHT * scale

    r := rl.Rectangle{}
    switch dir {
        case .UP:
            r = {cx - length/2.0, 0, length, thick}
        case .RIGHT:
            r = {f32(SCREEN_WIDTH) - thick, cy - length/2.0, thick, length}
        case .LEFT:
            r = {0, cy - length/2.0, thick, length}
    }
    return r
}

add_portal :: proc(g: ^Game, dir: Tube_Direction, target: int) {
    scale := portal_scale_for(g)
    append(&g.portals, Portal{
        rect         = portal_rect(dir, scale),
        target_room  = target,
        dir          = dir,
        scale        = scale,
    })
}

// Uppdatera både hittbox och streckstorlek när blocken tar slut
update_portal_scale :: proc(g: ^Game) {
    scale := portal_scale_for(g)
    for &portal in g.portals {
        portal.scale = scale
        portal.rect = portal_rect(portal.dir, scale)
    }
}

// Samma 3x3-karta för båda leveln. base = 0 för rum 1-9, 9 för rum 10-18.
// Karta:    base+7 base+8 base+9
//           base+4 base+5 base+6
//           base+1 base+2 base+3   (start: base+2)
spawn_grid_portals :: proc(g: ^Game, base: int) {
    room := g.current_room - base
    switch room {
        case 1:
            add_portal(g, .UP, base+4)
            add_portal(g, .RIGHT, base+2)
        case 2:
            add_portal(g, .LEFT, base+1)
            add_portal(g, .RIGHT, base+3)
        case 3:
            add_portal(g, .LEFT, base+2)
            add_portal(g, .UP, base+6)
        case 4:
            add_portal(g, .RIGHT, base+5)
        case 5:
            add_portal(g, .LEFT, base+4)
            add_portal(g, .RIGHT, base+6)
            add_portal(g, .UP, base+8)
        case 6:
            add_portal(g, .LEFT, base+5)
        case 7:
            add_portal(g, .RIGHT, base+8)
        case 8:
            add_portal(g, .LEFT, base+7)
            add_portal(g, .RIGHT, base+9)
        case 9:
            // Väg tillbaka mot nyckelrummet i level 1 (rum 7)
            add_portal(g, .LEFT, base+8)
    }
}

spawn_portals :: proc(g: ^Game) {
    clear_portals(g)
    base := level_start_room(level_for_room(g.current_room)) - 1
    spawn_grid_portals(g, base)
}


////////////////////////////////////////
// -- Spara banan när vi lämnar ett rum via portal --
save_current_blocks :: proc(g: ^Game) {
    room := g.current_room
    if room < 1 || room > ROOM_COUNT { return }

    idx := room - 1
    resize(&g.saved_blocks[idx], 0)
    for block in g.blocks {
        if block.active { append(&g.saved_blocks[idx], block) }
    }
    g.room_saved[idx] = true
}

// -- Set new Room --
set_new_room :: proc(g: ^Game, rm: int) {
    room := rm
    if room < 1 || room > ROOM_COUNT { room = 1 }
    idx := room - 1
    previous_room := g.current_room

    // reset game blocks, Töm den nuvarande listan först
    resize(&g.blocks, 0)
    clear_particles(g)
    g.target_speed = base_speed_for_room(room) // reset bollfart till levelns basfart
    g.current_room = room

    // Välj bakgrundsmusik baserat på rumsnummer (ingen omstart om samma låt)
    if room != previous_room {
        sync_background_music_for_room(g, g.current_room)
    }

    if g.room_saved[idx] {
        // Återvänd via portal: banan ska se exakt likadan ut som när vi lämnade
        for b in g.saved_blocks[idx] {
            append(&g.blocks, b)
        }
    } else if room == 11 {
        // Rum 11 får nya slumpmässiga färger varje gång (samma pilmall som förr)
        for template in g.rooms[1] {
            b := template // Kopiera så template-färgerna inte ändras
            b.color = rl.Color{
                u8(rl.GetRandomValue(0, 255)),
                u8(rl.GetRandomValue(0, 255)),
                u8(rl.GetRandomValue(0, 255)),
                255,
            }
            append(&g.blocks, b)
        }
    } else if room == 2 {
        // Rum 2 har inga block – de fyra små monstren är hindret
    } else {
        // Övriga rum kopieras direkt från sin mall
        for b in g.rooms[idx] {
            append(&g.blocks, b)
        }
    }

    // Portaler finns från start i varje rum
    spawn_portals(g)
}

// -- Tvinga fram en färsk bana (bolltapp) --
reset_room :: proc(g: ^Game, room: int) {
    rm := room
    if rm < 1 || rm > ROOM_COUNT { rm = 1 }
    g.room_saved[rm-1] = false
    set_new_room(g, rm)
}


// -- reset ball --
reset_ball :: proc(g: ^Game) {
    g.ball_pos.y = f32(SCREEN_HEIGHT) / 2.0
    g.ball_pos.x = f32(SCREEN_WIDTH) / 2.0
    g.ball_speed_x = 0.0      // Starta utan sidledshastighet
    g.ball_speed_y = base_speed_for_room(g.current_room)
}
