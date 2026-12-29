# 灯火接力 · Lantern Run

两关共用一张[设计白板](boards/Lantern%20Run.json)和一份[移动脚本](lantern_run.gd)。白板从上到下排列设计笔记、可运行场景和共用脚本。每张关卡笔记里都写了一条可以实际验证的规则。

## 从笔记进入关卡

1. 在 Godot 项目管理器中导入仓库根目录的 [project.godot](../../project.godot)。等待资源导入完成，点击顶部 **Board**，再选左侧 **Lantern Run**。
2. 点击放大镜或按 **⌘F**（Windows、Linux 用 **Ctrl+F**）。搜索 `#塌桥`，白板会高亮第二关的设计笔记。点击 **打开场景** 或按 **⌘Enter**（**Ctrl+Enter**）。
3. 按 **F6** 运行这一关。依次按 **→ → ↑ ↓**。离开裂纹桥面后，向下应无法返回。按 **Z** 两次撤回到岸边，再按 **→**，桥面应当还能走。

按 **F5** 可从第一关开始。方向键或 **WASD** 移动，点亮所有灯笼后走到右边的门。**Z** 撤步，**R** 重试，通关后按 **Enter** 重玩。

| 可试的搜索词 | 预期结果 |
| --- | --- |
| `GlowPier` | 用场景根节点名定位第一关 |
| `萤火码头` | 找到第一关的设计笔记 |
| `#灯笼` | 匹配两关，按 Enter 或 Shift+Enter 切换 |
| `#bridge 撤步` | 同时匹配标签和笔记正文 |
| `lantern_run.gd` | 共用脚本卡排在前面，可选两张场景之一 |

## 团队如何共用

- 策划可以编辑笔记或标签，直接写入 `#教学` 一类的标签。按住鼠标右键，依次划过笔记和场景卡，松开创建连接。搜索只沿当前画布上的直接连线寻找场景。点击白板自己的 **保存** 按钮，把布局 JSON 和场景一起纳入版本管理。
- 程序可以打开关卡，选中根节点并在检查器修改 **Layout**。每个字符代表一个格子。保留一个起点和一个出口。两关都调用同一个脚本，修改移动规则会影响两关。
- 这个工程把白板目录设为 `res://examples/lantern_run/boards/`。原插件的帮助白板仍在 `res://addons/godot-idea-board/savedata/`。单独安装插件时只复制 `addons/godot-idea-board`，在项目设置的插件页启用，沿用现有白板目录。

| 格子 | S | G | L | # | X | . |
| --- | --- | --- | --- | --- | --- | --- |
| 含义 | 起点 | 门 | 灯笼 | 石路 | 裂纹桥 | 水 |
| Tile | Start | Gate | Lantern | Stone | Fragile bridge | Water |

## English quick start

Import the repository's [project.godot](../../project.godot) and choose **Board → Lantern Run**. Press **Ctrl+F** (**⌘F** on macOS), type `#bridge`, and click **Open Scene**. Run the current scene with **F6**. Move right twice, up, then down. The broken bridge blocks the return trip. Undo twice with **Z** and move right to confirm the bridge was restored.

**F5** starts at Glow Pier. Use WASD or the arrow keys, light every lantern and reach the gate. Press **R** to retry. Enter starts a new run after Glass Canal.

Write hashtags in a label or note. Right-drag across it and a scene card to create a direct connection. Save the layout from the board toolbar and track its JSON alongside the scenes. Level designers can edit the root node's **Layout** grid in the Inspector. Both scenes use the same script.

## Reproduce the checks

Run these from the repository root. Replace `godot` with your executable path if necessary. The editor test uses a temporary project copy. The second test sends movement keys to both levels.

```sh
python3 tests/run_editor_test.py godot
godot --headless --path . --script res://tests/test_lantern_run.gd
```
