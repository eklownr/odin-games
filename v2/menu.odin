package main

import rl "vendor:raylib"


// --- Menyn: skyblue ruta, svart kant och svart text ---
MENU_BOX_WIDTH  :: 400.0 // 50% av fönstrets bredd
MENU_BOX_HEIGHT :: 300.0 // 50% av fönstrets höjd
MENU_BORDER     :: 4.0

MENU_TITLE_SIZE  :: 30
MENU_ITEM_SIZE   :: 24
MENU_FOOTER_SIZE :: 28

MENU_TITLE_Y  :: 24.0  // relativt ruts övre kant
MENU_ITEM_Y   :: 85.0  // första valet
MENU_SPACING  :: 45.0
MENU_FOOTER_Y :: 220.0 // raden som "Next Room" frigjorde vid vinst

Menu_Action :: enum {
    NONE,
    CONTINUE,
    END_GAME,
    NEXT_ROOM,
    NEXT_LEVEL,
    PLAY_AGAIN,
}


menu_box :: proc() -> rl.Rectangle {
    return rl.Rectangle{
        x      = (f32(SCREEN_WIDTH) - MENU_BOX_WIDTH) / 2.0,
        y      = (f32(SCREEN_HEIGHT) - MENU_BOX_HEIGHT) / 2.0,
        width  = MENU_BOX_WIDTH,
        height = MENU_BOX_HEIGHT,
    }
}

// Efter vinst i level 1 ersätts Next Room av Next Level.
can_go_next_level :: proc(g: ^Game) -> bool {
    return g.won && level_for_room(g.current_room) < LEVEL_COUNT
}

menu_item_count :: proc(g: ^Game) -> int {
    if g.won {
        if can_go_next_level(g) { return 4 }
        return 3 // Sista leveln: bara Continue, End Game och Play Again
    }
    return 4
}

menu_item_text :: proc(g: ^Game, i: int) -> cstring {
    if g.won {
        if can_go_next_level(g) {
            switch i {
                case 0: return "Continue"
                case 1: return "End Game"
                case 2: return "Next Level"
                case 3: return "Play Again"
            }
        } else {
            switch i {
                case 0: return "Continue"
                case 1: return "End Game"
                case 2: return "Play Again"
            }
        }
        return ""
    }

    switch i {
        case 0: return "Continue"
        case 1: return "End Game"
        case 2: return "Next Room"
        case 3: return "Play Again"
    }
    return ""
}

menu_item_rect :: proc(g: ^Game, i: int) -> rl.Rectangle {
    box := menu_box()
    text := menu_item_text(g, i)
    w := f32(rl.MeasureText(text, MENU_ITEM_SIZE))
    y := box.y + MENU_ITEM_Y + f32(i) * MENU_SPACING
    return rl.Rectangle{
        x      = f32(SCREEN_WIDTH)/2.0 - w/2.0 - 8.0,
        y      = y - 4.0,
        width  = w + 16.0,
        height = f32(MENU_ITEM_SIZE) + 8.0,
    }
}

draw_centered_text :: proc(text: cstring, center_x: f32, y: f32, size: i32, color: rl.Color) {
    w := f32(rl.MeasureText(text, size))
    rl.DrawText(text, i32(center_x - w/2.0), i32(y), size, color)
}


open_menu :: proc(g: ^Game) {
    g.menu_open = true
    g.menu_index = 0
}

close_menu :: proc(g: ^Game) {
    g.menu_open = false
}

toggle_menu :: proc(g: ^Game) {
    if g.menu_open {
        close_menu(g)
    } else {
        open_menu(g)
    }
}

menu_activate :: proc(g: ^Game) -> Menu_Action {
    if g.won {
        if can_go_next_level(g) {
            // Next Room är ersatt av Next Level
            switch g.menu_index {
                case 0:
                    close_menu(g)
                    return .CONTINUE
                case 1:
                    close_menu(g)
                    return .END_GAME
                case 2:
                    return .NEXT_LEVEL
                case 3:
                    return .PLAY_AGAIN
            }
        } else {
            // Sista leveln: index 2 är Play Again
            switch g.menu_index {
                case 0:
                    close_menu(g)
                    return .CONTINUE
                case 1:
                    close_menu(g)
                    return .END_GAME
                case 2:
                    return .PLAY_AGAIN
            }
        }
        return .NONE
    }

    switch g.menu_index {
        case 0:
            close_menu(g)
            return .CONTINUE
        case 1:
            close_menu(g)
            return .END_GAME
        case 2:
            return .NEXT_ROOM
        case 3:
            return .PLAY_AGAIN
    }
    return .NONE
}

