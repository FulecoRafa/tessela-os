-- fuleco-shell — window and layer rules

-- Ignore maximize requests globally
hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix XWayland drag issues
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Float common dialogs
hl.window_rule({
    name  = "float-dialogs",
    match = { title = "^(Open|Save|Rename|Confirm|Properties).*" },
    float = true,
    center = true,
})

-- Picture-in-picture
hl.window_rule({
    name  = "pip",
    match = { title = "^Picture.in.Picture$" },
    float     = true,
    pin       = true,
    keep_aspect_ratio = true,
})
