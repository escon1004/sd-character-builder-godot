# SD Character Builder for Godot

[English](README.md) | [한국어](README_ko.md) | **中文** | [日本語](README_ja.md)

适用于 Godot 4.8 的免费 Q 版(SD)角色制作工具。可以组合部件、更换颜色、调整体型、播放动作，并在游戏中使用角色。使用 GDScript 编写。

**[下载最新版本](https://github.com/escon1004/sd-character-builder-godot/releases/latest)**

![](docs/zh_1_hair.webp)

## 视频

[![SD Character Builder](docs/video.webp)](https://youtu.be/KPIo9FDHXi4)

点击图片即可在 YouTube 上观看(1 分钟)。视频展示的是 Unity 版。Godot 版只能导出 GLB。

## 功能

- 60 多种头发部件，以及眼睛、眉毛、嘴、腮红、耳朵、角、翅膀和尾巴
- 现代、奇幻和科幻服装，以及帽子、手套和鞋子。戴帽时头发会自动收进帽内
- 用调色板或自定义颜色更改头发、眼睛、皮肤和服装的颜色
- 可用滑块调整体型、脖子、手臂、眼睛、眉毛、耳朵、角、头发、翅膀和尾巴。服装会随体型变化
- 可装备在双手、背部和腰部的剑、盾牌、手枪和步枪，可调整位置、角度和大小
- 7 种表情和 17 种动作。战斗动作会随持武器的手变化
- 保存和读取角色，导出为 GLB
- 界面支持中文、英语、韩语和日语
- 低多边形、纯色卡通风格，共用一套骨骼

## 截图

| | |
|---|---|
| ![](docs/zh_2_hats.webp) | ![](docs/zh_3_eyes.webp) |
| ![](docs/zh_4_ears.webp) | ![](docs/zh_5_body.webp) |
| ![](docs/zh_9_gear.webp) | ![](docs/zh_7_combat.webp) |
| ![](docs/zh_6_motions.webp) | ![](docs/zh_8_save.webp) |

## 安装

1. 从 [Releases](https://github.com/escon1004/sd-character-builder-godot/releases/latest) 下载 zip。
2. 解压到项目中，使文件位于 `addons/sd_character_builder`。
3. 用 Godot 4.8 打开项目，等待导入完成。
4. 打开 `addons/sd_character_builder/customizer/customizer.tscn`，按 F6。

也可以克隆本仓库，打开 `project.godot` 后按 F5。拖动可旋转角色，滚轮可缩放。

## 在游戏中使用角色

**已保存的角色。** 保存的角色是 `user://Characters` 中的 JSON 文件(项目 > 打开用户数据文件夹)。将文件复制到项目中，添加 `SDCharacter` 节点，并把该文件设为它的 `preset`。

**用代码创建。** 所有部件、颜色和动作的 id 都在 `catalog.json` 中。

```gdscript
var character := SDCharacter.new()
add_child(character)
character.equip_id("HairFront", "HairFront_17_Blunt")
character.equip_id("Upper", "Modern_02_Hoodie_Upper")
character.equip_id("Lower", "Modern_04_Jeans_Lower")
character.equip_id("Shoes", "Shoes_01_Sneaker")
character.set_color("Hair", Color("8cc6e8"))
character.set_expression("Smile")
character.play_motion("Walk")
```

**作为模型。** 在保存页面导出为 GLB。模型包含骨骼和表情(混合形状)。GLB 中不含动作。

## 运行环境

在 Windows 上使用 Godot 4.8 和 Compatibility 渲染器制作并测试。其他版本、渲染器和系统未经测试。

## 文件夹

- `addons/sd_character_builder`：工具本体，项目中只需要它
- `demo`：用脚本给角色换装的小示例
- `tools`：制作部件和动作的脚本，以及检查和截图用的脚本

## 许可证

采用 [SD Character Builder License 1.1](LICENSE.md)。这是自定义许可证，不是 MIT 或 GPL。概要如下：

- 您制作的角色和内置部件可用于商业用途，无需署名。
- 可以把工具作为角色自定义功能放进游戏并提供给玩家，商业游戏和修改了功能的工具也可以。只需署名，无需公开源代码。
- 工具本身不得出售。修改版工具，即功能发生任何变化而不再与原版兼容的工具，也不得进行商业再分发。这是因为我们希望围绕原版工具形成开源生态。

以许可证原文为准，而非此概要。Noto 字体采用 SIL Open Font License 1.1，参见 [Third-Party Notices](Third-Party%20Notices.txt)。
