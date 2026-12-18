# Orbit Cat · Relay Run

星际猫驾驶员要穿过九座平台，躲开或击破巡逻无人机，抵达右侧跃迁门。沿途有 27 颗星、两处自动存档旗和三格生命。过关无需收集全部星星。单人、单关、键盘操作。

## 运行

无需 Rust 的运行方式是从 [Anchor Godot 发布页](https://github.com/conganeordo/anchor-godot/releases/latest) 下载 Anchor-Godot.zip，解压到本目录，保留 addons 结构。

如需自行编译，将 anchor-rust 和 anchor-godot 放在本仓库同级。安装 Rust 1.94+ 和平台链接器，在本目录运行 `pwsh -File ../anchor-godot/scripts/build-native.ps1 -Project .`。更新核心后重新构建。Windows 单独导出 PCK 时将 addons/anchor/bin/anchor_godot.dll 放到游戏可执行文件旁。

使用 Godot 4.8 打开本目录的 project.godot，按 F5。项目使用 Compatibility 渲染器，已包含 MIT 授权的 Anchor Godot 播放器源码。命令行也可在本目录运行 `godot --path .`。

| 按键 | 操作 |
| --- | --- |
| A / D 或左右方向键 | 行走、转向 |
| Shift + 方向 | 跑步 |
| 空格、W 或上 | 跳跃，松开可提前下落 |
| J / X | 向面朝方向出拳，空中也可攻击 |
| Esc / P | 暂停、继续 |
| R | 从起点重来 |
| M | 切换音效 |

跨越较宽的间隙时按住 Shift，接近黄黑边缘再长按跳跃。出拳有预备动作，在距离无人机约两个身位时按 J。下落时也可以踩中无人机反弹。

## 角色编辑

[Orbit.anchor.json](art/Orbit.anchor.json) 是 Anchor 工程。用 Anchor 编辑器打开即可修改动作、贴图、锚点和事件。保留片段名、右腕锚点和 strike 事件，保存后重启场景。替换工程前先提交自己的修改。

| 片段 | 帧数（默认 30 fps） | 用途 |
| --- | ---: | --- |
| idle | 60 | 呼吸、头部和围巾摆动 |
| walk | 24 | 双脚交替支撑，156 px/s |
| run | 20 @ 40 fps | 较短支撑期、高抬腿和腾空，345 px/s |
| jump | 22 | 团腿、展臂、准备落地，末帧保持到落地 |
| combat | 18 | 蓄力、伸拳、收势。第 7 帧发送 strike |

动作来自 anchor-editor 的 examples/orbit，沿用示例小猫的 11 层和 17 个锚点。addons/anchor 来自 anchor-godot，已同步步态相位与默认属性恢复修复，包含对应 LICENSE。项目根目录为 MIT 授权。

## 验证与导出

```sh
godot --headless --path . --script res://tests/motion.gd
godot --headless --path . --fixed-fps 60 --script res://tests/play.gd
```

去掉第二条命令的 --headless 可观看按键回放。测试在 .local 下保存截图。回放会自行移动、攻击、暂停、跌落、重新开始并过关。测试成功时输出 PASS。所有动作由游戏本身的控制器和物理碰撞执行。

Windows Desktop 导出预设显式包含 art/*.anchor.json 和许可文件。先创建 .local 目录，运行 `godot --headless --path . --export-pack "Windows Desktop" .local/OrbitCat.pck`。可以使用 `godot --main-pack .local/OrbitCat.pck` 运行资源包。导出 Windows 可执行文件需要匹配的 Godot 导出模板。

[实测与集成记录](TESTING.md)

## 局部动画和规模测试

在项目根目录运行。第一个测试把战斗叠加到跑步和跳跃姿势，验证遮罩外锚点、事件和过渡打断，写出 Rust 对照采样。第二个用真实 AnimationTree 值轨道驱动权重与相位。第三个测共享资源的 CPU 耗时和 Godot 静态内存。游戏默认按键仍使用原有整身战斗片段。

```powershell
godot --headless --path . --script res://tests/overlays.gd -- "$env:TEMP/samples.json"
godot --headless --path . --script res://tests/tree.gd
godot --headless --path . --fixed-fps 60 --script res://tests/crowd.gd
```
