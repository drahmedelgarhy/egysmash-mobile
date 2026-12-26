# EGYSMASH — Official Godot 4.8 + JoltPhysics Mobile Game

Native 3D Egyptian Fantasy Physics Destruction & Kingdom mobile game targeting **Android (Google Play)**, **iOS (App Store)**, and **Huawei AppGallery**.

## Tech Stack
- **Engine:** Godot 4.8-stable (`Mobile` renderer + `ETC2/ASTC` mobile VRAM compression)
- **Physics:** Built-in **Jolt Physics 3D** (`physics/3d/physics_engine="Jolt Physics"`, native swept CCD `continuous_cd = true` on projectiles)
- **Typography & Localization:** Official **Cairo** variable font (`assets/fonts/Cairo.ttf`) with full Arabic RTL (`ar`) and English LTR (`en`) support
- **3D Assets:** Blender 4.0.2 GLB kits (`assets/arcade/` + `assets/kingdom/`) and 3D UI icons (`assets/icons/`)

## Development Roadmap
- [x] **Phase 0 — Foundation:** Godot 4.8 + JoltPhysics project setup, 9:16 mobile portrait config, Cairo font, AR/EN localization, persistent `GameState`, Blender/icon asset import.
- [x] **Phase 1 — Smash Arena (Core Gameplay):** Continuous free-fire cannon (`arcade_cannon.glb`), ballistic solver + 16-dot trajectory preview, native Jolt CCD anti-tunneling, authoritative `TargetRegistry`, occluded TNT blasts, moving shields/rafts, 24 handcrafted balanced levels + deterministic procedural generator (`Lv 25+`), and 16 automated headless JoltPhysics tests.
- [ ] **Phase 2 — Kingdom World 3D:** Pharaoh Lion third-person controller, 3-mode camera (`explore` / `inspect` / `build`), free building & rotation, `NavigationServer3D` (Recast) citizens.
- [ ] **Phase 3 — Meta, Store & Live Systems:** 5-tab Home shell, Hearts/Gold/Gems economy, Cannon & Ball upgrades, Daily/Weekly Missions, Season Pass.
- [ ] **Phase 4 — Store Exports:** Android (`APK/AAB` Google Play), Huawei AppGallery (`HMS`), iOS (`Xcode / macOS CI`).

## Running Automated JoltPhysics Tests
```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/test_jolt_arena.gd
```
