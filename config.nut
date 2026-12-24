// EVEngine project configuration.
// The game simulates at the FC-style logical resolution and renders at 3x.
config <- {
    width = 768
    height = 720
    title = "Super Mario Bros. - EVEngine"
    startLevel = 1
    startArea = "intro"
    bootToTitle = true
    audioBackend = "apu"
    debug = false
    hotReload = true
    startupSelfTests = true
    capturePreview = false
    previewCameraX = 0.0
    previewScenario = "main"
    modules = ["gfx", "keyboard"]
}
