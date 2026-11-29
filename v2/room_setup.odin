package main

import rl "vendor:raylib"


////////////////////////////////////////////
// -- Rumsuppsättning: bygg mallar och starta i rum 2 --

init_rooms :: proc(g: ^Game) {
    build_room_templates(g)

    // Starta på rum 2
    for b in g.rooms[1] {
        append(&g.blocks, b)
    }

    // Portaler är alltid öppna – de är enda sättet att byta rum
    spawn_portals(g)
}

build_room_templates :: proc(g: ^Game) {
    // Bygg mallarna för alla 9 rum (4 rader x 7 kolumner)
    for i in 0..<28 {
        row := i / 7
        col := i % 7

        block := Block{
            pos    = {50.0 + f32(i) * 102.0, 50.0},
            size   = BLOCK_SIZE,
            active = true,
            color  = rl.YELLOW,
        }
        if i+1 > 7{
            block.pos = {50.0 + f32(i-7) * 102.0, 100.0}
            block.color = rl.BLUE
        }
        if i+1 > 14{
            block.pos = {50.0 + f32(i-14) * 102.0, 150.0}
            block.color = rl.PURPLE
        }
        if i+1 > 21{
            block.pos = {50.0 + f32(i-21) * 102.0, 200.0}
            block.color = rl.RED
        }

        // Rum 1: triangel (som tidigare)
        if !(i==7 || i==13 || i==14 || i==15 || i==19 || i==20 || i==21 || i==22 || i==23 || i==25 || i==26 || i==27) {
            append(&g.rooms[0], block)
        }

        // Rum 2: pil upp
        arrow := (row == 0 && col == 3) ||
                 (row == 1 && col >= 2 && col <= 4) ||
                 (row == 2 && col >= 1 && col <= 5) ||
                 (row == 3 && col == 3)
        if arrow {
            append(&g.rooms[1], block) // Färgerna slumpas i set_new_room
        }

        // Rum 3: schackmönster i grönt och orange (som tidigare)
        block3 := block
        if (row + col) % 2 == 0 {
            block3.color = rl.GREEN
        } else {
            block3.color = rl.ORANGE
        }
        append(&g.rooms[2], block3)

        // Rum 4: glesare vertikala ränder i skyblue/magenta
        if row == 0 || row == 2 {
            block4 := block
            if col % 2 == 0 {
                block4.color = rl.SKYBLUE
            } else {
                block4.color = rl.MAGENTA
            }
            append(&g.rooms[3], block4)
        }

        // Rum 5: diagonala band i guld/violett, ett band borttaget
        if (row + col) % 3 != 2 {
            block5 := block
            switch (row + col) % 3 {
                case 0: block5.color = rl.GOLD
                case 1: block5.color = rl.VIOLET
                case:   // 2 används inte
            }
            append(&g.rooms[4], block5)
        }

        // Rum 6: var tredje kolumn, färg per rad
        if col % 3 == 0 {
            block6 := block
            switch row {
                case 0: block6.color = rl.GOLD
                case 1: block6.color = rl.PINK
                case 2: block6.color = rl.SKYBLUE
                case 3: block6.color = rl.GREEN
            }
            append(&g.rooms[5], block6)
        }

        // Rum 8: färgsekvens guld/magenta/lime/skyblue, vartannat block
        if i % 2 == 0 {
            block8 := block
            switch i % 4 {
                case 0: block8.color = rl.GOLD
                case 1: block8.color = rl.MAGENTA
                case 2: block8.color = rl.LIME
                case 3: block8.color = rl.SKYBLUE
            }
            append(&g.rooms[7], block8)
        }
    }

    // Rum 7: nio block i en diamant (ruter) runt nyckeln, nu med samma
    // storlek som blocken i övriga rum. Mitten hålls tom så nyckeln i
    // KEY_RECT inte täcks av något block.
    resize(&g.rooms[6], 0)
    diamond_positions := [9]rl.Vector2{
        {355.0, 60.0},                                      // toppen
        {245.0, 110.0}, {465.0, 110.0},                     // 2
        {135.0, 160.0}, {355.0, 160.0}, {575.0, 160.0},     // 3
        {135.0, 270.0}, {355.0, 270.0}, {575.0, 270.0},     // 3 (nyckeln i mitten)
    }
    for i in 0..<len(diamond_positions) {
        block_color := rl.GOLD
        if i % 2 == 1 { block_color = rl.VIOLET }
        append(&g.rooms[6], Block{
            pos    = diamond_positions[i],
            size   = BLOCK_SIZE,
            active = true,
            color  = block_color,
        })
    }

    // Rum 9: kistan omges av en öppen blockram (glapp nedåt mot bollen).
    // Blocken har samma storlek som i övriga rum och inget täcker
    // BOX_RECT eller nyckelhålet.
    resize(&g.rooms[8], 0)
    chest_ring := [9]rl.Vector2{
        {250.0, 50.0},  {355.0, 50.0},  {460.0, 50.0},
        {200.0, 100.0}, {200.0, 150.0}, {200.0, 200.0},
        {510.0, 100.0}, {510.0, 150.0}, {510.0, 200.0},
    }
    for i in 0..<len(chest_ring) {
        block_color := rl.GOLD
        if i % 2 == 1 { block_color = rl.VIOLET }
        append(&g.rooms[8], Block{
            pos    = chest_ring[i],
            size   = BLOCK_SIZE,
            active = true,
            color  = block_color,
        })
    }
}
