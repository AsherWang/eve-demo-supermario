function loadAudio() {
    if (nativeAudio != null) {
        nativeAudio.stopAll();
        nativeAudio.close();
    }
    local root = eve.Filesystem().getSource();
    local plugins = eve.Plugins();
    if (!plugins.load(root + "/native/bin/mario_audio.dll"))
        throw "Native audio plugin failed to load. Run tools/build_native_audio.ps1.";
    nativeAudio = eve.NativeAudio();
    local names = [
        "jump", "jump_big", "vine", "coin", "bump", "break", "powerup", "powerup_reveal",
        "oneup", "stomp", "kick", "fireball", "pipe", "death", "flag",
        "course_clear", "game_over", "blast", "overworld", "star", "underground",
        "hurry", "overworld_fast", "underground_fast", "star_fast", "timer_tick",
        "castle_theme", "castle_fast", "castle_clear", "bowser_fire", "bowser_fall",
        "water", "water_fast", "victory", "pause"
    ];
    foreach (name in names)
        nativeAudio.loadClip(name, root + "/assets/audio/" + name + ".wav");
    // Optional diagnostic input uses the identical runtime mixer/device path.
    if ("audioReferenceClip" in config)
        nativeAudio.loadClip("overworld", config.audioReferenceClip);
    local desiredBackend = ("audioBackend" in config) ? config.audioBackend : "apu";
    if ("audioReferenceClip" in config) {
        desiredBackend = "wav";
    } else if ("audioCaptureSeconds" in config && config.audioCaptureSeconds > 0 &&
               !("audioForceApuCapture" in config && config.audioForceApuCapture)) {
        desiredBackend = "wav";
    }
    nativeAudio.setBackend(desiredBackend);
    nativeAudioCaptureTime = 0.0;
    hurryMusicTime = 0.0;
    if ("audioCaptureSeconds" in config && config.audioCaptureSeconds > 0)
        nativeAudio.beginCapture(config.audioCaptureSeconds);
    nativeAudio.open();
    nativeAudio.playMusic("overworld");
    musicState = "ground";
    print("NATIVE_AUDIO " + nativeAudio.status() + "\n");
}

function toggleAudioBackend() {
    if (nativeAudio == null) return null;
    local nextBackend = nativeAudio.backend() == "apu" ? "wav" : "apu";
    nativeAudio.setBackend(nextBackend);
    local audioOpen = true;
    try {
        nativeAudio.verify();
    } catch (error) {
        audioOpen = false;
    }
    if (audioOpen && game != null && musicState != "stopped" && musicState != null) {
        local useStar = ("player" in game) && game.player != null &&
                        ("starMusicActive" in game.player) && game.player.starMusicActive;
        resumeMusic(useStar);
        if ("paused" in game && game.paused) {
            nativeAudio.setMusicPaused(true);
        }
    }
    print("NATIVE_AUDIO_SWITCH " + nativeAudio.status() + "\n");
    return nextBackend;
}

function emitSound(g, name, variant = null) {
    local clip = name;
    if (name == "jump" && g.player.big) clip = "jump_big";
    if (name == "powerup" && variant == "reveal") clip = "powerup_reveal";
    g.soundEvents.append(clip);
    // Keep semantic replay events stable; the audio variant only selects PCM.
    if(name == "castle_clear") parityRecordEvent(g, "music", "end_castle");
    else if(name == "victory") parityRecordEvent(g, "music", "victory");
    else parityRecordEvent(g, "audio", name == "bowser_fire" ? "bowser_flame" : name);
}

function playSound(name) {
    if (nativeAudio == null) return;
    if (name == "death" || name == "course_clear" || name == "game_over" || name == "castle_clear" || name == "victory")
        nativeAudio.playMusic(name);
    else
        nativeAudio.playEffect(name);
}

function stopMusic() {
    hurryMusicTime = 0.0;
    if (nativeAudio == null) return;
    nativeAudio.stopMusic();
    musicState = "stopped";
}

function areaMusicName(g, useStarMusic=false) {
    local name=useStarMusic?"star":
        (g!=null && g.area=="castle"?"castle_theme":
        (g!=null && g.area=="underground"?"underground":
        (g!=null && g.area=="water"?"water":
        (g!=null && g.area=="sky"?"star":"overworld"))));
    if(g!=null && g.hurryActive)
        name=name=="castle_theme"?"castle_fast":name+"_fast";
    return name;
}

function resumeMusic(useStarMusic = false) {
    hurryMusicTime = 0.0;
    if (nativeAudio == null) return;
    nativeAudio.playMusic(areaMusicName(game,useStarMusic));
    musicState = useStarMusic ? "star" : "ground";
}

function startStarMusic() {
    resumeMusic(true);
}

function updateMusic(dt = 0.0) {
    if (nativeAudio == null) return;
    nativeAudio.verify();
    local musicPaused = game != null && ("paused" in game) && game.paused;
    if (hurryMusicTime > 0.0 && !musicPaused) {
        hurryMusicTime -= dt;
        if (hurryMusicTime <= 0.0) resumeMusic(game.player.starMusicActive);
    }
    if ("audioCaptureSeconds" in config && config.audioCaptureSeconds > 0 &&
        nativeAudioCaptureTime >= 0.0) {
        nativeAudioCaptureTime += dt;
        if (nativeAudioCaptureTime >= config.audioCaptureSeconds + 0.2) {
            nativeAudio.finishCapture(config.audioCapturePath);
            print("NATIVE_AUDIO_CAPTURE " + nativeAudio.status() + "\n");
            nativeAudioCaptureTime = -1.0;
        }
    }
}

function flushSoundEvents(g) {
    local isApu = nativeAudio != null && nativeAudio.backend() == "apu";
    foreach (name in g.soundEvents) {
        if (name == "hurry") {
            if (nativeAudio != null) nativeAudio.playMusic("hurry");
            hurryMusicTime = HURRY_WARNING_FRAMES / NES_FRAME_RATE;
            musicState = "hurry";
            continue;
        }
        if (name == "silence_music") { stopMusic(); continue; }
        if (name == "pause_music") { if (nativeAudio != null) nativeAudio.setMusicPaused(true); continue; }
        if (name == "unpause_music") { if (nativeAudio != null) nativeAudio.setMusicPaused(false); continue; }
        if (name == "pause" && isApu) { continue; }
        if (name == "resume_music") { resumeMusic(g.player.starMusicActive); continue; }
        if (name == "star_music") { startStarMusic(); continue; }
        if (!isApu && (name == "death" || name == "flag" || name == "course_clear" || name == "castle_clear" ||
            name == "victory" || name == "game_over" || name == "pipe")) stopMusic();
        playSound(name);
    }
    g.soundEvents.clear();
}
