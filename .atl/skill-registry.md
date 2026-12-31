# Skill Registry

**Delegator use only.** Any agent that launches sub-agents reads this registry to resolve compact rules, then injects them directly into sub-agent prompts. Sub-agents do NOT read this registry or individual SKILL.md files.

See `_shared/skill-resolver.md` for the full resolution protocol.

**Project**: JuegoDePesca (empty greenfield workspace; Roblox / Luau via Roblox Studio MCP — no code on disk yet)
**Generated**: 2026-12-30
**Skill sources scanned**: `~/.config/opencode/skills`, `~/.agents/skills`, `~/.cursor/skills`, `~/.copilot/skills`, `~/.claude/skills`, `~/.gemini/skills` + Roblox Studio MCP (tool-delivered)

> **Coverage note**: the table below lists EVERY non-SDD skill found (deduped by name, project-level wins, first user-level wins). Compact rule blocks are pre-generated for the **Roblox cluster**, the **engine-neutral game-design skills** a fishing/simulator game is likely to resolve, and the **Gentle AI process skills**. Skills for other engines (Unity, Godot, Unreal, Bevy, Phaser, PixiJS, three.js, Defold, LÖVE, pygame, Ebitengine, web) are listed for lookup only — resolve them by reading their `SKILL.md` when a task actually touches that engine.

## Resolve Order

1. Code-context match (file extensions / paths / instances the sub-agent will touch) AND task-context match (review, PR, testing, docs).
2. Roblox work → always resolve the matching `roblox-*` block(s) below + the relevant `rbx-*` MCP skill (tool-delivered, read at runtime).
3. Never inject Unity/Godot/Unreal blocks into a Roblox task.

## User Skills (full index)