// Hoppa direkt till nästa rum inom samma level (9 -> 1, 18 -> 10).
menu_next_room :: proc(g: ^Game) {
    level := level_for_room(g.current_room)
    first := level_start_room(level)
    last := level_end_room(level)

    next := g.current_room + 1
    if next > last { next = first }

    if next == first {
        g.has_key = false
        g.box_unlocked = false
        g.has_sword = false
        g.monster_defeated = false
        g.monster_hits = 0
        g.monster_phase = 0
        g.monster_x = MONSTER_CENTER_X
    }
    reset_small_monsters(g)
    g.won = false
    g.victory_timer = 0
    g.victory_burst_timer = 0

    reset_room(g, next)
    reset_ball(g)
    close_menu(g)
}

// Fortsätt till level 2 efter segern i rum 9.
menu_next_level :: proc(g: ^Game) {
    next_level := level_for_room(g.current_room) + 1
    if next_level > LEVEL_COUNT { next_level = LEVEL_COUNT }

    g.has_key = false
    g.box_unlocked = false
    g.has_sword = false
    g.monster_defeated = false
    g.monster_hits = 0
    g.monster_phase = 0
    g.monster_x = MONSTER_CENTER_X
    reset_small_monsters(g)
    g.won = false
    g.victory_timer = 0
    g.victory_burst_timer = 0
    g.missing_key_timer = 0
    g.state = .PLAY
    g.transition_timer = 0
    g.tube_flash = 0
    g.camera.target = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0}
    g.camera.zoom = 1.0

    // Level 1 börjar i rum 2, level 2 i rum 11
    reset_room(g, level_start_room(next_level) + 1)
    reset_ball(g)
    close_menu(g)
}

// Full omstart: tillbaka till rum 2 med allt nollställt.
menu_play_again :: proc(g: ^Game) {
    g.score = 0
    g.has_key = false
    g.box_unlocked = false
    g.has_sword = false
    g.monster_defeated = false
    g.monster_hits = 0
    g.monster_phase = 0
    g.monster_x = MONSTER_CENTER_X
    reset_small_monsters(g)
    g.won = false
    g.victory_timer = 0
    g.victory_burst_timer = 0
    g.missing_key_timer = 0
    g.state = .PLAY
    g.transition_timer = 0
    g.tube_flash = 0
    g.camera.target = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0}
    g.camera.zoom = 1.0
    refill_lives(g)

    for i in 0..<ROOM_COUNT {
        resize(&g.saved_blocks[i], 0)
        g.room_saved[i] = false
    }

    reset_room(g, 2) // Start rummet: färska block, portaler och bollfart
    reset_ball(g)
    close_menu(g)
}


update_menu :: proc(g: ^Game) -> Menu_Action {
    count := menu_item_count(g)
    if g.menu_index >= count { g.menu_index = count - 1 }

    if rl.IsKeyPressed(.UP) || rl.IsKeyPressed(.W) {
        g.menu_index -= 1
        if g.menu_index < 0 { g.menu_index = count - 1 }
        rl.PlaySound(g.blip_mid)
    }
    if rl.IsKeyPressed(.DOWN) || rl.IsKeyPressed(.S) {
        g.menu_index += 1
        if g.menu_index >= count { g.menu_index = 0 }
        rl.PlaySound(g.blip_mid)
    }

    if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.SPACE) {
        return menu_activate(g)
    }

    if rl.IsMouseButtonPressed(.LEFT) {
        mouse := rl.GetMousePosition()
        for i in 0..<count {
            if rl.CheckCollisionPointRec(mouse, menu_item_rect(g, i)) {
                g.menu_index = i
                return menu_activate(g)
            }
        }
    }

    return .NONE
}


