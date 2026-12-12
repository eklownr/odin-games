package main

import rl "vendor:raylib"


/////////////////////////////////////////////
// 3. Main (Initiering & Loop)
main :: proc() {
    rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, "Odin Breakout")
    defer rl.CloseWindow()

    // Initiera ljudsystemet
    rl.InitAudioDevice()
    defer rl.CloseAudioDevice() // Stäng ljudet när programmet avslutas

    // Initiera spelstaten
    game: Game = {
        ball_pos     = { f32(SCREEN_WIDTH)/2.0,  f32(SCREEN_HEIGHT)/2.0},
        ball_speed_x = 0.0,
        ball_speed_y = base_speed_for_room(2),
        target_speed = base_speed_for_room(2),
        paddle_x     = f32(SCREEN_WIDTH)/2.0 - PADDLE_WIDTH/2.0,
        paddle_y     = f32(SCREEN_HEIGHT) - 40.0,
        paddle_speed = 500.0,
        blip_low    = load_blip(0.8),
        blip_mid    = load_blip(1.0),
        blip_high   = load_blip(1.5),
        blip_high2  = load_blip(2.0),
        bg_music_house    = load_background_music(raw_data(HOUSE_OGG), len(HOUSE_OGG)),
        bg_music_sunshine = load_background_music(raw_data(SUNSHINE_OGG), len(SUNSHINE_OGG)),
        bg_music_tango    = load_background_music(raw_data(TANGO_OGG), len(TANGO_OGG)),
        bg_track          = music_track_for_room(2),
        current_room = 2, // Start i mitten av bottenraden

        state            = .PLAY,
        transition_timer = 0,
        pending_room     = 1,
        tube_center      = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0},
        transition_from  = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0},
        tube_start       = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0},
        tube_exit_pos    = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0},
        tube_dir         = .UP,
        tube_flash       = 0,
        camera = rl.Camera2D{
            offset   = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0},
            target   = {f32(SCREEN_WIDTH) / 2.0, f32(SCREEN_HEIGHT) / 2.0},
            rotation = 0,
            zoom     = 1,
        },
        menu_open           = false,
        menu_index          = 0,
        start_hint_timer    = START_HINT_TIME,
        difficulty          = .NORMAL,
        max_lives           = LIVES_NORMAL,
        lives               = LIVES_NORMAL,
        difficulty_select   = true,
        difficulty_menu_index = 0,
        has_key             = false,
        box_unlocked        = false,
        has_sword           = false,
        monster_defeated    = false,
        monster_hits        = 0,
        monster_phase       = 0,
        monster_x           = MONSTER_CENTER_X,
        won                 = false,
        victory_timer       = 0,
        victory_burst_timer = 0,
        missing_key_timer   = 0,
    }

    defer rl.UnloadSound(game.blip_low)
    defer rl.UnloadSound(game.blip_mid)
    defer rl.UnloadSound(game.blip_high)
    defer rl.UnloadSound(game.blip_high2)
    defer unload_blip_pool(&game) // Måste städas innan original-ljudet
    defer rl.UnloadMusicStream(game.bg_music_house)
    defer rl.UnloadMusicStream(game.bg_music_sunshine)
    defer rl.UnloadMusicStream(game.bg_music_tango)
    defer delete(game.particles)

    init_blip_pool(&game)

    // Starta bakgrundsmusiken; music.looping gör att den loopar automatiskt
    rl.PlayMusicStream(current_background_music(&game))

    init_rooms(&game)


    // Sett flagga: avsluta game loop
    should_close: bool = false

    for !rl.WindowShouldClose() && !should_close {
        dt := rl.GetFrameTime()

        rl.UpdateMusicStream(current_background_music(&game)) // Fyll på musikbufferten varje frame

        // Startfönster: välj svårighetsgrad innan spelet börjar
        if game.difficulty_select {
            if update_difficulty_select(&game) {
                // Valet är gjort, starttipset kan visas
            }
            draw_game(&game)
            if rl.IsKeyDown(.Q) { should_close = true }
            continue
        }

        if game.start_hint_timer > 0 {
            game.start_hint_timer -= dt
            if game.start_hint_timer < 0 { game.start_hint_timer = 0 }
        }

        // Space pausar när menyn är stängd. I menyn behåller Space sin
        // funktion att välja alternativ, så Enter/Space fungerar som förut.
        pause_pressed := rl.IsKeyPressed(.P)
        skip_menu_input := false
        if !game.menu_open && rl.IsKeyPressed(.SPACE) {
            pause_pressed = true
            skip_menu_input = true // Öppna bara menyn, välj inte ett val direkt
        }
        if pause_pressed { toggle_menu(&game) } // P eller Space pausar / återupptar

        if game.menu_open {
            // Menyn fryser spelet; valen hanteras i menu.odin
            if !skip_menu_input {
                switch update_menu(&game) {
                    case .END_GAME:   should_close = true
                    case .NEXT_ROOM: menu_next_room(&game)
                    case .NEXT_LEVEL: menu_next_level(&game)
                    case .PLAY_AGAIN: menu_play_again(&game)
                    case .CONTINUE, .NONE: // inget mer att göra
                }
            }
        } else {
            update_game(&game, dt) // Uppdatera logik
        }

        draw_game(&game)       // Rita grafik

        if rl.IsKeyDown(.Q) { should_close = true } // Stäng ner med q
    }
}
