# FPS Recoil Lab

[English](../../README.md) | 简体中文

FPS Recoil Lab 是一个基于 Godot 4.7.2（Forward Plus 与 Jolt Physics）制作的 Call of Duty 风格后坐力与枪械手感实验场。进入项目即直接加载靶场，你可以独立调节 6 个后坐力维度，观察每个参数如何改变真实弹着点与武器运动。

## 实验能力

实验台将后坐力拆分为 6 项外围倍率，便于逐一隔离观察：

- **垂直后坐力（Vertical recoil）。** 缩放镜头向上抬升幅度与垂直随机波动。
- **水平后坐力（Horizontal recoil）。** 缩放镜头左右横跳幅度与横向偏向。
- **枪身跳动（Recoil gun kick）。** 缩放枪口俯仰与偏航偏离。该项在开镜（ADS）时真实改变弹着点，腰射时不生效。
- **开火抖动（Firing instability）。** 缩放连续开火期间的随机瞄点偏离。
- **待机晃动（Aiming idle sway）。** 缩放开镜时的 8 字呼吸漂移与高频微抖。开镜时按住 `Left Shift` 可屏息稳枪。
- **纯视觉后坐力（Visual recoil）。** 缩放枪身后撞与滚转动画。该项对弹着点的影响为 0，用于对比纯视觉反馈与真实散布。

每行都提供 **Solo** 和 **Mute** 开关，可以在不改动武器基准值的前提下单独查看或临时屏蔽某一个维度。

你可以在 JAK Headhunter Carbine 与 AssaultRifle 两把武器之间切换，并使用 4 套内置的 Call of Duty 风格预设。拖动滑块时，左侧画布会实时刷新 2D 理论弹道预览；点击打靶测试可在 3D 靶面上发射实弹，并叠图对比两次射击的高度、宽度和 90% 散布半径。

实验场提供两种随机模式。确定性种子模式固定使用种子 `1337`，每次连发前重置连发序号与呼吸相位，30 发弹道可完全复现。真随机模式每发使用实时随机数，支持连续发射 3 梭来观察真实散布范围。

## 快速开始

本仓库通过 `Assets/MW3` 子模块管理武器模型。克隆时请带上子模块：

```bash
git clone --recurse-submodules https://github.com/Apophis3158/simple-FPS-recoil-lab.git
```

如果已经普通克隆，请初始化子模块：

```bash
git submodule update --init --recursive
```

使用 Godot 4.7.2 打开项目根目录，运行主场景 `addons/JehenoSimpleFPSWeaponSystem/Maps/Scenes/template_map_scene.tscn`。

## 文档

当前目录存放中文设计文档，英文版位于仓库的 [`docs/`](../) 目录：

- [`PRODUCT_SPEC.md`](PRODUCT_SPEC.md) 说明项目定位、核心实验闭环、设计原则与范围边界。
- [`ARCHITECTURE.md`](ARCHITECTURE.md) 记录单帧管线、后坐力模拟、UI 模块与武器装配结构。
- [`TUNING_GUIDE.md`](TUNING_GUIDE.md) 列出实验台全部参数，并说明如何新增预设、武器或固定弹道表。
- [`RECOIL_LAB_REDESIGN_PLAN.md`](RECOIL_LAB_REDESIGN_PLAN.md) 记录 6 维后坐力重构蓝图与验收标准。

## 许可证

本项目采用 MIT 许可证，详见 [`LICENSE`](../../LICENSE)。
