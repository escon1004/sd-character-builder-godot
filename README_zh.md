# SD Character Builder for Godot

[English](README.md) | [한국어](README_ko.md) | **中文** | [日本語](README_ja.md)

适用于 Godot 4.8 的免费 Q 版(SD)角色制作工具。可以组合部件、更换颜色、调整体型、播放动作，并在游戏中使用角色。使用 GDScript 编写。

**[让 AI 来安装](#安装)**

![](docs/zh_1_hair.webp)

## 视频

https://github.com/user-attachments/assets/4a74d999-c7e1-43a3-81fc-a583f8a69865

## 功能

- 79 种头发部件和 26 种胡须，以及眼睛、眉毛、嘴、腮红、耳朵、角、翅膀和尾巴
- 现代、奇幻和科幻服装，以及帽子、手套和鞋子。另有 76 套历史服装：原始时代、罗马、三国、中世纪欧洲、十字军、武士、忍者、朝鲜王朝和王室。还有 15 套末日废土服装：沙漠游牧民、信号猎人、废墟快递员、废铁机械师、帮派头目等。戴帽时头发会自动收进帽内
- 用调色板或自定义颜色更改头发、眼睛、皮肤和服装的颜色
- 可用滑块调整体型、脖子、手臂、眼睛、眉毛、耳朵、角、头发、翅膀和尾巴。服装会随体型变化。还可以添加肌肉线条
- 可装备在双手、背部和腰部的 49 种武器、工具和盾牌，从剑、长枪、弓到步枪和光束军刀，可调整位置、角度和大小
- 角色移动时，头发、动物耳朵和尾巴会随之摆动
- 7 种表情和 149 种动作（日常和工作 73 种，战斗 76 种）。在自定义界面选择动作时，角色会临时拿起对应的武器或工具；战斗动作会随持武器的手变化
- 一键把任何角色变成僵尸：苍白的绿色皮肤、呆滞的眼睛、破烂弄脏的衣服（没有血），并附带 4 种僵尸动作。衣服的破旧程度可用滑块调整，适用于任何角色
- 保存和读取角色，导出为 GLB
- 界面支持中文、英语、韩语和日语
- 低多边形、纯色卡通风格或柔和的手办质感，共用一套骨骼

## 截图

| | |
|---|---|
| ![](docs/zh_10_outfits.webp) | ![](docs/zh_2_hats.webp) |
| ![](docs/zh_3_eyes.webp) | ![](docs/zh_4_ears.webp) |
| ![](docs/zh_5_body.webp) | ![](docs/zh_11_zombie.webp) |
| ![](docs/zh_9_gear.webp) | ![](docs/zh_7_combat.webp) |
| ![](docs/zh_6_motions.webp) | ![](docs/zh_8_save.webp) |

## 安装

无需自己下载。请在能够处理文件的 AI 编程工具(如 Claude Code、Codex(GPT)或 Gemini CLI)中打开您的 Godot 项目，然后粘贴以下内容：

```text
请把 SD Character Builder 添加到这个 Godot 项目中：https://github.com/escon1004/sd-character-builder-godot

1. 阅读该仓库的 README_zh.md、LICENSE.md 和 "Third-Party Notices.txt"。检查脚本是否有不安全的内容，以及是否与我的项目冲突：Godot 版本(为 4.8 制作)、渲染器(在 Compatibility 下测试)、以 "SD" 开头的类名。在做任何更改之前，先告诉我检查结果。
2. 把仓库克隆到我的项目之外的临时文件夹。只把 addons/sd_character_builder 复制到我的项目的相同路径。不要复制仓库的 project.godot，未经询问不要更改我的文件和设置。如果已有旧版本，替换之前先告诉我其中是否有我改过的地方。
3. 让 Godot 导入文件，然后运行 addons/sd_character_builder/customizer/customizer.tscn，确认没有错误。
4. 告诉我添加了什么，以及许可证要求我遵守什么。然后问我想怎么用：只制作角色，还是作为游戏内的自定义功能。
```

无法打开项目文件夹的聊天窗口不能完成这项工作。以后更新时也可以用同样的方法。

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
character.make_zombie()      # make_zombie(false) = 恢复原样
character.wear = 0.5      # 衣服破旧程度：0 = 新，1 = 破烂
```

**视线。** 瞳孔可以上下左右自由移动，形状保持不变。在自定义界面中是眼睛页的 **视线左右** 和 **视线上下**，代码如下：

```gdscript
character.look(Vector2(1, 0.5))      # x：1 = 角色的左侧，y：1 = 上，(0, 0) = 正前方
```

GLB 文件始终看向正前方。

**柔和质感。** 用上方的 **柔和质感** 按钮在卡通风格和柔和的手办质感之间切换，代码中为 `character.vinyl = true`。合并后的角色保持合并时的外观，请先切换再合并。保存的角色文件不包含此设置。

**头发摆动。** 长发、侧发、扎起的头发、动物耳朵和尾巴会随身体动作摆动，合并后的角色也一样。短发和丸子头不会摆动。用 `character.hair_swing = false` 可以关闭。把角色瞬间移动到别处后，调用 `character.swing.settle()` 可让头发立即静止。在我们的测试电脑上，每个角色每帧约需 0.1 到 0.2 毫秒，因此角色很多时建议关闭。

**多个角色同屏或手机游戏。** 一个穿好衣服的角色大约需要 20 到 26 次绘制。`SDMerger.merge()` 会生成一个外观相同、合并为单个网格的副本，只需大约 3 到 6 次：

```gdscript
var merged := SDMerger.merge(character)      # 在电脑上约 35 毫秒，建议在加载时调用
character.queue_free()                       # 如果以后要换装，请改为隐藏
merged.play_motion("Walk")
merged.set_expression("Smile")
```

副本可以照常使用动作、表情和视线（`look()`），但不能再更改部件、颜色和滑块。需要更改时，请修改原角色后重新合并。武器等装备是单独的节点（`merged.gear`），每件多一次绘制，可以随时收起。在我们的测试电脑上，20 个行走的角色用于绘制的 CPU 时间从 7.3 毫秒降到 0.6 毫秒。尚未在手机上测量。在自定义界面中，可以用保存页的 **合并为一体** 查看效果。

**作为模型。** 在保存页面导出为 GLB。模型包含骨骼和表情(混合形状)。GLB 中不含动作。

## 运行环境

在 Windows 上使用 Godot 4.8 和 Compatibility 渲染器制作并测试。其他版本、渲染器和系统未经测试。

## 文件夹

- `addons/sd_character_builder`：工具本体，项目中只需要它
- `demo`：用脚本给角色换装的小示例
- `tools`：制作部件和动作的脚本，以及检查和截图用的脚本

## 许可证

采用 [SD Character Builder Community License 1.1](LICENSE.md)。这是自定义许可证，不是 MIT 或 GPL。概要如下：

- 您制作的角色和内置部件可用于商业用途，无需署名。
- 可以把工具作为角色自定义功能放进游戏并提供给玩家，商业游戏和修改了功能的工具也可以。只需署名，无需公开源代码。
- 工具本身不得出售。修改版工具，即功能发生任何变化而不再与原版兼容的工具，也不得进行商业再分发。这是因为我们希望围绕原版工具形成开源生态。

欢迎通过 [Pull Request](https://github.com/escon1004/sd-character-builder-godot/pulls) 提交新功能建议和错误修复。

以许可证原文为准，而非此概要。Noto 字体采用 SIL Open Font License 1.1，参见 [Third-Party Notices](Third-Party%20Notices.txt)。
