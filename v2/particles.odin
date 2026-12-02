package main

import rl "vendor:raylib"
import "core:math"

particle_color :: proc(accent: rl.Color) -> rl.Color {
    // Blanda in objektets färg som accent, men håll paletten ljus (vit/ljusgul)
    pick := rl.GetRandomValue(0, 2)
    base := PARTICLE_COLOR_WHITE
    if pick == 1 {
        base = PARTICLE_COLOR_GOLD
    }

    if pick == 2 {
        // Ljus accent baserad på objektets färg
        c := rl.ColorLerp(accent, rl.WHITE, 0.35)
        c.a = 255
        return c
    }
    return base
}

spawn_particle_burst :: proc(g: ^Game, r: rl.Rectangle, accent: rl.Color, count: int, min_life, max_life, gravity: f32) {
    for _ in 0..<count {
        x := r.x + f32(rl.GetRandomValue(0, 1000)) / 1000.0 * r.width
        y := r.y + f32(rl.GetRandomValue(0, 1000)) / 1000.0 * r.height

        angle := f32(rl.GetRandomValue(0, 6283)) / 1000.0 // 0..~2pi
        speed := PARTICLE_MIN_SPEED + f32(rl.GetRandomValue(0, 1000)) / 1000.0 * (PARTICLE_MAX_SPEED - PARTICLE_MIN_SPEED)
        // Ge lite extra uppåtriktad fart så det känns som en explosion
        vx := math.cos(angle) * speed
        vy := math.sin(angle) * speed - f32(rl.GetRandomValue(20, 120))

        size := PARTICLE_MIN_SIZE + f32(rl.GetRandomValue(0, 1000)) / 1000.0 * (PARTICLE_MAX_SIZE - PARTICLE_MIN_SIZE)
        life := min_life + f32(rl.GetRandomValue(0, 1000)) / 1000.0 * (max_life - min_life)

        append(&g.particles, Particle{
            pos      = {x, y},
            vel      = {vx, vy},
            size     = size,
            life     = life,
            max_life = life,
            color    = particle_color(accent),
            gravity  = gravity,
        })
    }
}

spawn_particles_rect :: proc(g: ^Game, r: rl.Rectangle, accent: rl.Color) {
    count := int(rl.GetRandomValue(i32(PARTICLE_MIN_COUNT), i32(PARTICLE_MAX_COUNT)))
    spawn_particle_burst(g, r, accent, count, PARTICLE_MIN_LIFE, PARTICLE_MAX_LIFE, PARTICLE_GRAVITY)
}

// Segereffekten i rum 18: stor spridning runt monstret och lång livstid.
spawn_victory_particles :: proc(g: ^Game, r: rl.Rectangle, accent: rl.Color, count: int) {
    wide := rl.Rectangle{
        x      = r.x - VICTORY_BURST_SPREAD_X,
        y      = r.y - VICTORY_BURST_SPREAD_Y,
        width  = r.width + 2.0 * VICTORY_BURST_SPREAD_X,
        height = r.height + 2.0 * VICTORY_BURST_SPREAD_Y,
    }
    spawn_particle_burst(g, wide, accent, count, VICTORY_PARTICLE_LIFE, VICTORY_PARTICLE_LIFE, VICTORY_PARTICLE_GRAVITY)
}

update_particles :: proc(g: ^Game, dt: f32) {
    if len(g.particles) == 0 { return }

    alive: [dynamic]Particle
    defer delete(alive)
    reserve(&alive, len(g.particles))

    for p in g.particles {
        np := p
        np.life -= dt
        if np.life <= 0 { continue }

        np.vel.y += np.gravity * dt
        drag := math.max(f32(0.0), 1.0 - PARTICLE_DRAG * dt)
        np.vel.x *= drag
        np.vel.y *= drag
        np.pos.x += np.vel.x * dt
        np.pos.y += np.vel.y * dt

        append(&alive, np)
    }

    clear(&g.particles)
    for p in alive {
        append(&g.particles, p)
    }
}

clear_particles :: proc(g: ^Game) {
    clear(&g.particles)
}
