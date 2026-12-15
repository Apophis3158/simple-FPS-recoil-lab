# FPS Recoil Lab

[English](../../README.md) | 简体中文

<!-- 截图占位：双语 UI 完成后在此替换为截图或动图 -->

FPS Recoil Lab 是一个基于 Godot 4 与 `JehenoSimpleFPSWeaponSystem` 搭建的射击靶场，用来直观体验现代 FPS 里不同后坐力机制的差异。它把镜头后坐、枪身跳动、开火抖动、待机晃动和纯视觉后坐拆开，射击时可以随时单独调大、调小或关闭任意一项。

你可以切换 4 套预设，对比开镜时枪身跳动如何真实改变弹着点而纯视觉后坐不会，也可以在可复现种子模式和真随机模式之间切换并叠图对比。

## 快速开始

1. 安装 [Godot 4](https://godotengine.org/download)。
2. 带子模块克隆仓库。不要直接用 GitHub 的 Download ZIP，否则会缺少武器模型：

```bash
git clone --recurse-submodules https://github.com/Apophis3158/simple-FPS-recoil-lab.git
```

3. 用 Godot 4 打开项目目录，按 `F5` 运行。

## 开发者文档

- [`ARCHITECTURE.md`](ARCHITECTURE.md) 说明单帧管线、后坐力物理、UI 模块与武器装配。
- [`TUNING_GUIDE.md`](TUNING_GUIDE.md) 说明各项参数、手感排查以及如何新增武器、预设或弹道表。

## 许可证

MIT 许可证，详见 [`LICENSE`](../../LICENSE)。
