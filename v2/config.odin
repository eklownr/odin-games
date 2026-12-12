package main

import rl "vendor:raylib"
import "core:math"


// --- Konstanter ---
SCREEN_WIDTH  :: 800
SCREEN_HEIGHT :: 600
BALL_RADIUS   :: 10.0
PADDLE_WIDTH  :: 100.0
PADDLE_HEIGHT :: 20.0
BLOCK_SIZE    :: rl.Vector2{90.0, 30.0} // Standardstorlek för alla block

// --- Bollfysik: dela upp rörelsen så bollen inte hoppar igenom block ---
BALL_MAX_STEP  :: 8.0        // Max antal pixlar bollen flyttas per fysiksteg
BALL_MAX_STEPS :: 16         // Övre gräns på antal steg per frame
MAX_FRAME_DT   :: 1.0 / 30.0 // Klampa långa frames (t.ex. efter alt-tab)

// --- Starttips ---
START_HINT_TIME :: 5.0 // Sekunder som "SPACE / P = PAUSE" visas vid start

// --- Partiklar vid förstörda block/item ---
PARTICLE_MIN_COUNT :: 8
PARTICLE_MAX_COUNT :: 14
PARTICLE_MIN_SIZE  :: 3.0
PARTICLE_MAX_SIZE  :: 6.0
PARTICLE_MIN_LIFE  :: 0.25
PARTICLE_MAX_LIFE  :: 0.55
PARTICLE_MIN_SPEED :: 60.0
PARTICLE_MAX_SPEED :: 230.0
PARTICLE_GRAVITY   :: 320.0
PARTICLE_DRAG      :: 3.0

PARTICLE_COLOR_WHITE := rl.Color{255, 255, 255, 255}
PARTICLE_COLOR_GOLD  := rl.Color{255, 245, 170, 255}

// --- Segereffekt i rum 18: partiklar spelar i 5 s innan menyn visas ---
VICTORY_MENU_DELAY       :: 5.0  // Sekunder innan segermenyn öppnas
VICTORY_PARTICLE_LIFE    :: 5.0  // Varje segerpartikel lever hela väntetiden
VICTORY_PARTICLE_GRAVITY :: 55.0 // Låg gravitation så partiklarna svävar kvar
VICTORY_BURST_COUNT      :: 100  // Partiklar i den stora första explosionen
VICTORY_BURST_MIN_COUNT  :: 10   // Partiklar i varje mindre burst
VICTORY_BURST_MAX_COUNT  :: 18
VICTORY_BURST_INTERVAL   :: 0.30 // Sekunder mellan de mindre burstarna
VICTORY_BURST_SPREAD_X   :: 150.0 // Hur långt runt monstret partiklarna sprids
VICTORY_BURST_SPREAD_Y   :: 30.0

ROOM_COUNT :: 18                 // Antal rum (1-18, två level om 9 rum)
ROOMS_PER_LEVEL :: 9
LEVEL_COUNT :: 2

BASE_SPEEDS := [LEVEL_COUNT]f32{300.0, 400.0} // Bollens basfart per level

level_for_room :: proc(room: int) -> int {
    level := (room - 1) / ROOMS_PER_LEVEL + 1
    if level < 1 { level = 1 }
    if level > LEVEL_COUNT { level = LEVEL_COUNT }
    return level
}

level_start_room :: proc(level: int) -> int {
    return (level - 1) * ROOMS_PER_LEVEL + 1
}

level_end_room :: proc(level: int) -> int {
    return level * ROOMS_PER_LEVEL
}

base_speed_for_level :: proc(level: int) -> f32 {
    i := level - 1
    if i < 0 { i = 0 }
    if i >= LEVEL_COUNT { i = LEVEL_COUNT - 1 }
    return BASE_SPEEDS[i]
}

base_speed_for_room :: proc(room: int) -> f32 {
    return base_speed_for_level(level_for_room(room))
}

// Nyckel bara i level 1 (rum 7), kista bara i level 1 (rum 9).
// I level 2 ersätts kistan av ett monster i rum 18 och ett svärd i rum 16.
is_key_room :: proc(room: int) -> bool {
    return room == 7
}

