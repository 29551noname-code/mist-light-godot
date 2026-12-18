# 可复现的光影对照 · Testing

在仓库根目录运行下列命令。示例假设 Godot 4.8 可执行文件名为 `godot`。命令中单独出现的 `--` 分隔引擎参数和脚本参数。请用同一个 Godot 版本跑改动前后两份代码。

## 功能验证

```bash
godot --headless --script res://tests/test_light.gd -- --native
godot --headless --script res://tests/test_light.gd
godot --script res://tests/test_light.gd -- --require-rt
```

前两项分别检查强制原生阴影与无显示环境下的自动回退。第三项需要 GPU、图形桌面和 Vulkan 光追支持。看到 `LIGHT_TEST true []` 且进程退出码为 0 表示相应检查通过。缺少光追时，第三项会失败，请在报告中注明环境。

[测试脚本](../tests/test_light.gd) 检查无效体积、静止时是否重复更新、切换二次反弹、移动光源时能否复用几何、动态网格变化、回到原生阴影及资源释放。它只能检查有限的画面条件，细节仍需看图。

**留图对比**　把环境变量 `MIST_PREVIEW_DIR` 指向项目外一个已存在的空目录，再运行第三项。每次换新目录，避免覆盖同名截图。四个文件对应 [原生阴影](native.png)、[光追直射](direct.png)、[一次反弹](single.png)、[二次反弹](ray.png)。运动问题另附同一段轨迹的片段，尽量保留停下后的几帧。计时时请关掉录屏。

## 运动测试

```bash
godot --disable-vsync --max-fps 0 --script res://tests/bench.gd
godot --disable-vsync --max-fps 0 --script res://tests/bench.gd -- --native
```

第一条要求光追和间接光都在工作。第二条单独测试原生阴影。核对输出中的 `backend`、`indirect`、`size`、`cap` 和 `vsync`。锁帧或窗口尺寸不同的结果分开报告。

[固定路线](../tests/bench.gd) 让相机、灯和橙球按帧移动，预热 60 帧，随后记录 240 个帧间隔。输出以 `LIGHT_BENCH` 开头，后面是 JSON。帧间隔按渲染帧结束事件之间的时间计算，包含 CPU 工作。单独计量 GPU 通道耗时需要另外使用分析器。

| 字段 | 怎么看 |
| --- | --- |
| `p95_ms` | 240 个间隔从小到大排列的第 228 个。越短越好 |
| `max_ms`、`over_20_ms` | 最慢一帧与超过 20 毫秒的帧数。平均帧率很高也可能有尖峰 |
| `intervals_ms` | 按原时序保留的 240 个间隔。可据此核对卡顿发生的位置 |
| `probe_rebuilds`、`probe_relights` | 采样几何重建次数与重新计算光照的次数。只移动灯时应尽量复用几何 |
| `fps` | 总帧数除以计时时长。此处只代表静物演示，无法推算大型关卡的帧率 |

**怎样比较改动**　同一台机器、同一驱动、相同电源模式和画质下，交替跑基线和修改版，建议各测三次并列出每次的结果。不要在两组之间切换渲染后端。60 FPS 的单帧预算约为 16.67 毫秒，可从原始间隔统计超出预算的帧数。超过 20 毫秒是另一个观察指标。遇到卡顿请保留这次结果并说明背景进程和温度情况。

| 提交 SHA | 模式 | 分辨率 | 第几次 | P95 毫秒 | 最慢毫秒 | 超 20 毫秒帧数 | 画面变化 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | | |

## 采样表校验

项目已包含运行所需的二进制采样表。可选的 `python tools/shadow_sequence.py` 需要 Python 与 NumPy，结果应显示 `MATCH 16384 bytes`。对照表的 SHA-256 为 `c05b7e30cc0ad554485490a208520adf063461facd42d5c263cb5d663f2f30f5`。

## Quick guide

Run the commands from the repository root with Godot 4.8. The first two checks exercise headless fallback. The third requires hardware RT and a display. Expect exit code zero and `LIGHT_TEST true []`. Set `MIST_PREVIEW_DIR` to a fresh, existing directory outside the project for four reference PNGs.

Run the two benchmark commands separately. Both use the same fixed motion path, 60 warmup frames and 240 measured frame intervals. Compare a change to the same backend on the baseline, ideally alternating three runs per version. Record the commit, driver, resolution, `p95_ms`, `max_ms`, `over_20_ms` and any visual regressions. These timings include CPU work and describe only this small demo.

[报告结果 / Report](https://github.com/29551noname-code/mist-light-godot/issues/new?template=report.yml) · [返回任务 / Tasks](../TASKS.md)
