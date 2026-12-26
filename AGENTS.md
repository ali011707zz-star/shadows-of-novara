# AGENTS.md — Shadows of Novara (Godot 4.7.2 Android 3D Open World)

## Mandatory Reading Before Any Edit
Always read `src/core/API_CONTRACTS.md` and keep changes scoped to the requested milestone/task. Never re-architect decisions locked here without explicit approval.

## Hard Technical Constraints (DO NOT VIOLATE)
1. **Engine & Physics:** Godot `4.7.2-stable`, GDScript only (no C#), built-in `Jolt Physics` (`physics/3d/physics_engine="Jolt Physics"`). Do NOT install external `godot-jolt` addon.
2. **Renderer:** `Mobile` (Vulkan) with `rendering/rendering_device/fallback_to_opengl3=true`. NEVER enable `Forward+`, `VoxelGI`, `SDFGI`, `SSIL`, or `Volumetric Fog`.
3. **Textures & Compression:** Keep `rendering/textures/vram_compression/import_etc2_astc=true`. Use ETC2/ASTC compressed textures; avoid DDS or uncompressed 3D textures.
4. **Vehicles:** Use `RigidBody3D + 4x RayCast3D` at 60Hz (`physics/common/physics_ticks_per_second=60`, `max_physics_steps_per_frame=4`). NEVER use `VehicleBody3D` or raise physics ticks above 60Hz.
5. **World Streaming & Mali Safety:** When chunk streaming is added, always use `ResourceLoader.load_threaded_request()` and stagger instantiation/deletion (`<= 50 nodes/frame`) to prevent Mali Vulkan `SIGSEGV` crashes (`GH-119626`).
6. **Touch Controls:** Use Godot 4.7's built-in `VirtualJoystick` node. Do NOT install `MarcoFazioRandom/Virtual-Joystick-Godot` (it clashes with the built-in class name).
7. **Arabic & Localization:** Keep `TextServerAdvanced` (ICU/HarfBuzz) enabled for Arabic shaping/BiDi on Android. When adding story/dialogue UI, bundle an OFL Arabic font (e.g. `Cairo` / `IBM Plex Sans Arabic`), set RTL `layout_direction`, and move user-facing text into `TranslationServer` CSV files.
8. **Code Style:** Strict static typing on all variables/functions. Max ~300 lines per `.gd` file. Communicate across systems via `EventBus` typed signals (`Call Down, Signal Up`).
9. **Asset Licensing:** ONLY add assets under `CC0 1.0` or `MIT` (or `CC-BY` logged in `ATTRIBUTION.md`). NEVER add `CC-BY-NC` or `Sketchfab Standard` assets.

## Verification Protocol
- Run Godot headless syntax/import check and smoke test after every change:
  - `godot --headless --path . --import`
  - `godot --headless --path . --script src/tests/smoke_test.gd`
- Update `src/core/API_CONTRACTS.md` whenever `EventBus` signals change.
- Use `.gitkeep` (not `.gdkeep`) if empty directories need to be tracked.
