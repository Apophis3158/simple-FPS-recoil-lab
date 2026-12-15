# Product specification

English | [简体中文](zh-CN/PRODUCT_SPEC.md)

This document defines the scope, core workflow, recoil dimensions, and non-goals of FPS Recoil Lab. Contributors and coding agents should check every change against these rules so the project stays focused on recoil experiments rather than drifting into a full game or a cluttered debug tool.

## 1. Product summary

FPS Recoil Lab (`fps-demo-v-0.1`) is a Call of Duty and sym.gg style recoil and gunplay sandbox built in Godot 4.7.2.

It is not an unfinished FPS game. It is an interactive workbench for isolating recoil mechanics, verifying true point-of-aim ballistics, and comparing parameter changes. On the first tab, you scale six Call of Duty recoil dimensions around a 100% baseline. On secondary tabs, you tune base weapon parameters and immediately measure the result on a 3D target board and a 2D metric canvas.

## 2. Core lab loop

Every scene, UI module, weapon, and script supports four steps:

1. **Tune and isolate.** The first tab shows six outer multipliers scaled from 0% to 250% around a 100% baseline, with the effective physical value displayed next to each slider. Each dimension has **Solo** and **Mute** toggles on the outer multiplier layer, and every slider supports one-click reset via its reset button or right-click. Base recoil values, burst-phase physics, optic settings, and range controls live in separate tabs.
2. **Feel true point of aim.** While aiming down sights, viewkick, recoil gun kick pitch and yaw, firing aim stability, aiming idle sway, and gunbob all shift the actual bullet trajectory. Visual recoil, covering Z kickback, roll, and screen shake, stays strictly isolated as a zero-ballistics control group.
3. **Preview and compare.** Dragging a slider refreshes a 2D metric trajectory preview at 30 Hz. One button triggers `LiveRecoilTester` to fire a real 3D burst and overlay the previous run against the current run with height, width, 90th percentile radius, and delta metrics. Deterministic seed mode with phase reset reproduces 30-round bursts with all physics active, and live random mode fires three consecutive bursts to show spread variance.
4. **Verify.** Four headless regression test scripts with 72 assertions guard the physics, UI, and asset invariants so later changes do not break core behavior.

## 3. Design principles

When multiple designs are possible, use these priorities:

1. **Prioritize the lab over full gameplay.** Before adding a feature, check whether it makes a recoil dimension easier to observe, control, or compare. If not, skip it or place it behind a secondary toggle.
2. **Keep real physics instead of fake decoupling.** Do not strip gun kick or idle sway from the aim ray just to make bullet holes overlap. Do not turn `Recoil Gun Kick` into a visual-only model animation. Achieve repeatability through a shared deterministic seed and burst phase reset.
3. **Keep the first screen focused on the six outer multipliers.** Opening the workbench with `Tab` shows a pinned top bar for weapon switching (`JAK Headhunter` and `AssaultRifle`), four presets, reset, and random mode selection. Tab 1 holds only the six 100% outer multipliers with **Solo** and **Mute**. Base recoil values, IRM and SRM phase physics, optic settings, and range toggles stay on dedicated tabs. Every slider supports one-click reset, and the drawer clamps to the viewport without overflowing.
4. **Keep UI and logic modular.** Do not build monolithic scripts. All 10 scripts under `Scripts/UI/` must stay at or below 350 lines. Weapons, attachments, and recoil profiles must stay data-driven via `.tscn` and `.tres` files.
5. **Respect the `addons/` boundary.** Keep `addons/JehenoSimpleFPSWeaponSystem/` as the base character and shooting layer. Place all lab features under root `Scripts/`, `Scenes/`, `Resources/`, `Shaders/`, and `Tests/`.

## 4. Non-goals

Do not add or expand the following unless explicitly requested:

- **Full FPS gameplay loops.** No enemy AI, health and damage loops, scoring, match economy, level exploration, lobby menus, or multiplayer.
- **Cluttered default range.** Do not enable dummy targets, physics props, ammo crates, or character state-machine debug overlays by default. Keep the sightlines to the 15 m, 25 m, and 40 m targets clear.
- **Visual-only gun kick.** Do not downgrade `Recoil Gun Kick` into a model-only animation that ignores ADS ballistics, and do not reintroduce switches that strip sway from the aim ray.
- **Monolithic UI scripts.** The legacy 1,395-line `gunplay_tuning_hud.gd` and mixed `recoil_advanced_panel.gd` are removed. Keep every script in `Scripts/UI/` at or below 350 lines.
- **Unplanned changes to base assets.** Do not modify unrelated template files in `addons/` or binary models in `Assets/MW3/`. Preserve the two-weapon lab lineup (`JAK Headhunter` and `AssaultRifle`) and the `layers = 2` viewmodel anti-clipping invariant.

## 5. Current status

Phase 1 through Phase 4 and the five-tab outer-multiplier workbench are complete and covered by 72 headless assertions. Implemented systems include dual-camera viewmodel rendering in Godot 4.7.2, the modular MW3 `JAK Headhunter` with three attachments, the two-layer outer multiplier model, six-dimension sym.gg ballistic coupling with zero visual recoil leakage, four Call of Duty presets, the 1:1 physics simulator, three-burst live spread envelopes, the 10-module `RecoilLabHUD`, and four headless test suites.
