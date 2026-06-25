# GodotSteam goes here

This folder is intentionally empty except for this file. Download the
GodotSteam **GDExtension** build (not the Asset Library version, which tends
to lag behind) that matches your installed Godot 4.x version from:

https://godotsteam.com/howto/gdextension/

Extract it so the contents land directly in this folder
(`addons/godotsteam/`), alongside this README. When set up correctly you'll
have something like:

```
addons/godotsteam/
  godotsteam.gdextension
  win64/   (or linux64/, macos/, etc. -- platform binaries)
  README.md   <- this file
```

Once the files are in place, Godot will expose a global `Steam` singleton
automatically (GDExtension resources self-register — no manual "enable
plugin" step is normally required, but check GodotSteam's own install page
above if `Steam` doesn't resolve after a restart, since this can shift
between versions).

The autoload scripts in `/autoload` (especially `network_manager.gd`) call
into this `Steam` singleton directly — they will throw errors until this
folder actually contains the GodotSteam files.
