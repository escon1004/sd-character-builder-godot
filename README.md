# SD Character Builder for Godot

**English** | [한국어](README_ko.md) | [中文](README_zh.md) | [日本語](README_ja.md)

A free chibi (super deformed) character maker for Godot 4.8. Mix parts, change colors, adjust the body, play motions, and use the character in your game. Written in GDScript.

**[Download the latest release](https://github.com/escon1004/sd-character-builder-godot/releases/latest)**

![](docs/en_1_hair.webp)

## Video

[![SD Character Builder](docs/video.webp)](https://youtu.be/KPIo9FDHXi4)

Click the picture to watch it on YouTube (1 minute). The video shows the Unity version. The Godot version exports GLB only.

## Features

- Over 60 hair parts, plus eyes, eyebrows, mouths, blush, ears, horns, wings and tails
- Modern, fantasy and sci-fi outfits with hats, gloves and shoes. Hair is tucked in under hats
- Change the colors of hair, eyes, skin and clothes, with a palette or your own color
- Sliders for body shape, neck, arms, eyes, eyebrows, ears, horns, hair, wings and tails. Clothes follow the body
- Gear for both hands, the back and the waist: a sword, a shield, a pistol and a rifle, with sliders for place, angle and size
- 7 expressions and 17 motions. Fight motions follow the hand that holds the weapon
- Save and load characters, and export them as GLB
- Screen in English, Korean, Chinese and Japanese
- Low poly, flat color toon look, one shared skeleton

## Screenshots

| | |
|---|---|
| ![](docs/en_2_hats.webp) | ![](docs/en_3_eyes.webp) |
| ![](docs/en_4_ears.webp) | ![](docs/en_5_body.webp) |
| ![](docs/en_9_gear.webp) | ![](docs/en_7_combat.webp) |
| ![](docs/en_6_motions.webp) | ![](docs/en_8_save.webp) |

## Install

1. Download the zip from [Releases](https://github.com/escon1004/sd-character-builder-godot/releases/latest).
2. Unzip it into your project so that the files are in `addons/sd_character_builder`.
3. Open the project in Godot 4.8 and wait for the import to finish.
4. Open `addons/sd_character_builder/customizer/customizer.tscn` and press F6.

You can also clone this repository, open `project.godot` and press F5. Drag turns the character, the wheel zooms.

## Use a character in your game

**A saved character.** Saved characters are JSON files in `user://Characters` (Project > Open User Data Folder). Copy the file into your project, add an `SDCharacter` node and choose the file as its `preset`.

**From code.** The ids of all parts, colors and motions are in `catalog.json`.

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

**As a model.** Export as GLB in the Save tab. The model has the skeleton and the expressions as blend shapes. Motions are not in the GLB.

## Requirements

Made and tested with Godot 4.8 and the Compatibility renderer on Windows. Other versions, renderers and systems are not tested.

## Folders

- `addons/sd_character_builder`: the tool, all you need in your project
- `demo`: a small example that dresses a character from a script
- `tools`: scripts that made the parts and motions, and scripts for checks and pictures

## License

[SD Character Builder License 1.1](LICENSE.md). This is a custom license, not MIT or GPL. In short:

- You may use the characters you make and the built-in parts commercially, without credit.
- You may put the tool in your game as a character customization feature and offer it to your players, also in commercial games and also with changed features. Just give credit; you do not have to publish your source code.
- The tool itself is not for sale. A modified tool, meaning one whose features were changed so that it is no longer compatible with the original tool, may not be redistributed commercially either. We want an open source ecosystem to grow around the original tool.

The text of the license applies, not this summary. The Noto fonts are under the SIL Open Font License 1.1, see [Third-Party Notices](Third-Party%20Notices.txt).
