# 使用与署名 · Licensing

欢迎用 Mist Light 做个人学习、实验和非商业创作。本仓库新增的光照实现、演示、测试和文档采用 [PolyForm Noncommercial 1.0.0](LICENSE)。在该许可和适用法律允许的范围外，如需将这些部分用于商业项目，请事先取得书面许可。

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
- [Godot](https://godotengine.org/license/) 单独获取。示例几何由脚本生成。截图取自本仓库演示。此仓库不包含游戏、角色、第三方场景或引擎可执行文件。

## 商业用途与贡献

可以通过[用途咨询](https://github.com/29551noname-code/mist-light-godot/issues/new?template=usage.yml)说明用途、版本和分发方式。请只提供可公开的信息。收到回复前，请勿把提交咨询视作已经获得许可。贡献者保留自己的著作权。提交代码前请阅读[贡献约定](CONTRIBUTOR-AGREEMENT.md)。

## 开发与版本记录

部分代码、测试和文档由 AI 辅助编写。演示截图来自 Godot 实机渲染。仓库保留静态来源标记用于版本核对，不采集使用者信息。识别到相同片段时，仍需逐项核实来源和适用许可。

Source reference v1 (SHA-256)  `a22dd9af14b03c556a0b9298b1960b1cfc7183669833c5653c0f48d83c004fb7`

## English

[PolyForm Noncommercial 1.0.0](LICENSE) covers new work in this repository. For commercial use outside the permitted purposes, please obtain prior written permission. The earlier Aster code and the MIT files listed above retain their [MIT license](LICENSES/MIT.txt). Keep both licenses and this notice with copies. The terms of each license govern its respective portions.

[Ask about a use case](https://github.com/29551noname-code/mist-light-godot/issues/new?template=usage.yml) without posting confidential details. A request by itself grants no rights. Read the [contributor agreement](CONTRIBUTOR-AGREEMENT.md) before submitting changes.

AI tools assisted with parts of the code, tests and documentation. Godot rendered the screenshots. The source contains static provenance marks. These collect no user data.