is_chest_room :: proc(room: int) -> bool {
    return room == 9
}

is_sword_room :: proc(room: int) -> bool {
    return room == 16
}

is_monster_room :: proc(room: int) -> bool {
    return room == 18
}

is_small_monster_room :: proc(room: int) -> bool {
    return room == 2
}

// --- Rum-animation: zoom in på bollen, studs i rör, zoom ut ---
ANIM_ZOOM_MAX        :: 6.0      // Hur mycket kameran zoomar in
ANIM_ZOOM_IN_TIME    :: 0.6      // Sekunder
ANIM_TUBE_TIME       :: 2.0
ANIM_ZOOM_OUT_TIME   :: 0.8
ANIM_TUBE_HALF_WIDTH     :: 40.0  // Avstånd från rörets mitt till väggarna
ANIM_TUBE_WALL_THICKNESS :: 8.0   // Tjocklek på rörväggen
ANIM_TUBE_SPEED          :: 350.0 // Studshastighet mot rörväggen
ANIM_TUBE_UP_HALF_LENGTH   :: 40.0 // Bollens väg uppåt (från botten till toppen)
ANIM_TUBE_SIDE_HALF_LENGTH :: 60.0 // Bollens väg åt höger/vänster
ANIM_BG_DARK         :: rl.Color{28, 30, 42, 255}

BLIP_POOL_COUNT :: 5           // Antal samtidiga block-ljud
BLIP_COOLDOWN   :: 0.05        // Minsta tid (s) mellan block-ljud

// --- Nyckel & kista (rum 7 respektive rum 9) ---
MISSING_KEY_TIME :: 1.5        // Sekunder som "Nyckel saknas" visas
// Nyckel och svärd delar plats: 2x2 block, stillastående på översta raden
PICKUP_RECT :: rl.Rectangle{310.0, 50.0, 180.0, 60.0}
KEY_RECT  :: PICKUP_RECT
BOX_RECT  :: rl.Rectangle{350.0, 120.0, 100.0, 90.0}
KEY_COLOR      := rl.Color{255, 203, 50, 255}
KEY_EDGE       := rl.Color{150, 105, 20, 255}
BOX_COLOR      := rl.Color{150, 90, 45, 255}
BOX_BORDER     := rl.Color{90, 50, 25, 255}

// --- Svärd och monster i level 2 ---
MISSING_SWORD_TIME :: 1.5        // Sekunder som "Svärd saknas" visas
SWORD_RECT  :: PICKUP_RECT // 2x2 block, still och centrerad i x
SWORD_COLOR := rl.Color{225, 235, 250, 255}
SWORD_EDGE  := rl.Color{60, 70, 95, 255}

MONSTER_SIZE      :: rl.Vector2{180.0, 60.0} // 2x2 block
MONSTER_Y         :: 40.0
MONSTER_CENTER_X  :: 400.0
MONSTER_AMPLITUDE :: 280.0 // Sinusvåg: x = 400 +/- 280
MONSTER_PERIOD    :: 4.0   // Sekunder per hela fram-och-tillbaka-sväng
MONSTER_BODY_GREEN  := rl.Color{95, 205, 125, 255}  // grön kropp från början
MONSTER_BORDER_GREEN:= rl.Color{30, 80, 45, 255}    // mörkgrön kant
MONSTER_BODY_RED    := rl.Color{225, 70, 70, 255}   // röd kropp efter första träffen
MONSTER_BORDER_RED  := rl.Color{130, 25, 25, 255}  // mörkröd kant
MONSTER_EYE       := rl.Color{255, 255, 255, 255}
MONSTER_PUPIL     := rl.Color{20, 20, 30, 255}

// Fyra små monster i rum 2: en per blockrad, samma storlek som ett block
SMALL_MONSTER_SIZE    :: BLOCK_SIZE // 90x30
SMALL_MONSTER_Y       := [4]f32{50.0, 100.0, 150.0, 200.0}
SMALL_MONSTER_CENTER_X := [4]f32{700.0, 520.0, 280.0, 120.0}
SMALL_MONSTER_AMPLITUDE :: 55.0 // 700 + 55 + 45 = 800, precis innanför kanten
SMALL_MONSTER_PERIOD    :: MONSTER_PERIOD

