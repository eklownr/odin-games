package main

import rl "vendor:raylib"


// Ljudfilerna bäddas in i binären vid kompilering, så att spelet fungerar
// även när bara själva binären distribueras (t.ex. via GitHub Actions).
BLIP_WAV      := #load("resources/blip.wav")
HOUSE_OGG     := #load("resources/house.ogg")
SUNSHINE_OGG  := #load("resources/sunshine.ogg")
TANGO_OGG     := #load("resources/tango.ogg")

BG_MUSIC_VOLUME :: 0.75 // Bakgrundsmusiken ska inte dränka blockljuden

Music_Track :: enum { HOUSE, SUNSHINE, TANGO }


// -- Bakgrundsmusik (loopas medan spelet körs) --
load_background_music :: proc(data: rawptr, size: int) -> rl.Music {
    music := rl.LoadMusicStreamFromMemory(".ogg", data, i32(size))
    music.looping = true
    rl.SetMusicVolume(music, BG_MUSIC_VOLUME)
    return music
}

music_track_for_room :: proc(room: int) -> Music_Track {
    // sunshine: 1,4,7,10,13,16  tango: 2,5,8,11,14,17  house: 3,6,9,12,15,18
    rem := ((room - 1) % 3 + 3) % 3
    switch rem {
    case 0: return .SUNSHINE
    case 1: return .TANGO
    case:   return .HOUSE
    }
}

music_for_track :: proc(g: ^Game, track: Music_Track) -> rl.Music {
    switch track {
    case .SUNSHINE: return g.bg_music_sunshine
    case .TANGO:    return g.bg_music_tango
    case .HOUSE:    return g.bg_music_house
    }
    return g.bg_music_house
}

current_background_music :: proc(g: ^Game) -> rl.Music {
    return music_for_track(g, g.bg_track)
}

sync_background_music_for_room :: proc(g: ^Game, room: int) {
    track := music_track_for_room(room)
    if track == g.bg_track { return }
    rl.StopMusicStream(current_background_music(g))
    g.bg_track = track
    rl.PlayMusicStream(current_background_music(g))
}

load_blip :: proc(pitch: f32) -> rl.Sound {
    wave := rl.LoadWaveFromMemory(".wav", raw_data(BLIP_WAV), i32(len(BLIP_WAV)))
    defer rl.UnloadWave(wave) // LoadSoundFromWave kopierar datan till sin egen buffer

    sound := rl.LoadSoundFromWave(wave)
    rl.SetSoundPitch(sound, pitch)
    return sound
}


// -- Skapa en pool av ljud-alias (delar PCM, men egen buffer) --
init_blip_pool :: proc(g: ^Game) {
    pitches := [BLIP_POOL_COUNT]f32{0.9, 1.2, 1.5, 1.9, 2.4}
    for i in 0..<BLIP_POOL_COUNT {
        g.blip_pool[i] = rl.LoadSoundAlias(g.blip_low)
        rl.SetSoundPitch(g.blip_pool[i], pitches[i])
    }
    g.last_blip_time = -BLIP_COOLDOWN
}


// -- Städa upp aliaserna (innan original-ljudet unloadas) --
unload_blip_pool :: proc(g: ^Game) {
    for i in 0..<BLIP_POOL_COUNT {
        rl.UnloadSoundAlias(g.blip_pool[i])
    }
}


// -- play random blip sound --
random_blip :: proc(g: ^Game) {
    // Hoppa över om ett block träffades alldeles nyss (undvik klick/brus)
    now := rl.GetTime()
    if now - g.last_blip_time < BLIP_COOLDOWN { return }
    g.last_blip_time = now

    // Välj en ledig alias slumpmässigt så överlappande ljud inte kapas
    start := int(rl.GetRandomValue(0, BLIP_POOL_COUNT - 1))
    index := start
    for i in 0..<BLIP_POOL_COUNT {
        candidate := (start + i) % BLIP_POOL_COUNT
        if !rl.IsSoundPlaying(g.blip_pool[candidate]) {
            index = candidate
            break
        }
    }

    rl.PlaySound(g.blip_pool[index])
}
