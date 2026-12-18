# Mist Light for Godot

**Godot 4.8 实时光照框架** · 多光源光追阴影、运动降噪与室内间接光

[English](README.en.md) · [认领优化任务](TASKS.md) · [提交 PR](CONTRIBUTING.md) · [测试方法](docs/testing.md) · [使用许可](NOTICE.md)

[![从雾之湖上空望向红魔馆。湖心舞亭经灯桥与岸边花园相连，穿过花园就是前庭和钟楼。](docs/gallery/misty-lake-cover.webp)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/misty-lake.png)

**红魔馆与雾之湖**　从湖心舞亭沿灯桥上岸，穿过蔷薇花园，顺着喷泉后的石阶就到了红魔馆。

[▶ 湖心问候 · V20](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/misty-lake-greeting-v20.mp4)　·　14.4 秒　·　1080p60　·　原声 MP4（23.6 MB）

| 暮色前庭 | 琴房阳台 | 大图书馆 |
| --- | --- | --- |
| [![喷泉后方，钟楼下的琴房阳台刚亮起灯。](docs/gallery/forecourt.png)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/forecourt.png) | [![蓝色双鹭彩窗之间，烛火照亮三角钢琴、琴谱和后方的旋梯。](docs/gallery/loggia.png)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/loggia.png) | [![大图书馆的玻璃穹顶下，灯光从上层书架一直延伸到棋盘格地面。](docs/gallery/library.png)](https://raw.githubusercontent.com/29551noname-code/mist-light-godot/main/docs/gallery/library.png) |

[查看四张 4K 原图与拍摄设置](docs/gallery/README.md)　·　首图经裁切和调色，点击任一画面查看 4K 实机原图

画面取自采用 Mist Light 的《绯月宫邸》，一款《东方 Project》非官方同人游戏。原作 ZUN／上海爱丽丝幻乐团，场景基于 [Chaotic Pendulum 的 Gensokyo 3D](https://github.com/Chaotic-Pendulum/Gensokyo-3D)。仓库提供光照框架和下方的静物演示，游戏关卡与模型未随仓库发布。[画面署名](NOTICE.md#游戏画面)

> 欢迎个人学习、实验和非商业创作。新增实现采用 [PolyForm Noncommercial 1.0.0](LICENSE)。商业使用如超出许可范围，请事先取得书面许可。既有 MIT 部分保留原许可，详见 [NOTICE](NOTICE.md)。

## 第一次运行

**在同一个镜头里，切换普通阴影、光追阴影和两次漫反射。** 移动橙色球体，观察它在台座上留下的接触阴影。再移动暖光，看背墙与圆环的颜色如何变化。

![实机截图。白色圆环与橙球在冷暖灯之间，开启光追和两次漫反射。](docs/ray.png)

1. 克隆仓库或下载 ZIP 后解压。用 **Godot 4.8** 导入根目录的 [project.godot](project.godot)。
2. 按 **F5** 进入静物演示。示例用脚本创建几何体，不依赖额外场景包、角色模型或 Python。
3. 看右上角的渲染状态。支持 Vulkan 硬件光追时显示 `Vulkan RT`。设备缺少所需光追管线时使用 `Native shadows`。

| 操作 | 可以观察什么 |
| --- | --- |
| **R** | 在设备支持时切换原生阴影与光追阴影 |
| **G** | 在光追模式下开关间接光。观察圆环内侧与地面 |
| **B** | 比较一次和二次漫反射。先打开间接光 |
| **E** | 只开关冷色补光灯对间接光的贡献。直射亮度保持不变 |
| **空格** | 开始或暂停暖光移动 |
| **A / D** | 左右移动橙球。观察阴影边缘和接触位置 |
| **Esc** | 退出 |

<details>
<summary>展开同机位对照，点击图片查看原尺寸</summary>

| 原生阴影 | 光追直射 |
| --- | --- |
| ![原生阴影](docs/native.png) | ![光追直射](docs/direct.png) |
| **一次反弹** | **二次反弹** |
| ![一次反弹](docs/single.png) | ![二次反弹](docs/ray.png) |

</details>

## 框架做了什么

- **多灯阴影**　一个方向光和最多五个局部光源独立计算可见性。视角变化时，按深度和光源状态决定哪些历史采样还能用。
- **室内反弹光**　全区和近景各有 12 × 7 × 9 个采样点。几何体不动时复用射线命中信息。第二次反弹读取本轮第一次的结果，关灯后不会把上一帧的亮度不断叠加。
- **更多局部灯**　除直接阴影通道外，最多再让十二盏点光源参与间接光。每次表面命中按预计贡献抽取一盏检查遮挡。
- **移动物体**　框架支持更新动态网格和骨骼蒙皮的投影。演示只使用基础几何，方便把材质、灯位和运动拆开测试。

## 接入现有项目

将 [addons/mist_light](addons/mist_light) 复制到项目同名位置，保留 [许可和署名文件](NOTICE.md)。使用 Forward+ 和 Vulkan，无需在插件菜单里启用。参考 [demo/studio.gd](demo/studio.gd) 的完整生命周期。

```gdscript
const LightWorld = preload("res://addons/mist_light/light_world.gd")
var lights = LightWorld.new()

func bind_room(camera, sun, lamp, floor_mesh, receiver):
    sun.shadow_enabled = true
    lamp.shadow_enabled = true
    lights.setup(camera, sun, lamp)
    lights.probe_rays = 64
    var use_bounce = lights.set_bounce_volume(
        Vector3(-6, 0.1, -2), Vector3(6, 4.5, 4), 2
    )
    lights.track(floor_mesh, 2)
    lights.add_receiver(receiver)
    if use_bounce:
        lights.set_reflector(floor_mesh, Vector3.UP, Vector3(0.48, 0.46, 0.38))
    lights.sync()

func _exit_tree():
    lights.release()
```

`receiver` 是已赋给物体的 ShaderMaterial，使用 [surface.gdshader](addons/mist_light/surface.gdshader) 或接入同一套采样函数。每帧先更新物体和灯位，再调用 `lights.centre_probes(target.global_position)` 和 `lights.sync()`。每个相机单独持有一个实例。移除物体前调用 `untrack()`。视口尺寸改变后重新创建实例。

这里用掩码 `2` 让静态物体参与间接光，用 `1` 登记仅投射直接阴影的动态物体。用 `add_local_light()` 加入直接光源，用 `secondary_lamps` 指定其余点光源。导出时保留着色器引用文件，并把 `*.rgen,*.comp,addons/mist_light/disk_sequence.bin` 加入非资源文件过滤器。

## 一起把运动中的光影做稳

静止时好看的阴影，走起来也该稳。我们想在保留细节的前提下，把镜头移动时的闪点和偶发卡顿降下来。欢迎一起试。

- 会玩 Godot 就能帮忙。按空格让灯动起来，再按 A / D 移动橙球。看见闪点或拖影，告诉我们是哪块显卡、在哪个位置。
- 愿意改代码，可以[挑个小任务](TASKS.md)，用同一段镜头跑一遍改动前后。没变快的结果也值得分享。
- 碰到了相同问题，可以在已有的 [Issue](https://github.com/29551noname-code/mist-light-godot/issues) 下点个 👍，帮我们判断先修哪一项。

[提交复现记录](https://github.com/29551noname-code/mist-light-godot/issues/new?template=report.yml) · [查看任务](TASKS.md) · [比较改动](https://github.com/29551noname-code/mist-light-godot/compare) · [贡献约定](CONTRIBUTOR-AGREEMENT.md)

已在 Windows、Godot 4.8 stable、RTX 3060 Laptop 上验证示例和光追回退。探针间接光是近似计算，薄墙、细栏杆和快速运动仍值得检查。其他平台和导出包待验证。