Small_Monster :: struct {
    phase:    f32,
    hits:     int,
    defeated: bool,
}

// Stor halvtransparent 7-segment-siffra på bakgrunden
ROOM_DIGIT_COLOR      := rl.Color{0, 0, 0, 128}       // svart, ca 50% transparant (level 1)
ROOM_DIGIT_COLOR_DARK := rl.Color{255, 255, 255, 90} // vit, svagare (level 2)
ROOM_SEGMENTS := [10]u8{
    0x3F, // 0
    0x06, // 1
    0x5B, // 2
    0x4F, // 3
    0x66, // 4
    0x6D, // 5
    0x7D, // 6
    0x07, // 7
    0x7F, // 8
    0x6F, // 9
}

// Pastellbakgrunder per rum i level 1
BG_ROOM_1 :: rl.Color{92, 163, 192, 255}  // ljus skyblue
BG_ROOM_2 :: rl.Color{212, 175, 142, 255} // ljus orange
BG_ROOM_3 :: rl.Color{173, 148, 173, 255} // ljus lila
BG_ROOM_4 :: rl.Color{157, 212, 177, 255} // ljus mint
BG_ROOM_5 :: rl.Color{212, 207, 162, 255} // ljus gul
BG_ROOM_6 :: rl.Color{212, 182, 192, 255} // ljus rosa
BG_ROOM_7 :: rl.Color{162, 202, 202, 255} // ljus turkos
BG_ROOM_8 :: rl.Color{212, 192, 162, 255} // ljus aprikos
BG_ROOM_9 :: rl.Color{189, 182, 205, 255} // ljus lavendel

// Mörkare bakgrunder per rum i level 2 (samma nyanser, nedskalade)
BG_ROOM_10 :: rl.Color{55, 100, 120, 255}  // mörk skyblue
BG_ROOM_11 :: rl.Color{125, 105, 85, 255}  // mörk orange
BG_ROOM_12 :: rl.Color{105, 90, 105, 255}  // mörk lila
BG_ROOM_13 :: rl.Color{95, 125, 105, 255}  // mörk mint
BG_ROOM_14 :: rl.Color{125, 120, 95, 255}  // mörk gul
BG_ROOM_15 :: rl.Color{125, 110, 115, 255} // mörk rosa (nyckelrummet)
BG_ROOM_16 :: rl.Color{95, 120, 120, 255}  // mörk turkos
BG_ROOM_17 :: rl.Color{125, 115, 95, 255}  // mörk aprikos
BG_ROOM_18 :: rl.Color{110, 105, 125, 255} // mörk lavendel (kistrummet)

// Portal-animation: fyra tunna streck som pulserar inåt
PORTAL_PULSE_PERIOD :: 0.2      // Sekunder per färgsteg/puls
PORTAL_STREAK_COUNT :: 4
PORTAL_STREAK_WIDTH  :: 3.0   // Tjocklek på strecket
PORTAL_STREAK_HEIGHT :: 100.0  // Längd på strecket längs portalen
PORTAL_STREAK_INWARD :: 0.10   // Hur långt inåt mot spelplanen strecken glider per puls
PORTAL_CLEAR_SCALE   :: 2.0     // Portaler blir dubbelt så stora när alla block är borta
PORTAL_BASE_COLOR   := rl.Color{70, 72, 85, 255} // Mörkgrå bas
PORTAL_PULSE_COLORS := [4]rl.Color{BG_ROOM_4, BG_ROOM_5, BG_ROOM_6, BG_ROOM_7}

// Subtil, fast varmgul/vit glow runt portalen
PORTAL_GLOW_COLOR  := rl.Color{255, 238, 190, 255}
PORTAL_GLOW_LAYERS :: 3
PORTAL_GLOW_STEP   :: 6.0  // px per lager
PORTAL_GLOW_ALPHA  :: 45   // Max-alpha per lager (avtar utåt)

