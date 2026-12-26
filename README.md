# EGYSMASH — Official Godot 4.8 + JoltPhysics Mobile Game

Native 3D Egyptian Fantasy Physics Destruction & Kingdom mobile game targeting **Android (Google Play)**, **iOS (App Store)**, and **Huawei AppGallery (HMS)**.

## Tech Stack
- **Engine:** Godot 4.8-stable (`Mobile` Vulkan/GLES3 renderer + `ETC2/ASTC` mobile VRAM compression)
- **Physics:** Built-in **Jolt Physics 3D** (`physics/3d/physics_engine="Jolt Physics"`, native swept CCD `continuous_cd = true`)
- **Audio & VFX:** Procedural 16-bit PCM `AudioStreamWAV` SFX synthesizer (`AudioSfx`, 9 polyphonic clips, zero missing assets) + mobile-capped `VfxSpawner` (glass shards, wood splinters, TNT explosions, victory confetti)
- **Typography & Localization:** Official **Cairo** variable font (`assets/fonts/Cairo.ttf`) with full Arabic RTL (`ar`) and English LTR (`en`) support
- **3D Assets:** 42+ Blender 4.0.2 GLB models (`assets/arcade/` + `assets/kingdom/`) and 3D UI icons (`assets/icons/`)

## Completed Milestones
- [x] **Phase 0 — Foundation:** Godot 4.8 + JoltPhysics project setup, 9:16 mobile portrait config, Cairo font, AR/EN localization, persistent `GameState`, Blender/icon asset import.
- [x] **Phase 1 — Smash Arena (Core Gameplay):** Continuous free-fire Royal Cannon, ballistic solver + 16-dot trajectory preview, native Jolt CCD anti-tunneling, authoritative `TargetRegistry`, occluded TNT blasts, moving shields/rafts, 24 handcrafted balanced levels + procedural `Lv 25+`.
- [x] **Phase 2 — Kingdom World 3D:** 19 Blender Kingdom GLBs, Pharaoh Lion third-person controller + virtual joystick, 12 stylized citizens over `NavigationRegion3D`, 3-mode camera (`explore` / `inspect` / `build`), free building & 45° rotation, Day/Sunset/Night lighting, and persistent layout.
- [x] **Phase 3 — Unified 5-Tab App Shell, Progression, Audio & VFX:** Official approved logo + 5 bottom-nav tabs (`المكافآت / البطولات / الرئيسية / مملكتي / مجموعتي`), Ruby Hearts + timer + Gold refill, Cannon Workshop (`power`/`sight`/`charge` real gameplay stats), 6 distinct-physics collectible Balls, 4 Pharaoh Lion skins, Daily/Weekly Missions, Golden Streak Wheel, Season 1 (Eye of Horus), procedural Audio SFX, and 3D VFX.
- [x] **Phase 4 — Store Exports & CI:** `export_presets.cfg` for **Android (Google Play)**, **Huawei AppGallery (HMS)**, and **iOS (App Store)**, verified signed debug APKs (`arm64-v8a` + `armeabi-v7a`), `StoreBridge` billing/ads interface (safely disabled until real store keys/SDKs), GitHub Actions CI + Mobile Builds workflow, and [docs/STORE_RELEASE_GUIDE.md](docs/STORE_RELEASE_GUIDE.md).

## Running All 56 Automated Godot 4.8 Tests
```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/test_jolt_arena.gd
godot --headless --path . --script res://tests/test_kingdom.gd
godot --headless --path . --script res://tests/test_audio_vfx.gd
godot --headless --path . --script res://tests/test_meta_ui.gd
```
