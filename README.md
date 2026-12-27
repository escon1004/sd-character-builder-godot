# SD Character Builder for Godot

**English** | [한국어](README_ko.md) | [中文](README_zh.md) | [日本語](README_ja.md)

A free chibi (super deformed) character maker for Godot 4.8. Mix parts, change colors, adjust the body, play motions, and use the character in your game. Written in GDScript.

**[Let your AI install it](#install)**

![](docs/en_1_hair.webp)

## Video

https://github.com/user-attachments/assets/4a74d999-c7e1-43a3-81fc-a583f8a69865

## Features

- 79 hair parts and 26 moustaches and beards, plus eyes, eyebrows, mouths, blush, ears, horns, wings and tails
- Modern, fantasy and sci-fi outfits with hats, gloves and shoes, and 76 period outfits: Stone Age, Rome, Three Kingdoms China, medieval Europe, Crusades, samurai, ninja, Joseon Korea and royalty. 15 post-apocalyptic outfits: desert nomads, signal hunters, ruins couriers, scrap mechanics, gang bosses and more. Hair is tucked in under hats
- Change the colors of hair, eyes, skin and clothes, with a palette or your own color
- Sliders for body shape, neck, arms, eyes, eyebrows, ears, horns, hair, wings and tails. Clothes follow the body. Muscles can be added
- Gear for both hands, the back and the waist: 49 weapons, tools and shields from swords, spears and bows to rifles and beam sabers, with sliders for place, angle and size
- Hair, long beards, animal ears and tails swing when the character moves
- 7 expressions and 149 motions: 73 for everyday life and work, 76 for fights. In the customizer a motion lends the character its weapon or tool, and fight motions follow the hand that holds the weapon
- One button turns any character into a zombie: pale green skin, dead eyes, torn and dirty clothes (no blood), with four zombie motions. A slider wears out the clothes of any character
- Save and load characters, and export them as GLB
- Screen in English, Korean, Chinese and Japanese
- Low poly, flat color toon look or a soft vinyl figure look, one shared skeleton

## Screenshots

| | |
|---|---|
| ![](docs/en_10_outfits.webp) | ![](docs/en_2_hats.webp) |
| ![](docs/en_3_eyes.webp) | ![](docs/en_4_ears.webp) |
| ![](docs/en_5_body.webp) | ![](docs/en_11_zombie.webp) |
| ![](docs/en_9_gear.webp) | ![](docs/en_7_combat.webp) |
| ![](docs/en_6_motions.webp) | ![](docs/en_8_save.webp) |

## Install

You do not need to download anything yourself. Open your Godot project in an AI coding tool that can work with your files, such as Claude Code, Codex (GPT) or Gemini CLI, and paste this:

```text
Add SD Character Builder to this Godot project: https://github.com/escon1004/sd-character-builder-godot

1. Read README.md, LICENSE.md and "Third-Party Notices.txt" in that repository. Check its scripts for anything unsafe and for conflicts with my project: Godot version (made for 4.8), renderer (tested with Compatibility), and class names starting with "SD". Tell me what you find before you change anything.
2. Clone it into a temporary folder outside my project. Copy only addons/sd_character_builder into my project at the same path. Do not copy its project.godot, and do not change my own files or settings without asking. If an older version is already there, tell me about changes I made to it before you replace it.
3. Let Godot import the files, then run addons/sd_character_builder/customizer/customizer.tscn and check that there are no errors.
4. Tell me what you added and what the license asks of me, then ask how I want to use it: only to make characters, or as a customization feature in my game.
```

A chat window that cannot open your project folder is not enough for this. To update later, ask the same way.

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
character.make_zombie()      # make_zombie(false) = back to normal
character.wear = 0.5      # 0 = new clothes, 1 = rags
```

**Where the eyes look.** The irises move freely; their shape stays the same. In the customizer it is **Look sideways** and **Look up/down** under Eyes, in code:

```gdscript
character.look(Vector2(1, 0.5))      # x: 1 = to the left of the character, y: 1 = up; (0, 0) = straight ahead
```

A GLB file always looks straight ahead.

**Soft look.** The **Soft look** button at the top switches between the toon look and a soft vinyl figure; in code it is `character.vinyl = true`. Merge after switching: a merged copy keeps the look it was made with. Saved character files do not store the look.

**Swinging hair.** Long hair, side locks, ponytails, long beards, animal ears and tails follow the movements of the body, also on merged characters. Short hair and buns stay still. `character.hair_swing = false` turns it off. After moving a character somewhere else at once, call `character.swing.settle()` so that the hair hangs still. It takes about 0.1 to 0.2 ms per character and frame on our test PC, so turn it off for large crowds.

**Many characters on screen, or on phones.** A dressed character takes about 20 to 26 draw calls. `SDMerger.merge()` makes a copy of it as one mesh that takes about 3 to 6 and looks the same:

```gdscript
var merged := SDMerger.merge(character)      # about 35 ms on a PC, best done while loading
character.queue_free()                       # or hide it, to change clothes later
merged.play_motion("Walk")
merged.set_expression("Smile")
```

Motions, expressions and `look()` work on the copy, but its parts, colors and sliders can no longer be changed. To change them, use the original character and merge again. Weapons and other gear stay separate nodes (`merged.gear`), one more draw call each, so they can be put away. With 20 walking characters on our test PC, the CPU time for drawing went from 7.3 ms to 0.6 ms. We have not measured it on a phone yet. In the customizer, **Merge into one** in the Save tab shows the effect.

**As a model.** Export as GLB in the Save tab. The model has the skeleton and the expressions as blend shapes. Motions are not in the GLB.

## Requirements

Made and tested with Godot 4.8 and the Compatibility renderer on Windows. Other versions, renderers and systems are not tested.

## Folders

- `addons/sd_character_builder`: the tool, all you need in your project
- `demo`: a small example that dresses a character from a script
- `tools`: scripts that made the parts and motions, and scripts for checks and pictures

## License

[SD Character Builder Community License 1.1](LICENSE.md). This is a custom license, not MIT or GPL. In short:

- You may use the characters you make and the built-in parts commercially, without credit.
- You may put the tool in your game as a character customization feature and offer it to your players, also in commercial games and also with changed features. Just give credit; you do not have to publish your source code.
- The tool itself is not for sale. A modified tool, meaning one whose features were changed so that it is no longer compatible with the original tool, may not be redistributed commercially either. We want an open source ecosystem to grow around the original tool.

Ideas for new features and bug fixes are welcome as [pull requests](https://github.com/escon1004/sd-character-builder-godot/pulls).

The text of the license applies, not this summary. The Noto fonts are under the SIL Open Font License 1.1, see [Third-Party Notices](Third-Party%20Notices.txt).
