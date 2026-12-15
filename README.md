# FPS Recoil Lab

English | [简体中文](docs/zh-CN/README.md)

FPS Recoil Lab is a Call of Duty style recoil and gunplay sandbox built in Godot 4.7.2 with Forward Plus and Jolt Physics. You load directly into a target range, adjust six recoil dimensions, and inspect how each parameter changes bullet impact and weapon movement.

## What you can test

The workbench separates recoil into six multipliers so you can isolate one mechanic at a time:

- **Vertical recoil.** Scales upward camera kick and vertical variance.
- **Horizontal recoil.** Scales horizontal camera kick and directional bias.
- **Recoil gun kick.** Scales pitch and yaw weapon deflection. Gun kick shifts bullet impact while aiming down sights and does not affect hipfire.
- **Firing instability.** Scales random aim drift while firing.
- **Aiming idle sway.** Scales figure-eight breathing sway and high-frequency jitter while aiming. Hold `Left Shift` while aiming to steady the weapon.
- **Visual recoil.** Scales rearward kick and roll animation. Visual recoil has zero effect on bullet impact so you can compare visual motion against true spread.

Each row has **Solo** and **Mute** toggles so you can isolate or disable a single dimension without changing its base value.

You can switch between two weapons, the JAK Headhunter Carbine and the AssaultRifle. Four built-in presets model different Call of Duty recoil profiles. The left panel updates a predicted 2D spray path as you drag any slider. The range tool fires live 3D bursts onto the target board and overlays two runs with height, width, and 90th percentile radius metrics.

The lab supports two random modes. Deterministic seed mode uses seed `1337` and resets burst and sway state so a 30-round burst lands in the same pattern every time. Live random mode draws fresh random values on every shot and fires three consecutive bursts so you can inspect spread variance.

## Quick start

This repository tracks weapon meshes in the `Assets/MW3` submodule. Clone the repository with submodules:

```bash
git clone --recurse-submodules https://github.com/Apophis3158/simple-FPS-recoil-lab.git
```

If you already cloned the repository without submodules, initialize them:

```bash
git submodule update --init --recursive
```

Open the project root in Godot 4.7.2 and run the main scene `addons/JehenoSimpleFPSWeaponSystem/Maps/Scenes/template_map_scene.tscn`.

## Documentation

Read the English documentation in `docs/`, or view the Chinese versions in [`docs/zh-CN/`](docs/zh-CN/README.md):

- [`docs/PRODUCT_SPEC.md`](docs/PRODUCT_SPEC.md) describes the scope and design goals of the lab.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) documents the frame pipeline, recoil simulation, UI modules, and weapon setup.
- [`docs/TUNING_GUIDE.md`](docs/TUNING_GUIDE.md) lists every workbench parameter and explains how to add presets, weapons, or recoil patterns.
- [`docs/RECOIL_LAB_REDESIGN_PLAN.md`](docs/RECOIL_LAB_REDESIGN_PLAN.md) records the six-dimension redesign plan and acceptance criteria.

## License

This project uses the MIT License. See [`LICENSE`](LICENSE) for details.
