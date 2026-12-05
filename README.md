# Backrooms (mobile)

A Godot 4.3 backrooms game scaffold for Android (and desktop for testing).

## What's included

- Login / sign-up (local accounts), main menu with a **level picker**
- First-person player with:
  - Touch controls: left half of screen = move, right half = look
  - Desktop controls: WASD / arrow keys + mouse, **Esc** = pause, hold **V** = talk
- All 20 canonical Backrooms levels (0-19) in `data/levels.json`, each with a
  theme (wall/floor/fog colors, fog density, light, size)
- Theme-driven procedural level generator (with perimeter walls)
- LAN multiplayer: host gets a 4-digit PIN, friends join with PIN + host IP
- Adaptive monster (host-simulated, synced to all players), proximity voice chat,
  placeholder hazmat figure, nametags
- `build.bat` / `package.bat` / `push-to-github.bat` / `.gitlab-ci.yml`

## Open the project

1. Install [Godot 4.3](https://godotengine.org/download) (standard, not .NET).
2. Open Godot, click **Import**, select `project.godot`.
3. Press **F5**. Autoloads (`LevelData`, `Account`, `Net`, `VoiceChat`,
   `AudioManager`) and the input map are already configured in `project.godot`.

## Multiplayer (PIN, LAN/WiFi)

1. Host: **Multiplayer > HOST**. The lobby shows the 4-digit PIN and the host's
   LAN IP address.
2. Friends (same WiFi): enter the PIN **and the host's IP**, press JOIN.
3. Only the host sees an enabled **START GAME**; it loads the match for everyone
   on the level chosen in the host's main menu. Late joiners are refused once the
   match starts.

The PIN maps to UDP port `24000 + (PIN mod 1000)`; allow it through the host's
firewall. This is LAN only (no internet relay / NAT traversal).

In a match, the host simulates the monster and everyone else follows the
positions it broadcasts, so all players see and fight the same monster.

## Android build

1. In Godot: **Editor > Manage Export Templates > Download and Install**.
2. **Project > Export > Add > Android**, keep the preset name `Android`.
   In the preset's **Permissions** enable **Internet** and **Record Audio**
   (needed for multiplayer and voice chat). `export_presets.cfg` is git-ignored
   because it can contain signing details, so each developer creates it locally.
3. Run `build.bat`; the APK lands in `build/backrooms.apk`.

## Get a downloadable source zip

- **Locally:** run `package.bat` -> `build/backrooms-src.zip`.
- **As a GitLab Release:** push a tag, e.g. `git tag v0.1.0 && git push origin v0.1.0`.
  CI builds the zip and publishes it under **Deploy > Releases**.

## Audio

No audio is bundled. Add CC0 / licensed files named `ambient_hum.ogg` and
`footstep.ogg` to `audio/` (see `audio/README.md`); `AudioManager` picks them up.

## Accounts

`Account` is a LOCAL account system (`user://accounts.cfg`) for a name and saved
progress (selected level, death count). Passwords are salted and hashed (iterated
SHA-256), but this is not an online auth server.

## Pause behaviour

- **Solo:** pausing freezes the game.
- **Multiplayer:** the match keeps running; your own input is suspended while the
  overlay is open.

## Known limits / roadmap

- Not yet tested on a physical Android device (touch + UI overlap, mic permission
  prompt, performance on low-end GPUs: the project uses the Mobile renderer,
  which needs Vulkan; switch to `gl_compatibility` for older phones).
- Monster has no pathfinding (it slides along walls); add a NavigationRegion for
  smarter chasing.
- [ ] Real rigged hazmat model + skeletal animations
- [ ] Sourced ambient audio

## Fix log (this revision)

- `project.godot`: registered all autoloads, added the WASD/arrow/`talk` input
  map (it was empty, so keyboard movement did nothing), enabled mic input, fixed
  the feature tags.
- Multiplayer: clients now actually start the match (host RPC); player nodes are
  named by peer id so position-sync RPCs resolve; spawn position set before
  entering the tree (remote players no longer glide to the origin); sync only
  accepted from the owning peer; host-only monster simulation + replication;
  departing players are removed; server disconnect returns to the menu; lobby
  shows the host IP and requires a valid IP (broadcast address never worked).
- `MonsterAI`: line-of-sight raycast excluded a node instead of an RID (runtime
  error); `look_at` guarded against zero vectors; now has a collision shape and
  visible body.
- `LevelGenerator`: pillars could spawn on top of the player spawn on some grid
  sizes; added perimeter walls (players could walk off the map); shared meshes.
- `HazmatFigure`: limbs given real names so animation paths resolve, visor now
  faces the walking direction; local player no longer sees their own body.
- `VoiceChat`: 16-bit packets (half the bandwidth), mix-rate-correct generators,
  Android mic permission request, lure now plays on every peer from a 2-second
  voice history (a single 20 ms chunk was inaudible).
- UI: Esc pause + mouse release (menus were unclickable on desktop after play),
  HUD buttons anchored to screen corners, level picker, Enter submits login.
- `Account`: usernames restricted to safe characters, cryptographic salt.
- `.gitlab-ci.yml`: release asset link pointed at the wrong job.