BG_COLORS := [ROOM_COUNT]rl.Color{
    BG_ROOM_1, BG_ROOM_2, BG_ROOM_3,
    BG_ROOM_4, BG_ROOM_5, BG_ROOM_6,
    BG_ROOM_7, BG_ROOM_8, BG_ROOM_9,
    BG_ROOM_10, BG_ROOM_11, BG_ROOM_12,
    BG_ROOM_13, BG_ROOM_14, BG_ROOM_15,
    BG_ROOM_16, BG_ROOM_17, BG_ROOM_18,
}

// Tunn svart ram runt spelplanen i alla rum
ROOM_BORDER_COLOR     :: rl.BLACK
ROOM_BORDER_THICKNESS :: 6.0


// --- Svårighetsgrad / liv ---
Difficulty :: enum {
    NORMAL,
    EASY,
}

LIVES_NORMAL :: 3
LIVES_EASY  :: 10

LIFE_BALL_RADIUS :: 9.0
LIFE_HUD_X       :: 14.0
LIFE_HUD_Y       :: 18.0
LIFE_HUD_SPACING :: 24.0
LIFE_COLOR       := rl.Color{230, 60, 60, 140}
LIFE_BORDER      := rl.Color{120, 20, 20, 180}

lives_for_difficulty :: proc(d: Difficulty) -> int {
    switch d {
    case .EASY:   return LIVES_EASY
    case .NORMAL: return LIVES_NORMAL
    }
    return LIVES_NORMAL
}

apply_difficulty :: proc(g: ^Game, d: Difficulty) {
    g.difficulty = d
    g.max_lives = lives_for_difficulty(d)
    g.lives = g.max_lives
}

refill_lives :: proc(g: ^Game) {
    g.lives = g.max_lives
}

life_hud_rect :: proc(index: int) -> rl.Rectangle {
    x := f32(LIFE_HUD_X) + f32(index) * f32(LIFE_HUD_SPACING)
    y := f32(LIFE_HUD_Y)
    r := f32(LIFE_BALL_RADIUS)
    return rl.Rectangle{
        x      = x - r,
        y      = y - r,
        width  = r * 2.0,
        height = r * 2.0,
    }
}

// --- Datatyper ---
Game_State :: enum {
    PLAY,
    ZOOM_IN,
    TUBE,
    ZOOM_OUT,
}

Tube_Direction :: enum { UP, RIGHT, LEFT }

Block :: struct {
    pos: rl.Vector2,
    size: rl.Vector2,
    active: bool, // Avgör om blocket ska ritas/kollidera
    color: rl.Color,
}

Particle :: struct {
    pos:      rl.Vector2,
    vel:      rl.Vector2,
    size:     f32,
    life:     f32,
    max_life: f32,
    color:    rl.Color,
    gravity:  f32, // Partikelns egen gravitation (segerpartiklar svävar)
}

Portal :: struct {
    rect:         rl.Rectangle,
    target_room:  int,
    dir:          Tube_Direction,
    scale:        f32, // 1.0 = normal, PORTAL_CLEAR_SCALE när blocken är slut
}

