# FPS Recoil Lab

English | [简体中文](docs/zh-CN/README.md)

<!-- Screenshot placeholder: replace with a screenshot or GIF once the bilingual UI is ready -->

FPS Recoil Lab is a small Godot 4 shooting range for feeling how modern FPS recoil mechanics behave. It is built on top of `JehenoSimpleFPSWeaponSystem` and separates camera recoil, gun kick, firing instability, idle sway, and visual-only recoil so you can turn each one up, down, or off while shooting.

You can switch between four presets, see how aim-down-sights gun kick moves real bullet impact while visual recoil does not, and compare bursts side by side in either repeatable seeded mode or live random mode.

## Quick start

1. Install [Godot 4](https://godotengine.org/download).
2. Clone the repository with its weapon model submodule. Avoid Download ZIP on GitHub because it skips the submodule:

```bash
git clone --recurse-submodules https://github.com/Apophis3158/simple-FPS-recoil-lab.git
```

3. Open the project folder in Godot 4 and press `F5` to run.

## Developer docs

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) covers the frame pipeline, recoil physics, UI modules, and weapon setup.
- [`docs/TUNING_GUIDE.md`](docs/TUNING_GUIDE.md) documents the tuning parameters, troubleshooting, and how to add weapons, presets, or recoil patterns.

## License

MIT License. See [`LICENSE`](LICENSE).