| Skill | Trigger (short) | Path |
|-------|-----------------|------|
| ai-behavior-trees-utility-ai | Engine-neutral behavior tree and utility AI code for NPCs in any language: Blackboard, react... | `C:\Users\luis_\.agents\skills\ai-behavior-trees-utility-ai\SKILL.md` |
| android-cli | Provides instructions for installing and using the `android` CLI | `C:\Users\luis_\.config\opencode\skills\android-cli\SKILL.md` |
| bevy-ecs | Builds and debugs Bevy 0.20 games in Rust: components, Query and Commands systems, schedules... | `C:\Users\luis_\.agents\skills\bevy-ecs\SKILL.md` |
| branch-pr | When creating a pull request, opening a PR, or preparing changes for review | `C:\Users\luis_\.config\opencode\skills\branch-pr\SKILL.md` |
| build-gtk | Builds graph tools with Unity Graph Toolkit (GTK) on 6.6+, state machines on 6.7+, and impor... | `C:\Users\luis_\.config\opencode\skills\build-gtk\SKILL.md` |
| build-live-game | Builds and operates live games with Unity Services | `C:\Users\luis_\.agents\skills\build-live-game\SKILL.md` |
| build-multiplayer-game | Builds Unity online multiplayer, from matchmaking to gameplay sync | `C:\Users\luis_\.config\opencode\skills\build-multiplayer-game\SKILL.md` |
| camera-systems | Builds and tunes game cameras, engine-neutral with Godot and Cinemachine 3 mappings: 2D foll... | `C:\Users\luis_\.agents\skills\camera-systems\SKILL.md` |
| card-game | Designs card games and deckbuilders in any engine: cards as data with one effect interpreter... | `C:\Users\luis_\.agents\skills\card-game\SKILL.md` |
| chained-pr | when a PR would exceed 400 changed lines, when planning chained PRs, stacked PRs, or reviewa... | `C:\Users\luis_\.config\opencode\skills\chained-pr\SKILL.md` |
| cognitive-doc-design | when writing guides, READMEs, RFCs, onboarding docs, architecture docs, or review-facing doc... | `C:\Users\luis_\.config\opencode\skills\cognitive-doc-design\SKILL.md` |
| comment-writer | when drafting or posting feedback, review comments, maintainer replies, Slack messages, or G... | `C:\Users\luis_\.config\opencode\skills\comment-writer\SKILL.md` |
| configure-2d-pixel-perfect | Sets up, diagnoses, and fixes pixel perfect 2D rendering with PixelPerfectCamera in URP or B... | `C:\Users\luis_\.config\opencode\skills\configure-2d-pixel-perfect\SKILL.md` |
| craft-game-floors | Makes a Unity game playable and finished: core loop, art style, lighting, juice, sound, menu... | `C:\Users\luis_\.config\opencode\skills\craft-game-floors\SKILL.md` |
| create-2d-physics | Creates and fixes Unity 2D physics in both systems, 2D Physics Core and the legacy Rigidbody... | `C:\Users\luis_\.config\opencode\skills\create-2d-physics\SKILL.md` |
| create-game-assets | Plans, generates or sources, and validates consistent game art: style guides, sprites, pixel... | `C:\Users\luis_\.agents\skills\create-game-assets\SKILL.md` |
| create-tile-palette-or-rule-tiles | Creates a 2D tile palette from sprites or textures, or makes tiles change based on their nei... | `C:\Users\luis_\.config\opencode\skills\create-tile-palette-or-rule-tiles\SKILL.md` |
| create-ui | Creates, edits, and explains Unity game and editor UI in UI Toolkit, uGUI, or IMGUI, matchin... | `C:\Users\luis_\.config\opencode\skills\create-ui\SKILL.md` |
| create-xr | Sets up a Unity project for XR | `C:\Users\luis_\.config\opencode\skills\create-xr\SKILL.md` |
| defold-core | Builds and debugs Defold 1.14 games in Lua: collections, game objects, input focus, msg.post... | `C:\Users\luis_\.agents\skills\defold-core\SKILL.md` |
| dialogue-systems | Builds engine-neutral branching dialogue with Ink, Yarn Spinner or a small JSON graph runner... | `C:\Users\luis_\.agents\skills\dialogue-systems\SKILL.md` |
| ebitengine-game | Creates, debugs and packages 2D games in Go with Ebitengine v2: a play-and-retry loop, input... | `C:\Users\luis_\.agents\skills\ebitengine-game\SKILL.md` |
| find-skills | Helps users discover and install agent skills when they ask questions like "how do I do X",... | `C:\Users\luis_\.agents\skills\find-skills\SKILL.md` |
| fix-3d-physics-collisions | Diagnoses and fixes 3D PhysX collision, trigger, and raycast problems | `C:\Users\luis_\.config\opencode\skills\fix-3d-physics-collisions\SKILL.md` |
| fps-shooter | Designs first-person shooter combat in any engine: hitscan vs projectiles, time-to-kill, dam... | `C:\Users\luis_\.agents\skills\fps-shooter\SKILL.md` |
| frontend-design | Guidance for distinctive, intentional visual design when building new UI or reshaping an exi... | `C:\Users\luis_\.config\opencode\skills\frontend-design\SKILL.md` |
| game-ai | Designs engine-neutral enemy and NPC AI: picks FSM, behavior tree, utility or GOAP, and buil... | `C:\Users\luis_\.agents\skills\game-ai\SKILL.md` |
| game-docs | Writes and maintains a game's design docs: a one-page GDD with a feature index and short fea... | `C:\Users\luis_\.agents\skills\game-docs\SKILL.md` |
| game-feel | Adds engine-neutral juice to a working mechanic: trauma-based screen shake, hit-stop, eased... | `C:\Users\luis_\.agents\skills\game-feel\SKILL.md` |
| game-jam | Plans and ships a game jam entry against a fixed deadline: reads the jam rules, scopes to th... | `C:\Users\luis_\.agents\skills\game-jam\SKILL.md` |
| game-ui-ux | Engine-neutral design rules for game HUDs and menus: anchors and containers, scaling, safe a... | `C:\Users\luis_\.agents\skills\game-ui-ux\SKILL.md` |
| generate-editor-search-query | Generates Unity Search queries and opens the Search window to find assets or scene objects | `C:\Users\luis_\.config\opencode\skills\generate-editor-search-query\SKILL.md` |
| go-testing | When writing Go tests, using teatest, or adding test coverage | `C:\Users\luis_\.config\opencode\skills\go-testing\SKILL.md` |
| godot-2d-movement | Godot 4.7 CharacterBody2D movement in GDScript: platformer run and jump, top-down 8-directio... | `C:\Users\luis_\.agents\skills\godot-2d-movement\SKILL.md` |
| godot-3d-essentials | Godot 4.7 3D scene setup: Camera3D, lights, WorldEnvironment (sky, ambient, tonemap, fog), S... | `C:\Users\luis_\.agents\skills\godot-3d-essentials\SKILL.md` |
| godot-animation | Godot 4.7 animation APIs: AnimationPlayer, AnimationTree state machines, AnimatedSprite2D an... | `C:\Users\luis_\.agents\skills\godot-animation\SKILL.md` |
| godot-audio | Godot 4.7 audio APIs: AudioStreamPlayer 2D and 3D, the bus layout, AudioServer volume and mu... | `C:\Users\luis_\.agents\skills\godot-audio\SKILL.md` |
| godot-csharp | C# and .NET in Godot 4.7: partial node classes, the PascalCase lifecycle, [Export] and [Sign... | `C:\Users\luis_\.agents\skills\godot-csharp\SKILL.md` |
| godot-export | Exports Godot 4.7 projects: templates, export_presets.cfg for desktop, Web and Android, comm... | `C:\Users\luis_\.agents\skills\godot-export\SKILL.md` |
| godot-gdscript | GDScript 2.0 for Godot 4.7: static typing, @export and @onready, await and coroutines, and p... | `C:\Users\luis_\.agents\skills\godot-gdscript\SKILL.md` |
| godot-gdscript-headless-testing | Runs Godot 4.7 GDScript tests with godot --headless and a SceneTree runner that exits non-ze... | `C:\Users\luis_\.agents\skills\godot-gdscript-headless-testing\SKILL.md` |
| godot-multiplayer | Godot 4.7 high-level multiplayer: ENet host and join, @rpc with rpc_id(), MultiplayerSpawner... | `C:\Users\luis_\.agents\skills\godot-multiplayer\SKILL.md` |
| godot-nodes-scenes | Godot 4.7 scene-tree structure: reusable .tscn scenes, instantiate(), autoloads and a checke... | `C:\Users\luis_\.agents\skills\godot-nodes-scenes\SKILL.md` |
| godot-physics | Godot 4.7 physics API in 2D and 3D: body and Area types, collision_layer and mask bits, Area... | `C:\Users\luis_\.agents\skills\godot-physics\SKILL.md` |
| godot-resources | Godot 4.7 data-driven design with custom Resources: class_name and @export fields, .tres fil... | `C:\Users\luis_\.agents\skills\godot-resources\SKILL.md` |
| godot-shaders | Godot 4.7 Shading Language syntax and pipeline: canvas_item, spatial and particle shaders, b... | `C:\Users\luis_\.agents\skills\godot-shaders\SKILL.md` |
| godot-signals-groups | Godot 4.7 signals and node groups: typed signals, connect() with Callables, one-shot and def... | `C:\Users\luis_\.agents\skills\godot-signals-groups\SKILL.md` |
| godot-tilemap | Godot 4.7 tile maps with TileMapLayer and TileSet: atlas sources, data layers, terrain autot... | `C:\Users\luis_\.agents\skills\godot-tilemap\SKILL.md` |
| godot-ui-control | Godot 4.7 Control-node API for menus and HUDs: anchors, Containers, Theme and StyleBox, focu... | `C:\Users\luis_\.agents\skills\godot-ui-control\SKILL.md` |
| hyperframes | Read first to make, edit, animate or render any video with HyperFrames (HTML rendered to vid... | `C:\Users\luis_\.agents\skills\hyperframes\SKILL.md` |
| hyperframes-cli | HyperFrames CLI - scaffold, check frames, edit timelines, preview, render, share and project... | `C:\Users\luis_\.agents\skills\hyperframes-cli\SKILL.md` |
| hyperframes-registry | About 450 ready-made HyperFrames blocks and components installed as editable source - transi... | `C:\Users\luis_\.agents\skills\hyperframes-registry\SKILL.md` |
| impeccable | Use when the user wants to design, redesign, shape, critique, audit, polish, simplify, harde... | `C:\Users\luis_\.config\opencode\skills\impeccable\SKILL.md` |
| implement-in-app-purchases | Implements, configures, and debugs Unity In-App Purchases, including subscriptions, receipt... | `C:\Users\luis_\.config\opencode\skills\implement-in-app-purchases\SKILL.md` |
| import-and-optimize-cad-models | Imports and optimizes CAD models and point clouds with Asset Transformer Toolkit (Pixyz) | `C:\Users\luis_\.config\opencode\skills\import-and-optimize-cad-models\SKILL.md` |
| initialize-ai-navigation | Sets up and configures Unity AI Navigation, including NavMesh surfaces, agents, obstacles, a... | `C:\Users\luis_\.config\opencode\skills\initialize-ai-navigation\SKILL.md` |
| input-systems | Engine-neutral input architecture with Godot InputMap code: named actions, stick deadzones,... | `C:\Users\luis_\.agents\skills\input-systems\SKILL.md` |
| instrument-game-telemetry | Adds telemetry events to a Unity game with the Insights Events package, covering retention,... | `C:\Users\luis_\.config\opencode\skills\instrument-game-telemetry\SKILL.md` |
| issue-creation | When creating a GitHub issue, reporting a bug, or requesting a feature | `C:\Users\luis_\.config\opencode\skills\issue-creation\SKILL.md` |
| itch-publish | Publishes and updates games on itch.io with the butler CLI: butler push to user/game:channel... | `C:\Users\luis_\.agents\skills\itch-publish\SKILL.md` |
| judgment-day | When user says "judgment day", "judgment-day", "review adversarial", "dual review", "doble r... | `C:\Users\luis_\.config\opencode\skills\judgment-day\SKILL.md` |
| level-design | Engine-neutral level design with Godot checks: player metrics from the real controller, key... | `C:\Users\luis_\.agents\skills\level-design\SKILL.md` |
| levelplay-unity-integration | Integrates LevelPlay mediation into a Unity game and proposes where ads belong | `C:\Users\luis_\.config\opencode\skills\levelplay-unity-integration\SKILL.md` |
| light-scene | Sets up, repairs and restyles the lighting of a Unity scene, from the first lights and bake... | `C:\Users\luis_\.config\opencode\skills\light-scene\SKILL.md` |
| localize-unity-project | Sets up Unity Localization, including locales, String and Asset Tables, and CJK fonts | `C:\Users\luis_\.config\opencode\skills\localize-unity-project\SKILL.md` |
| love2d-core | Builds and debugs LÖVE (Love2D) 11.x games in Lua: main.lua callbacks, conf.lua, fixed steps... | `C:\Users\luis_\.agents\skills\love2d-core\SKILL.md` |
| manage-cloud-build | Sets up Unity Build Automation build targets and diagnoses failed cloud builds | `C:\Users\luis_\.config\opencode\skills\manage-cloud-build\SKILL.md` |
| manage-sprite-atlas | Manages SpriteAtlas assets through a prebuild pipeline, covering master and variant atlases,... | `C:\Users\luis_\.config\opencode\skills\manage-sprite-atlas\SKILL.md` |
| media-use | Get or make any media for a HyperFrames video - music, sound effects, images, icons, logos,... | `C:\Users\luis_\.agents\skills\media-use\SKILL.md` |
| migrate-birp-to-urp | Plans, executes, and troubleshoots migration from the Built-in Render Pipeline to URP | `C:\Users\luis_\.config\opencode\skills\migrate-birp-to-urp\SKILL.md` |
| new-unity-project | Guides creating a new Unity project, from concept, platforms, and monetization to source con... | `C:\Users\luis_\.config\opencode\skills\new-unity-project\SKILL.md` |
| optimize-audio | Optimizes audio memory, CPU cost, and playback quality through import settings and mixer con... | `C:\Users\luis_\.config\opencode\skills\optimize-audio\SKILL.md` |
| optimize-text-mesh-pro | Optimizes TextMeshPro rendering, memory, and font setup, including font asset stacks, fallba... | `C:\Users\luis_\.config\opencode\skills\optimize-text-mesh-pro\SKILL.md` |
| optimize-web | Optimizes Unity WebGL and WebGPU builds for smaller downloads, faster loading, and smoother... | `C:\Users\luis_\.config\opencode\skills\optimize-web\SKILL.md` |
| performance-optimization | Finds and fixes game frame-rate problems by measurement in Godot, Unity, Unreal or Roblox: C... | `C:\Users\luis_\.agents\skills\performance-optimization\SKILL.md` |
| phaser-arcade-physics | Phaser 4 Arcade Physics movement and collision: bodies, velocity, gravity, colliders vs over... | `C:\Users\luis_\.agents\skills\phaser-arcade-physics\SKILL.md` |
| phaser-core | Sets up and debugs Phaser 4 games (and pinned Phaser 3.90): Game config, Scene lifecycle, th... | `C:\Users\luis_\.agents\skills\phaser-core\SKILL.md` |
| physics-tuning | Engine-neutral physics tuning with Godot checks: fixed timestep and interpolation, CCD again... | `C:\Users\luis_\.agents\skills\physics-tuning\SKILL.md` |
| pixijs-rendering | Builds and debugs 2D browser game rendering with PixiJS v8: async init, Assets loading, the... | `C:\Users\luis_\.agents\skills\pixijs-rendering\SKILL.md` |
| platformer | Designs 2D platformers in any engine: jump feel (coyote time, jump buffering, variable heigh... | `C:\Users\luis_\.agents\skills\platformer\SKILL.md` |
| procedural-gen | Engine-neutral procedural generation in Python with Godot and Unity mappings: seeded RNG, du... | `C:\Users\luis_\.agents\skills\procedural-gen\SKILL.md` |
| project-auditor-fixes | Runs a Project Auditor scan on a Unity project and fixes the reported issues in small, revie... | `C:\Users\luis_\.config\opencode\skills\project-auditor-fixes\SKILL.md` |
| prototype-fast | Builds a throwaway playable prototype in about an hour to answer one question, usually "is t... | `C:\Users\luis_\.agents\skills\prototype-fast\SKILL.md` |
| puzzle | Designs grid and logic puzzle games in any engine: match-3 cascades, Sokoban pushing, unique... | `C:\Users\luis_\.agents\skills\puzzle\SKILL.md` |
| pygame-core | Builds and debugs 2D games in Python with pygame-ce (imported as pygame): the event-update-d... | `C:\Users\luis_\.agents\skills\pygame-core\SKILL.md` |
| roblox-characters | Roblox player characters: CharacterAdded lifecycle, Humanoid and HumanoidRootPart, R6, R15 a... | `C:\Users\luis_\.agents\skills\roblox-characters\SKILL.md` |
| roblox-datastores | Roblox DataStoreService persistence: load on join, save on leave and BindToClose, UpdateAsyn... | `C:\Users\luis_\.agents\skills\roblox-datastores\SKILL.md` |
| roblox-luau | Roblox Luau scripting and code structure: services, Instances, Script vs LocalScript vs Modu... | `C:\Users\luis_\.agents\skills\roblox-luau\SKILL.md` |
| roblox-networking | Roblox client-server networking and anti-exploit: RemoteEvent and RemoteFunction contracts,... | `C:\Users\luis_\.agents\skills\roblox-networking\SKILL.md` |
| roblox-physics | Roblox physics and spatial queries: assemblies, constraints, collision groups, Raycast and S... | `C:\Users\luis_\.agents\skills\roblox-physics\SKILL.md` |
| roblox-simulator-economy | Roblox simulator, tycoon and idle-game economies in Luau: upgrade cost curves, income per se... | `C:\Users\luis_\.agents\skills\roblox-simulator-economy\SKILL.md` |
| roblox-studio-workflow | Safely edits an existing Roblox place or Rojo project: finds the source of truth and proves... | `C:\Users\luis_\.agents\skills\roblox-studio-workflow\SKILL.md` |
| roblox-ui | Roblox UI with ScreenGui and PlayerGui: ResetOnSpawn, UDim2 scale and offset, UIListLayout f... | `C:\Users\luis_\.agents\skills\roblox-ui\SKILL.md` |
| roguelike | Designs run-based roguelikes and roguelites in any engine: run structure, permadeath, meta-p... | `C:\Users\luis_\.agents\skills\roguelike\SKILL.md` |
| route-audio-to-mixer-groups | Routes Audio Sources into existing Audio Mixer Groups, classifying each source by what it plays | `C:\Users\luis_\.config\opencode\skills\route-audio-to-mixer-groups\SKILL.md` |
| router | Routes any game-development request to the right skills: detects the engine (Godot, Unity, U... | `C:\Users\luis_\.agents\skills\router\SKILL.md` |
| rpg | Designs RPG progression and combat numbers in any engine: stats with a modifier stack, XP cu... | `C:\Users\luis_\.agents\skills\rpg\SKILL.md` |
| save-systems | Engine-neutral save and load with Godot and Python code: what to serialize, slots and autosa... | `C:\Users\luis_\.agents\skills\save-systems\SKILL.md` |
| setup-vivox-voice-chat | Adds and configures in-game voice and text chat with Unity Vivox | `C:\Users\luis_\.config\opencode\skills\setup-vivox-voice-chat\SKILL.md` |
| shader-graph-create-custom-node | Generates custom Shader Graph nodes from HLSL code by reflection | `C:\Users\luis_\.config\opencode\skills\shader-graph-create-custom-node\SKILL.md` |
| shader-programming | Engine-neutral shader technique in GLSL with HLSL equivalents: how dissolve, outline, fresne... | `C:\Users\luis_\.agents\skills\shader-programming\SKILL.md` |
| skill-creator | When user asks to create a new skill, add agent instructions, or document patterns for AI | `C:\Users\luis_\.config\opencode\skills\skill-creator\SKILL.md` |
| sprite-editor | Edits sprite rectangles, names, borders, pivots, outlines, and slicing in a texture's import... | `C:\Users\luis_\.config\opencode\skills\sprite-editor\SKILL.md` |
| sprite-segment-3x3grid | Segments a Sprite texture into a 3x3 grid and outputs a pattern of cells matching the center... | `C:\Users\luis_\.config\opencode\skills\sprite-segment-3x3grid\SKILL.md` |
| steam-publish | Publishes or updates a game on Steam with Steamworks and SteamPipe: depots, app_build .vdf s... | `C:\Users\luis_\.agents\skills\steam-publish\SKILL.md` |
| survival-crafting | Designs survival-crafting loops in any engine: gathering, recipes and tech trees, carry weig... | `C:\Users\luis_\.agents\skills\survival-crafting\SKILL.md` |
| threejs-gltf-loading | Loads glTF/GLB models into three.js r187 and plays their animations: GLTFLoader, DRACO, Mesh... | `C:\Users\luis_\.agents\skills\threejs-gltf-loading\SKILL.md` |
| threejs-materials-lighting | Lights and shades three.js r187 scenes: standard, physical and unlit materials, lights, shad... | `C:\Users\luis_\.agents\skills\threejs-materials-lighting\SKILL.md` |
| threejs-scene-setup | Sets up and debugs a plain three.js r187 game or 3D scene: import maps, Scene, PerspectiveCa... | `C:\Users\luis_\.agents\skills\threejs-scene-setup\SKILL.md` |
| tower-defense | Designs tower defense games in any engine: lane and maze pathing, wave pacing, targeting pri... | `C:\Users\luis_\.agents\skills\tower-defense\SKILL.md` |
| transform-cli | Drives the Asset Transformer SDK (Pixyz) with Transform CLI, outside the Unity Editor | `C:\Users\luis_\.config\opencode\skills\transform-cli\SKILL.md` |
| unity-animation | Unity 6.3 LTS character animation with the Animator (Mecanim): states and transitions, blend... | `C:\Users\luis_\.agents\skills\unity-animation\SKILL.md` |
| unity-build-pipeline | Builds and ships Unity 6.3 LTS players: Build Profiles, IL2CPP vs Mono, managed stripping wi... | `C:\Users\luis_\.agents\skills\unity-build-pipeline\SKILL.md` |
| unity-build-size | Finds and shrinks what makes a Unity 6.3 LTS build too big: Build Report reading, uncompress... | `C:\Users\luis_\.agents\skills\unity-build-size\SKILL.md` |
| unity-cli | Controls Unity Editors and projects from the command line, including a running Editor | `C:\Users\luis_\.config\opencode\skills\unity-cli\SKILL.md` |
| unity-csharp-scripting | Writes and fixes Unity 6.3 LTS C# gameplay scripts: MonoBehaviour lifecycle, serialization,... | `C:\Users\luis_\.agents\skills\unity-csharp-scripting\SKILL.md` |
| unity-input-system | Wires Unity 6.3 LTS player input with the Input System package: .inputactions assets, action... | `C:\Users\luis_\.agents\skills\unity-input-system\SKILL.md` |
| unity-navmesh | Unity 6.3 LTS pathfinding with the AI Navigation package: NavMeshSurface baking, NavMeshAgen... | `C:\Users\luis_\.agents\skills\unity-navmesh\SKILL.md` |
| unity-package-management | Adds, removes, upgrades, and finds Unity (UPM) packages from outside the Editor | `C:\Users\luis_\.config\opencode\skills\unity-package-management\SKILL.md` |
| unity-physics | Unity 6.3 LTS physics in 3D and 2D: Rigidbody and Rigidbody2D, forces and linearVelocity, th... | `C:\Users\luis_\.agents\skills\unity-physics\SKILL.md` |
| unity-pipeline | Controls a Unity Editor or dev Player through the com.unity.pipeline package to compile, run... | `C:\Users\luis_\.config\opencode\skills\unity-pipeline\SKILL.md` |
| unity-scriptableobjects | Unity 6.3 LTS data and decoupling with ScriptableObjects: CreateAssetMenu config assets, sha... | `C:\Users\luis_\.agents\skills\unity-scriptableobjects\SKILL.md` |
| unity-tilemap-2d | Unity 6.3 LTS 2D tilemaps: the Tile Palette, Tilemap Collider 2D with a Composite Collider,... | `C:\Users\luis_\.agents\skills\unity-tilemap-2d\SKILL.md` |
| unreal-behavior-trees | Unreal Engine 5 (UE 5.8) NPC AI with Behavior Trees, Blackboards, EQS and StateTree: decorat... | `C:\Users\luis_\.agents\skills\unreal-behavior-trees\SKILL.md` |
| unreal-blueprints | Unreal Engine 5 (UE 5.8) Blueprint visual scripting: Blueprint Classes vs the Level Blueprin... | `C:\Users\luis_\.agents\skills\unreal-blueprints\SKILL.md` |
| unreal-cpp-gameplay | Unreal Engine 5 (UE 5.8) C++ gameplay code: UCLASS and UPROPERTY reflection, the Gameplay Fr... | `C:\Users\luis_\.agents\skills\unreal-cpp-gameplay\SKILL.md` |
| unreal-enhanced-input | Unreal Engine 5 (UE 5.8) player input with Enhanced Input: Input Actions (IA_), Mapping Cont... | `C:\Users\luis_\.agents\skills\unreal-enhanced-input\SKILL.md` |
| unreal-niagara | Unreal Engine 5 (UE 5.8) Niagara VFX: systems, emitters, User parameters, spawning from C++... | `C:\Users\luis_\.agents\skills\unreal-niagara\SKILL.md` |
| unreal-packaging | Packages and ships Unreal Engine 5 (UE 5.8) projects: Shipping builds, cooking, pak/IoStore... | `C:\Users\luis_\.agents\skills\unreal-packaging\SKILL.md` |
| urp-postprocessing | Sets up, configures, and debugs URP post-processing with the Volume framework | `C:\Users\luis_\.config\opencode\skills\urp-postprocessing\SKILL.md` |
| validate-urp-render-graph-renderer-feature | Reviews a Unity 6 URP ScriptableRendererFeature that uses the Render Graph API, checking res... | `C:\Users\luis_\.config\opencode\skills\validate-urp-render-graph-renderer-feature\SKILL.md` |
| visual-novel | Builds visual novels and choice-driven stories in Ren'Py or any engine: routes and endings,... | `C:\Users\luis_\.agents\skills\visual-novel\SKILL.md` |
| web-design-guidelines | Review UI code for Web Interface Guidelines compliance | `C:\Users\luis_\.config\opencode\skills\web-design-guidelines\SKILL.md` |
| work-unit-commits | when implementing a change, preparing commits, splitting PRs, or planning chained or stacked... | `C:\Users\luis_\.config\opencode\skills\work-unit-commits\SKILL.md` |

## Roblox Studio MCP Skills (tool-delivered, read at runtime)

Not filesystem files. Resolve with `tools.roblox.get_roblox_skill({ skill_name, studio_id })`; enumerate with `tools.roblox.list_roblox_skills({ studio_id })`. Current catalog (21): `rbx-configs-experimentation`, `rbx-convert-to-streaming`, `rbx-create-skill`, `rbx-debug`, `rbx-device-simulator-lua`, `rbx-docs-search`, `rbx-generate-animation`, `rbx-import-asset`, `rbx-input-action-system`, `rbx-instrument-analytics`, `rbx-luau-heap-profiling`, `rbx-network-simulator`, `rbx-open-cloud-usage`, `rbx-perf-profiling`, `rbx-permissions`, `rbx-plugins`, `rbx-process-receipt-misuse`, `rbx-scene-analysis`, `rbx-server-authority`, `rbx-ugc-validation`, `rbx-unit-test`.

Read the skill before acting; no compact block is pre-baked for fields that change (tool signatures, permissions). High-value blocks already distilled:

### rbx-unit-test
- Only ModuleScripts are unit testable. LocalScripts/ServerScripts are not; extract logic into a ModuleScript first.
- One module in isolation; no real network, DataStore, HttpService, other players, or wall-clock time. Stub them.
- Tests run on the server DataModel during Play against the Edit-mode authored code — start Play, invoke, read `get_console_output`.
- Detect first: grep `JestGlobals` / `TestEZ` / `.spec`; conform to the framework found and its spec root. Never install Wally yourself.
- If a framework is referenced but missing, report and stop. Do not work around it.
- No framework → built-in harness: `ServerStorage/UnitTest/{RunUnitTest, Cases/<Name>_Test}` + disabled `ServerScriptService/UnitTestRunner`.
- Test the CONTRACT, not what the implementation returns. Arrange-Act-Assert, one behaviour per case.

### rbx-docs-search
- Use `tools.roblox.http_get` against Roblox docs indexes instead of guessing engine/cloud APIs.
- Prefer it over training memory for any engine/cloud API signature question. Cite the page used.

### rbx-open-cloud-usage
- `tools.roblox.open_cloud_invoke` authenticates automatically; no API key needed from the user.
- Try the API before telling the user to use the Creator Dashboard. Check `rbx-permissions` on 401/403.

### rbx-permissions
- Resolve required MCP permissions BEFORE the first Open Cloud, upload, DataStore, MemoryStore, or HTTP call.
- Ask only for the specific missing permission. Signatures: "has not been granted", 403, capability error, HTTP allowlist denial, 502 "Access forbidden".

### rbx-debug
- Add breakpoints and inspect threads programmatically rather than reasoning statically about behaviour.

### rbx-perf-profiling
- Profile through LibMP/MicroProfiler; attribute frame-time spikes to a subsystem before proposing optimizations. Measure before and after.

### rbx-scene-analysis
- Use SceneAnalysisService for rendering, memory, instance composition, unparented instances, animation/audio assets. Leaks usually show as unparented instances or unbounded connections.

### rbx-configs-experimentation
- Prefer ConfigService over hard-coded constants for tunable values (prices, drop rates, boss health, difficulty). Live update without server restart.
- Use experiments/feature flags when impact must be measured.

### rbx-instrument-analytics
- Audit first, propose an event plan, then instrument through a centralized analytics module at decision points, not UI glue code.

### rbx-network-simulator
- Drive `settings().Network` via `execute_luau`; measure real ping, action→result response and consistency. Reset network settings after the test.

### rbx-device-simulator-lua
- Switch the Studio Device Simulator via `execute_luau`, verify layout with `screen_capture`. Test each target form factor explicitly.

### rbx-import-asset
- Export glTF/GLB or FBX → upload through Open Cloud → insert → VERIFY geometry, textures, colours, scale, orientation. Imported models arrive at arbitrary scale.

## Compact Rules

Pre-digested rules per skill. Delegators copy matching blocks into sub-agent prompts as `## Project Standards (auto-resolved)`.

### roblox-luau
- Read project setup first: Rojo `*.project.json`, `selene.toml`, `.luaurc`, Wally — never assume layout
- Decide where the code runs (Script / LocalScript / ModuleScript; check `RunContext` on any Script)
- `game:GetService("Name")` at the top of the file, never by indexing `game`
- Create Instances deliberately: set properties, then `Parent` last
- Own every connection: store what `:Connect` returns, disconnect it with the object
- Share code through ModuleScripts (runs once per context: server, each client)
- No legacy `wait()`, `spawn()`, `delay()` — use the `task` library
- `type()` cannot tell Roblox types apart; use `typeof`
- Deferred events change ordering; `nil` on the client right after join is normal (replication/streaming)
- `BindableEvent` is not a security boundary
- Check before reporting: selene / luau-lsp / `rojo build`

### roblox-studio-workflow
- Establish the source of truth FIRST (Studio, Rojo files, Script Sync, package) — do not create a second one
- Inventory before proposing structure: scripts, modules, remotes, tags, folders
- Smallest compatible edit; name the Instances and execution locations you will touch
- Authoritative logic in server containers; persistent state server-side
- Test with the smallest rung of the verification ladder that covers the risk (Play + `execute_luau`, read Output)
- Clean the experiment: temporary parts, test remotes, Command Bar fixtures, debug UI
- Report evidence precisely: changed Instances/files, modes, client counts, cases run

### roblox-datastores
- Find the existing persistence layer first (`DataStoreService`, `GetDataStore`, profile libs); never run two writers on one key
- Key by `UserId` (`"Player_" .. player.UserId`), never by name
- Guard every call with `pcall`; a failed LOAD must not be treated as a new player (would wipe progress)
- Load on `PlayerAdded`, save on `PlayerRemoving` + `game:BindToClose`, plus a periodic save
- Write with `UpdateAsync` + session ownership; `SetAsync` races during teleport/fast rejoin
- `OrderedDataStore` only for numeric rankings
- Only JSON-like values persist; no yields/side effects inside the `UpdateAsync` callback; don't save on every change (throttled → 301-306)
- `GetAsync` caches ~4s (stale reads). Studio reads/writes LIVE data — use a test place

### roblox-networking
- Inventory the existing protocol (every remote and both endpoints) before adding one
- Classify each message: client request, server fact, ephemeral cosmetic
- Send stable IDs and intent — never price, damage or ownership; validate server-side
- Validate in layers: rate budget → type/shape/finiteness → allowlisted value → game state
- Server applies state changes; replicate narrowly (`FireClient` for private facts, broadcast only shared facts)
- Handle requests arriving after death, respawn, streaming changes
- Run the abuse matrix and capture Output from both sides

### roblox-characters
- Read the avatar contract: Avatar Settings (rig type, movement system), `StarterCharacter`, and how the character is spawned
- Player-scope state survives respawn; character-scope state does not
- Bind `CharacterAdded` AND the existing `player.Character`; resolve parts with `WaitForChild` + timeout
- One movement owner per state (Humanoid vs controller) — never both
- Own animation lifecycle through the rig's `Animator`; clean up tracks
- If R6 is supported, don't hardcode R15 limb names — use attachments, tags or a rig helper

### roblox-physics
- Inspect the mechanism in Studio first (assemblies, constraints, network owner)
- Write the policy: collision-group matrix + `CanCollide` / `CanTouch`
- Ray for a line, shapecast for a moving volume, overlap for a region
- Forces act on the whole assembly; `ApplyImpulse` for one-off pushes, `AssemblyLinearVelocity` for instant changes
- Set network ownership deliberately for gameplay-critical loose assemblies
- Bound cost: reuse query params, cap query frequency and result counts

### roblox-ui
- Inventory existing `ScreenGui`s, UI modules, fonts, colours, icons before designing
- `StarterGui` is the authored template, cloned into `PlayerGui` — handle `ResetOnSpawn`
- Readable hierarchy: named, editable Instances + small behaviour modules per screen
- `UDim2` scale for placement, bounded offsets for components; one scaling policy for the whole UI
- Keep interactive UI inside `CoreUISafeInsets` / `ScreenInsets`
- Render from a small view state; `Activated` for buttons; one focused control on open
- `rojo build <project>.project.json -o out.rbxlx` must pass before reporting

### roblox-simulator-economy
- Find where currency / upgrade / rebirth values live before editing
- Put ALL numbers in ONE config table: base income, each upgrade's `baseCost`, `costGrowth`, `incomeGrowth`, rebirth multiplier and growth
- Run the pacing calculator / `lune run scripts/test_economy_math.luau` after any change
- Server owns currency and prices; a remote that accepts an amount or price is the classic exploit
- Pacing targets: early upgrades seconds each; each rebirth only a little longer (x1.2-1.5); offline earns less (efficiency 0.25-0.5, cap 8-12 h)

### game-ui-ux
- Inspect existing UI, theme, fonts and scaling first
- Lay out with anchors + containers; one reference resolution and one scaling policy
- Inset critical UI to the safe area (decorative art may bleed)
- Every screen gamepad-navigable: one control focused on open, neighbours fixed
- Model screens as a stack: push overlays, pop back, only the top screen takes input
- Drive the HUD from events, not polling; seed initial values once
- Verify with a runnable check, then on real screens

### save-systems
- Find the existing save code first and extend it; two systems writing the same data is the top corruption cause
- Save data, not objects: ids, numbers, flags, RNG seed; rebuild nodes/objects on load
- Stamp an integer `version` from the first release; refuse newer, migrate older step by step
- Start with JSON; write atomically (temp file → keep `.bak` → rename into place)
- Autosave throttled at safe boundaries (checkpoint, level change) in its own slot
- On Roblox the platform layer is DataStoreService — resolve `roblox-datastores` alongside this skill

### input-systems
- Inventory existing actions before editing (Roblox: InputContext / InputAction from the Input Action System)
- Name actions by intent, not by key; give each a keyboard and a gamepad binding
- Edge check (pressed this frame/tick) for discrete actions, held check for continuous
- Radial deadzone for analog, plus a separate response curve
- Buffer discrete presses measured in game time
- Rebinding: capture next input, reject or swap conflicts, persist the binding

### game-feel
- Find the discrete event hooks (`hit`, `landed`, `picked_up`, `caught`) and attach juice there
- Assign each event a tier, then fire that tier's bundle from one place
- Start with 2-3 channels per event (sound, particles, shake), play, then add channels
- Ease everything that moves: overshoot (`back`) for pops, ease-out for settling
- Shake the camera offset, never the body; use noise/sines under a decaying trauma value
- Decide what runs during hit-stop; ship accessibility toggles (shake 0-100 %, reduce flashing)

### game-docs
- Look before writing: find existing docs (`GDD.md`, `docs/`, `design/`, `specs/`) and keep their format and folder
- A GDD in any other form is edited in place, smallest edit, in the user's style
- Only start a GDD when one is requested; layout is a one-page GDD + feature index + `features/<slug>/design.md`
- Source facts from the conversation and the repo/git history; never re-ask what is already documented

### procedural-gen
- One seeded RNG created once and passed to every function; no global randomness
- Technique by content: noise for terrain, BSP/rooms for layouts, WFC for tiles, tables for loot
- Generate plain data (grids, lists) separate from rendering
- Validate every result: flood-fill connectivity, spawn safety, path to the goal
- Tune with the seed fixed, then sweep many seeds and report numbers

### rpg
- Read existing stats, item data, enemy tables and content format first
- Confirm pacing targets before numbers: level cap, total hours, kills per minute
- Derive the XP table from expected XP/minute; pick ONE damage family and set hit targets at equal level
- Stats = base + modifier stack; items push modifiers (never mutate base on equip)
- Rarity and affixes tied to item level; keep current HP absolute across buff end / unequip
- Balance script printing one row per level

### performance-optimization
- Turn the complaint into a number: 60 FPS = 16.67 ms, 30 = 33.3 ms, 120 = 8.33 ms
- Uncap before measuring (VSync/frame caps hide headroom); profile a release-like build on target hardware
- Split CPU vs GPU, then fix the single biggest cost — prefer doing less work (cache, partition, pool)
- Re-measure the same scene, same machine, three runs; keep or revert on numbers
- Set per-subsystem budgets and a frame-time check so the fix stays fixed

### prototype-fast
- Write `prototypes/<idea>/BRIEF.md` with ONE question and confirm it
- Default to throwaway: hard-code values, one file, no architecture
- Greybox everything but the verb; debug HUD showing the values being judged
- Play it yourself first, then ask the user to play without explanation
- Call keep / kill / retune against the brief and append it to the brief

### router
- Use to route an ambiguous game-dev request to the right skill; detects engine then task. Not a rule source itself.

### branch-pr
- Every PR MUST link an approved issue; blank PRs are blocked
- Exactly one `type:*` label per PR
- Branch naming: `type/description`; conventional commits only, no AI attribution
- Automated checks must pass before merge is possible

### chained-pr
- MUST split when a PR exceeds 400 changed lines (additions + deletions) unless `size:exception` is approved
- Design each PR for roughly ≤60 minutes of human review
- One deliverable work unit per PR; state start, end, what came before, what comes next
- Include a dependency diagram marking the current PR; stay on one chain strategy for the whole chain

### cognitive-doc-design
- Lead with the answer; context comes after
- Progressive disclosure: happy path first, then details, edge cases, references
- Chunk related information; keep flat lists short
- Use headings, callouts, tables, checklists, templates — recognition over recall
- Design docs to be reviewable: intent verifiable without reconstructing the whole story

### comment-writer
- Start with the actionable point; do not recap the whole diff
- Warm and direct, like a thoughtful teammate. Short: 1-3 paragraphs or a tight list
- Explain the technical reason when asking for a change
- Comment on the highest-value issue, no pile-ons
- Match thread language (Spanish → Rioplatense voseo). No em dashes

### issue-creation
- Blank issues are disabled; MUST use a template
- New issues get `status:needs-review`; a maintainer must add `status:approved` before any PR
- Search for duplicates first; questions go to Discussions, not issues

### judgment-day
- Launch TWO judges in parallel, blind to each other, never sequential
- Inject the same `## Project Standards (auto-resolved)` block into both judges and the fix agent
- Re-judge after fixes; escalate after 2 iterations if still failing
- No registry → warn and proceed with generic review only

### work-unit-commits
- Commit by deliverable work unit, never by file type
- Tests stay in the same commit as the behaviour they verify; docs with the user-visible change
- Each commit must stand alone and be a chained-PR candidate
- Message explains the outcome, not the file list. Conventional commits, no AI attribution

### skill-creator
- Frontmatter `name` + trigger-first `description`; body: Critical Patterns, Code Examples, Commands, Resources
- Actionable rules only; drop motivation and installation prose
- Reference bundled `assets/` and `references/` instead of inlining their content

### go-testing
- Not applicable to this project (Go only). Do not resolve for Luau work.

## Project Conventions

| File | Path | Notes |
|------|------|-------|
| — | — | No `AGENTS.md`, `CLAUDE.md`, `.cursorrules`, `GEMINI.md`, or `copilot-instructions.md` in the project root |
| — | — | No project-level skills directory (`.claude/skills`, `.gemini/skills`, `.agent/skills`, `skills/`) |
| — | — | No `.git`, no `package.json`, no Rojo project file, no source files — the workspace is EMPTY |

Stack conventions for this project are documented in the Engram observation `sdd-init/juegodepesca`.
