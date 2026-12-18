# 使用与署名 · Licensing

欢迎用 Mist Light 做个人学习、实验和非商业创作。本仓库新增的光照实现、静物演示、测试和文档文字采用 [PolyForm Noncommercial 1.0.0](LICENSE)。在该许可和适用法律允许的范围外，如需将这些部分用于商业项目，请事先取得书面许可。

Required Notice: Mist Light for Godot · Copyright (c) 2026 29551noname-code and contributors · https://github.com/29551noname-code/mist-light-godot

复制或分发时请依照相应许可保留声明。使用插件时请将本文件、[主许可](LICENSE)及 [MIT 声明](LICENSES/MIT.txt) 一起留在项目的许可目录中。完整条款以许可原文为准。许可中还列明了特定机构的允许用途。

源码文件头标明项目地址、原始署名和许可。混合文件中的 `MIT AND PolyForm-Noncommercial-1.0.0` 表示完整文件同时包含两类代码。各自适用的条款见下文。

## 哪些部分沿用 MIT

本工程沿用了 29551noname-code 的 Aster for Godot 早期 Mist Light 代码。早期版本中按 MIT 提供的内容继续适用 [MIT](LICENSES/MIT.txt)。持有早期副本的人可以继续按当时的许可使用它。完整新版包含额外的非商业许可代码。

- 本仓库的 `demo/studio.tscn`、`tools/shadow_sequence.py` 和下列 `addons/mist_light/` 文件沿用 MIT。
  - `disk_sequence.bin`、`emitter_clearance.gd`、`geometry_pool.gd`、`guide_light.gd`
  - `point_match.gdshaderinc`、`skin.comp`、`strand.comp`、`strand_pass.gd`
  - `surface.gdshader`、`visibility.rgen`、`visibility_filter.comp`
- 在 `bounce.rgen`、`bounce_grid.gd`、`integrate.comp`、`light_world.gd`、`lighting.gdshaderinc`、`ray_pass.gd`、`project.godot`、`demo/studio.gd` 和 `tests/test_light.gd` 中，既有 MIT 部分保留原许可，新增实现采用主许可。
- [Godot](https://godotengine.org/license/) 单独获取。示例几何由脚本生成。静物截图取自本仓库演示。游戏实机图另见下文。此仓库不包含游戏、角色、第三方场景或引擎可执行文件。

## 游戏画面

[四张游戏实机图](docs/gallery/README.md)和[《湖心问候 · V20》](docs/gallery/misty-lake-greeting-v20.mp4)来自《绯月宫邸》，是《东方 Project》的非官方同人作品。原作、地名与设定归 ZUN／上海爱丽丝幻乐团及相应权利人所有。场景基于 Chaotic Pendulum 的 [Gensokyo 3D](https://github.com/Chaotic-Pendulum/Gensokyo-3D)，结合了本项目的陈设、材质和光照。部分装饰贴图由生成式工具辅助制作。截图通过 Godot 实机取景。视频采用固定时间步导出，配乐为《午夜的屈膝礼》。

画面仅用于展示框架在游戏中的效果。代码和文档文字的许可不自动扩展到游戏画面、视频、配乐或其中的第三方素材。相关权利归各自权利人。参见 [Gensokyo 3D 的许可](LICENSES/Gensokyo-3D-MIT.txt)、[第三方声明](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/NOTICE.md)与[《东方 Project》二次创作指南](https://touhou-project.news/guideline/)。

## 商业用途与贡献

可以通过[用途咨询](https://github.com/29551noname-code/mist-light-godot/issues/new?template=usage.yml)说明用途、版本和分发方式。请只提供可公开的信息。收到回复前，请勿把提交咨询视作已经获得许可。贡献者保留自己的著作权。提交代码前请阅读[贡献约定](CONTRIBUTOR-AGREEMENT.md)。

## 开发说明

部分代码、测试和文档由 AI 辅助编写。演示截图来自 Godot 实机渲染。

## English

[PolyForm Noncommercial 1.0.0](LICENSE) covers new work in this repository. For commercial use outside the permitted purposes, please obtain prior written permission. The earlier Aster code and the MIT files listed above retain their [MIT license](LICENSES/MIT.txt). Keep both licenses and this notice with copies. The terms of each license govern its respective portions.

[Ask about a use case](https://github.com/29551noname-code/mist-light-godot/issues/new?template=usage.yml) without posting confidential details. A request by itself grants no rights. Read the [contributor agreement](CONTRIBUTOR-AGREEMENT.md) before submitting changes.

AI tools assisted with parts of the code, tests and documentation. Godot rendered the screenshots.

### In-game frames

[The game screenshots](docs/gallery/README.md#in-game-captures) and [the V20 clip](docs/gallery/misty-lake-greeting-v20.mp4) are from *绯月宫邸*, an unofficial Touhou Project fan work. Original work by ZUN / Team Shanghai Alice. The environments build on [Gensokyo 3D by Chaotic Pendulum](https://github.com/Chaotic-Pendulum/Gensokyo-3D) with additional set dressing, materials and lighting. Some decorative textures were made with generative tools. Godot rendered the stills in game. The video uses a fixed time step and features the original score *A Little Curtsy at Midnight*.

These images illustrate the lighting integration. The software and documentation licenses do not grant rights to the screenshots, video, music or third-party assets. See the [upstream MIT notice](LICENSES/Gensokyo-3D-MIT.txt), [third-party credits](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/NOTICE.md) and [Touhou Project fan work guidelines](https://touhou-project.news/guideline/).