draw_menu :: proc(g: ^Game) {
    box := menu_box()
    center_x := f32(SCREEN_WIDTH) / 2.0

    rl.DrawRectangleRec(box, rl.SKYBLUE)
    rl.DrawRectangleLinesEx(box, MENU_BORDER, rl.BLACK)

    title: cstring = "MENU"
    if g.won {
        if level_for_room(g.current_room) == 1 {
            title = "Level 1 complete!"
        } else {
            title = "Level 2 complete!"
        }
    }
    draw_centered_text(title, center_x, box.y + MENU_TITLE_Y, MENU_TITLE_SIZE, rl.BLACK)

    for i in 0..<menu_item_count(g) {
        y := box.y + MENU_ITEM_Y + f32(i) * MENU_SPACING
        if i == g.menu_index {
            draw_centered_text(">", center_x - 90.0, y, MENU_ITEM_SIZE, rl.BLACK)
        }
        draw_centered_text(menu_item_text(g, i), center_x, y, MENU_ITEM_SIZE, rl.BLACK)
    }

    if g.won && level_for_room(g.current_room) == LEVEL_COUNT {
        draw_centered_text("All levels cleared", center_x, box.y + MENU_FOOTER_Y, MENU_FOOTER_SIZE, rl.BLACK)
    }
}


// --- Startfönster: välj svårighetsgrad ---

difficulty_item_count :: proc() -> int { return 2 }

difficulty_item_text :: proc(i: int) -> cstring {
    switch i {
    case 0: return "Normal (3 liv)"
    case 1: return "Easy (10 liv)"
    }
    return ""
}

difficulty_item_rect :: proc(i: int) -> rl.Rectangle {
    box := menu_box()
    text := difficulty_item_text(i)
    w := f32(rl.MeasureText(text, MENU_ITEM_SIZE))
    y := box.y + MENU_ITEM_Y + f32(i) * MENU_SPACING
    return rl.Rectangle{
        x      = f32(SCREEN_WIDTH)/2.0 - w/2.0 - 8.0,
        y      = y - 4.0,
        width  = w + 16.0,
        height = f32(MENU_ITEM_SIZE) + 8.0,
    }
}

select_difficulty :: proc(g: ^Game, index: int) {
    if index == 1 {
        apply_difficulty(g, .EASY)
    } else {
        apply_difficulty(g, .NORMAL)
    }
    g.difficulty_select = false
    g.menu_open = false
}

update_difficulty_select :: proc(g: ^Game) -> bool {
    count := difficulty_item_count()
    if g.difficulty_menu_index >= count { g.difficulty_menu_index = count - 1 }

    if rl.IsKeyPressed(.UP) || rl.IsKeyPressed(.W) {
        g.difficulty_menu_index -= 1
        if g.difficulty_menu_index < 0 { g.difficulty_menu_index = count - 1 }
        rl.PlaySound(g.blip_mid)
    }
    if rl.IsKeyPressed(.DOWN) || rl.IsKeyPressed(.S) {
        g.difficulty_menu_index += 1
        if g.difficulty_menu_index >= count { g.difficulty_menu_index = 0 }
        rl.PlaySound(g.blip_mid)
    }

    if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.SPACE) {
        select_difficulty(g, g.difficulty_menu_index)
        return true
    }

    if rl.IsMouseButtonPressed(.LEFT) {
        mouse := rl.GetMousePosition()
        for i in 0..<count {
            if rl.CheckCollisionPointRec(mouse, difficulty_item_rect(i)) {
                g.difficulty_menu_index = i
                select_difficulty(g, i)
                return true
            }
        }
    }

    return false
}

draw_difficulty_select :: proc(g: ^Game) {
    box := menu_box()
    center_x := f32(SCREEN_WIDTH) / 2.0

    rl.DrawRectangleRec(box, rl.SKYBLUE)
    rl.DrawRectangleLinesEx(box, MENU_BORDER, rl.BLACK)

    draw_centered_text("VÄLJ LÄGE", center_x, box.y + MENU_TITLE_Y, MENU_TITLE_SIZE, rl.BLACK)

    for i in 0..<difficulty_item_count() {
        y := box.y + MENU_ITEM_Y + f32(i) * MENU_SPACING
        if i == g.difficulty_menu_index {
            draw_centered_text(">", center_x - 110.0, y, MENU_ITEM_SIZE, rl.BLACK)
        }
        draw_centered_text(difficulty_item_text(i), center_x, y, MENU_ITEM_SIZE, rl.BLACK)
    }

    draw_centered_text("Enter / Space = välj", center_x, box.y + MENU_FOOTER_Y, 20, rl.BLACK)
}