Game :: struct {
    score_text:     cstring,
    score:          int,
    ball_pos:       rl.Vector2,
    ball_speed_x:   f32,
    ball_speed_y:   f32,
    target_speed:   f32,
    paddle_x:       f32,
    paddle_y:       f32,
    paddle_speed:   f32,
    blip_low:       rl.Sound,
    blip_mid:       rl.Sound,
    blip_high:      rl.Sound,
    blip_high2:     rl.Sound,
    blip_pool:      [BLIP_POOL_COUNT]rl.Sound, // Aliaser för block-ljud
    last_blip_time: f64,                       // För att undvika ljud-stapling
    bg_music_house:    rl.Music,    // Loopande bakgrundsmusik (house.ogg)
    bg_music_sunshine: rl.Music,    // Loopande bakgrundsmusik (sunshine.ogg)
    bg_music_tango:    rl.Music,    // Loopande bakgrundsmusik (tango.ogg)
    bg_track:          Music_Track, // Låten som spelas just nu
    blocks:         [dynamic]Block,              // Lista med block (aktivt rum)
    portals:        [dynamic]Portal,             // Portaler i tak/vägg (enda sättet att byta rum)
    rooms:          [ROOM_COUNT][dynamic]Block, // Mallar för rum 1-18
    current_room:   int,                         // Vilket rum spelas just nu

    // Rum-animation
    state:            Game_State,
    transition_timer: f32,
    pending_room:     int,
    tube_center:      rl.Vector2,
    transition_from:  rl.Vector2,
    tube_start:       rl.Vector2,
    tube_exit_pos:    rl.Vector2,
    tube_dir:         Tube_Direction,
    tube_flash:       f32,
    camera:           rl.Camera2D,

    // Meny (P eller Space pausar)
    menu_open:        bool,
    menu_index:       int,
    start_hint_timer: f32, // Återstående tid för starttipset

    // Svårighet och liv
    difficulty:            Difficulty,
    max_lives:             int,
    lives:                 int,
    difficulty_select:     bool, // Visas vid start innan spelet börjar
    difficulty_menu_index: int,

    // Nyckel/kista, svärd/monster och seger
    has_key:             bool, // Nyckeln hämtad i rum 7 (tappas vid bolltapp)
    box_unlocked:        bool, // Kistan i rum 9 öppnad (level 1)
    has_sword:           bool, // Svärdet hämtat i rum 16 (tappas vid bolltapp)
    monster_defeated:    bool, // Monstret i rum 18 besegrat (level 2)
    monster_hits:        int,  // Antal träffar på monstret (0-3)
    monster_phase:       f32,  // Fas i monstrets sinusrörelse
    monster_x:           f32,  // Monstrets mitt-x just nu
    small_monsters:      [4]Small_Monster, // Rum 2:s fyra små monster
    won:                 bool, // Spelet fryst efter segern
    victory_timer:       f32,  // Återstående tid för segereffekten innan menyn
    victory_burst_timer: f32,  // Nedräkning till nästa mindre partikelburst
    missing_key_timer:   f32,  // Återstående tid för "Nyckel saknas"/"Svärd saknas"

    // Sparad bana per rum: portalresor behåller blocken, bolltapp nollställer
    saved_blocks: [ROOM_COUNT][dynamic]Block,
    room_saved:   [ROOM_COUNT]bool,

    particles: [dynamic]Particle,
}

// Monstren är gröna tills första träffen, därefter röda
monster_colors_for_hits :: proc(hits: int) -> (rl.Color, rl.Color) {
    if hits > 0 {
        return MONSTER_BODY_RED, MONSTER_BORDER_RED
    }
    return MONSTER_BODY_GREEN, MONSTER_BORDER_GREEN
}

monster_colors :: proc(g: ^Game) -> (rl.Color, rl.Color) {
    return monster_colors_for_hits(g.monster_hits)
}

// Monsterets kollisionsyta, flyttas av sinusvågen i update_game
monster_rect :: proc(g: ^Game) -> rl.Rectangle {
    return rl.Rectangle{
        x      = g.monster_x - MONSTER_SIZE.x / 2.0,
        y      = MONSTER_Y,
        width  = MONSTER_SIZE.x,
        height = MONSTER_SIZE.y,
    }
}

reset_small_monsters :: proc(g: ^Game) {
    for i in 0..<len(g.small_monsters) {
        g.small_monsters[i] = Small_Monster{}
    }
}

// Kollisionsytan för ett av de fyra små monstren i rum 2
small_monster_rect :: proc(g: ^Game, i: int) -> rl.Rectangle {
    m := g.small_monsters[i]
    cx := SMALL_MONSTER_CENTER_X[i] + math.sin(m.phase) * SMALL_MONSTER_AMPLITUDE
    return rl.Rectangle{
        x      = cx - SMALL_MONSTER_SIZE.x / 2.0,
        y      = SMALL_MONSTER_Y[i],
        width  = SMALL_MONSTER_SIZE.x,
        height = SMALL_MONSTER_SIZE.y,
    }
}
