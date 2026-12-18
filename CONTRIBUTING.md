# 参与 Mist Light

[想从一个小问题开始](TASKS.md) · [直接报告现象](https://github.com/29551noname-code/mist-light-godot/issues/new?template=report.yml) · [对照测试](docs/testing.md) · [English](#contribute)

## 只想提供线索

用一句话写清在哪儿看到了什么。例如「暖光开始移动后，左边第三根竖条的影子每隔几帧会断开。按 R 切回原生阴影后消失。」再写明版本、显卡和操作顺序。能放一张标出位置的截图就更好了。请先去掉日志里的账号、私有路径和密钥。

## 提交修改

1. 读 [使用许可](NOTICE.md) 和 [贡献约定 v1.0](CONTRIBUTOR-AGREEMENT.md)。你保留自己贡献的版权，并允许维护者在约定范围内作商业再许可。普通反馈、投票和讨论无需签署。
2. 到 [Issues](https://github.com/29551noname-code/mist-light-godot/issues) 搜索同类问题。较大的改动先留个方案。小修正可以直接提交。
3. 在项目首页点 **Fork**，把自己的副本克隆到本地。在新分支改动，每个 PR 解决一个问题。下面把 YOUR-ACCOUNT 和示例文件名换成你自己的。

```bash
git clone https://github.com/YOUR-ACCOUNT/mist-light-godot.git
cd mist-light-godot
git switch -c fix/thin-shadows
# Edit and test before staging.
git add addons/mist_light/visibility_filter.comp
git diff --cached --check
git commit -m "Keep narrow gaps visible during camera motion"
git push -u origin fix/thin-shadows
git rev-parse HEAD
```

4. 在副本中点 **Compare & pull request**。检查目标是 `29551noname-code/mist-light-godot:main`。附上问题链接、复现步骤、改动前后结果和已知代价。暂时测不了硬件光追可以开 Draft PR，写清需要谁来复测。
5. 准备合并时，每位作者用本人的 GitHub 账号在 PR 正文或评论中贴出[约定末尾的确认句](CONTRIBUTOR-AGREEMENT.md)，把占位符替换为上一步输出的完整提交 SHA。之后如有新提交，每位作者都要针对新版本重新确认。

请只提交有权贡献的代码和素材，说明第三方来源、版本、许可和修改范围。保留 MIT 声明。不要附带编辑器缓存、驱动、游戏场景包、私有模型、个人日志或导出密钥。请避免顺手重排无关文件。

## 合并前怎么检查

维护者核对变更、测试记录、来源和每位作者的授权，记录对应 PR、作者、约定版本、确认链接和最终提交。缺少确认时先保持 PR 打开。合并时保留原作者署名和提交记录。模板中的勾选只用于自查。

渲染改动至少应能在相同条件下复现。贴出收益，也写明哪些情况变慢或损失细节。若改动涉及采样数、分辨率、间接光或回退路径，请单列这些变化。

## Contribute

Reports, votes and discussion are welcome without an agreement. For a patch, read the [license notes](NOTICE.md) and [contributor agreement](CONTRIBUTOR-AGREEMENT.md) first. You keep copyright and grant the maintainer a separate right to sublicense your work commercially within the agreement's scope.

Fork the repository, create a short branch, make a focused change and [test it](docs/testing.md). Open a PR against this repository's `main`. Include the baseline, the result, any tradeoffs and third-party notices. A draft is fine if you need help testing on a different GPU.

Each author must post the agreement's acceptance sentence from their own account with the full final SHA from `git rev-parse HEAD`. Update that confirmation after new commits. The maintainer checks consent and authorship before merging. Keep private paths and credentials out of your reports.
