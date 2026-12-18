# 一起把运动中的光影做稳

同一段镜头在不同显卡上，可能出现完全不同的问题。希望大家能把看到的现象和尝试过的办法留在这里。录下五秒钟能稳定复现的闪烁，往往就能帮写着色器的人找到下一个检查点。

[已有讨论](https://github.com/29551noname-code/mist-light-godot/issues) · [提交复现记录](https://github.com/29551noname-code/mist-light-godot/issues/new?template=report.yml) · [测试方法](docs/testing.md) · [贡献指南](CONTRIBUTING.md)

**参与完全自愿。** 有同样问题就给对应的 Issue 点 👍 或补充复现条件。准备动手时，先搜任务编号。已经有人在做，可以帮忙复测。还没人做，点下面的链接留一句打算怎么试，方便大家分工。反馈和讨论无需签署贡献约定。

## 01　换一块显卡试试 · First test

打开演示，记下右上角状态。按空格让灯移动，按 A / D 移动橙球，再按 R 比较阴影。有些设备只支持原生阴影，记录这个结果也有帮助。

**希望看到**　操作系统、Godot 版本、显卡、驱动、窗口尺寸和切换前后的状态。如果有异常，标出出现在哪个物体上、再次打开能否重现。请遮掉私有路径、账号等信息。

[查看 01 的记录](https://github.com/29551noname-code/mist-light-godot/issues?q=is%3Aissue+ML-01) · [补一份显卡记录](https://github.com/29551noname-code/mist-light-godot/issues/new?template=report.yml&title=ML-01%20GPU%20)

## 02　细栏杆的影子会不会跳 · Thin shadows

固定光源，只移动相机。让画面左侧的竖条缓慢扫过背景，随后停住。再固定相机，单独移动灯。保留两段同机位画面，标出最容易看到闪点的区域。

**希望看到**　区分运动中的闪点和停下后的残影。改滤波时同时给出细缝、接触阴影和帧时间对照，避免把真实阴影一起抹掉。

[查看 02 的记录](https://github.com/29551noname-code/mist-light-godot/issues?q=is%3Aissue+ML-02) · [认领 02](https://github.com/29551noname-code/mist-light-godot/issues/new?template=task.yml&title=ML-02%20Thin%20shadows)

## 03　近景网格移动时亮度是否连续 · Probe transitions

在独立测试场景里把间接光体积的 X 轴范围扩大到 −12 至 12，固定相机、光源和物体。让传给 `centre_probes()` 的位置沿 X 轴从 −5 移到 5 再返回。默认演示里的小幅移动很难触发这个边界。

**希望看到**　记录 `local_min` 变化前后的地面亮度和 `report()` 计数。分开报告跨格时的跳变和停住后仍在更新的情况。保留原场景中网格刚好填满一条轴时的静止测试。

[查看 03 的记录](https://github.com/29551noname-code/mist-light-godot/issues?q=is%3Aissue+ML-03) · [认领 03](https://github.com/29551noname-code/mist-light-godot/issues/new?template=task.yml&title=ML-03%20Probe%20transitions)

## 04　多盏灯同时移动要花多久 · Many lights

保持几何和相机不变，对比 0、4、12 盏额外点光源参与间接光时的开销。各组保持相同的直接光、采样数、分辨率和运动轨迹。用合成场景复现，随 PR 附上灯位和轨迹。

**希望看到**　给出每组的 P95 帧时间、最慢一帧、超过 20 毫秒的帧数和探针重建次数。优化前后对比同组画面，检查关灯后是否残留错误的亮斑。

[查看 04 的记录](https://github.com/29551noname-code/mist-light-godot/issues?q=is%3Aissue+ML-04) · [认领 04](https://github.com/29551noname-code/mist-light-godot/issues/new?template=task.yml&title=ML-04%20Many%20lights)

## Join in

Start with a GPU report, reproduce an artifact or work on a patch. Check the links above for an existing thread before opening one. Use 👍 to signal that you can reproduce an issue. For code changes, include a focused comparison and follow the [PR guide](CONTRIBUTING.md). Reproductions and negative results help too.
