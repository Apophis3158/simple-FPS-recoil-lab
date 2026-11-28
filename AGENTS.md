# Project Rules: COD-Style FPS Recoil Demo (Godot 4.7.2)

## 1. Environment & Coding Standards
- **Engine**: Godot 4.7.2 (Forward+). Strictly use Godot 4.x GDScript APIs (never Godot 3.x syntax).
- **Strong Typing**: Always use explicit static types in GDScript (`var recoil: Vector3 = Vector3.ZERO`, typed function params & return types) to catch errors early.
- **Base Template**: Built on top of the installed `Simple FPS Weapon System` addon. Before modifying any file, inspect the existing folder structure and scripts first—do not guess file paths or node names.
- **No Arms Required**: Weapons are standalone 3D viewmodels without character arms. Prioritize clean procedural transforms and crisp optic sight alignment.

## 2. Core Architecture: Decoupled COD Gunplay
Never mix camera recoil, weapon visual recoil, and movement bob into a single transform! Maintain strict parent-child node isolation:
- `CameraRig` (Mouse Look)
  - `ViewKickPivot`: Camera recoil (pitch/yaw/roll) + automatic centering/recovery.
    - `MainCamera`: Dynamic FOV lerp (Hip <-> ADS).
    - `WeaponBase`: Hip <-> ADS transform interpolation.
      - `IdleSwayNode`: Figure-8 / noise breathing sway (reduced in ADS, ~0 when holding breath).
      - `GunBobNode`: Walk/sprint bobbing + strafe tilt + mouse-look lag (Look Sway).
        - `GunKickNode`: Visual weapon recoil (local Z kickback, pitch muzzle climb, yaw/roll jitter).
          - `WeaponMesh` + `OpticSight` (optical parallax red-dot reticle) + `MuzzlePoint`.
- **Spring Physics**: Drive `ViewKick` and `GunKick` with a reusable second-order Spring-Damper solver (`stiffness`, `damping`) rather than linear tweens or baked keyframe animations.

## 3. Verification & Safety
- Keep weapon tuning data in a clean Resource / Dictionary preset format so parameters can be edited live via an in-game HUD (`Tab` key).
- Bullet decals must use a bounded pool (e.g., max 600 decals), support per-preset color tinting for visual comparison, and support one-key clearing.
- After editing scripts, verify there are no parse/runtime errors before finishing a task.
