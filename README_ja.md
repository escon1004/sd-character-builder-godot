# SD Character Builder for Godot

[English](README.md) | [한국어](README_ko.md) | [中文](README_zh.md) | **日本語**

Godot 4.8 用の無料 SD(ちび)キャラクター作成ツールです。パーツを組み合わせ、色を変え、体型を調整し、動きを再生して、ゲームで使えます。GDScript で書かれています。

**[AI にインストールを任せる](#インストール)**

![](docs/ja_1_hair.webp)

## 動画

[![SD Character Builder](docs/video.webp)](https://youtu.be/KPIo9FDHXi4)

画像をクリックすると YouTube で見られます(1 分)。動画は Unity 版です。Godot 版の書き出しは GLB のみです。

## 機能

- 60 種類以上の髪パーツと 26 種類の口ひげ・あごひげ、目、眉、口、チーク、耳、角、翼、しっぽ
- 現代、ファンタジー、SF の衣装と、帽子、手袋、靴。時代衣装 76 着(原始時代、ローマ、三国志、中世ヨーロッパ、十字軍、侍、忍者、朝鮮王朝、王室)。帽子をかぶると髪が中に収まります
- 髪、目、肌、服の色をパレットや好きな色に変更
- 体型、首、腕、目、眉、耳、角、髪、翼、しっぽのスライダー。服は体型に合わせて変わります。筋肉も付けられます
- 両手、背中、腰に付ける装備: 剣、槍、弓からライフル、ビームサーベルまで、武器・道具・盾 49 種類。位置、角度、大きさを調整できます
- キャラクターが動くと、髪、動物の耳、しっぽが揺れます
- 表情 7 種類と動き 145 種類(日常と作業 73、戦闘 72)。カスタマイズ画面で動きを選ぶと、合う武器や道具を一時的に持たせます。戦闘の動きは武器を持つ手に合わせて変わります
- キャラクターの保存と読み込み、GLB の書き出し
- 日本語、英語、韓国語、中国語の画面
- ローポリ、単色のトゥーン調またはやわらかいフィギュア調、共通のスケルトン

## スクリーンショット

| | |
|---|---|
| ![](docs/ja_2_hats.webp) | ![](docs/ja_3_eyes.webp) |
| ![](docs/ja_4_ears.webp) | ![](docs/ja_5_body.webp) |
| ![](docs/ja_9_gear.webp) | ![](docs/ja_7_combat.webp) |
| ![](docs/ja_6_motions.webp) | ![](docs/ja_8_save.webp) |

## インストール

自分でダウンロードする必要はありません。Claude Code、Codex(GPT)、Gemini CLI のようにファイルを扱える AI コーディングツールで自分の Godot プロジェクトを開き、次の文を貼り付けてください。

```text
この Godot プロジェクトに SD Character Builder を追加して: https://github.com/escon1004/sd-character-builder-godot

1. リポジトリの README_ja.md、LICENSE.md、"Third-Party Notices.txt" を読んで。スクリプトに危険な部分がないか、私のプロジェクトと衝突しないかを調べて。Godot のバージョン(4.8 用)、レンダラー(Compatibility でテスト済み)、"SD" で始まるクラス名を確認して。何かを変更する前に、結果を教えて。
2. 私のプロジェクトの外の一時フォルダーにリポジトリをクローンして。addons/sd_character_builder だけを私のプロジェクトの同じパスにコピーして。リポジトリの project.godot はコピーせず、私のファイルと設定は確認なしに変更しないで。古いバージョンがすでにある場合は、置き換える前に私が変更した部分があるか教えて。
3. Godot にファイルをインポートさせてから addons/sd_character_builder/customizer/customizer.tscn を実行し、エラーがないか確認して。
4. 何を追加したかと、ライセンスで私が守るべきことを教えて。そのあと、キャラクターを作るだけか、ゲーム内のカスタマイズ機能として使うかを聞いて。
```

プロジェクトフォルダーを開けないチャット画面ではできません。後で更新するときも、同じ方法で頼めます。

## ゲームでキャラクターを使う

**保存したキャラクター。** 保存したキャラクターは `user://Characters` にある JSON ファイルです(プロジェクト > ユーザーデータフォルダーを開く)。ファイルをプロジェクトにコピーし、`SDCharacter` ノードを追加して、`preset` にそのファイルを選びます。

**コードから作る。** パーツ、色、動きの id はすべて `catalog.json` にあります。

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

**視線。** 瞳は形を保ったまま上下左右に自由に動きます。カスタマイズ画面では目のページの **視線 左右** と **視線 上下**、コードでは次のとおりです。

```gdscript
character.look(Vector2(1, 0.5))      # x: 1 = キャラクターの左、y: 1 = 上、(0, 0) = 正面
```

GLB ファイルは常に正面を向きます。

**やわらかい見た目。** 上の **ソフト** ボタンで、トゥーン調とやわらかいフィギュア調を切り替えます。コードでは `character.vinyl = true` です。まとめたキャラクターはまとめたときの見た目のままなので、先に切り替えてください。保存したキャラクターのファイルにこの設定は入りません。

**髪の揺れ。** 長い髪、横髪、結んだ髪、動物の耳、しっぽが体の動きに合わせて揺れます。まとめたキャラクターでも同じです。短い髪とお団子は揺れません。`character.hair_swing = false` でオフにできます。キャラクターを離れた場所へ瞬間移動させたあとは、`character.swing.settle()` を呼ぶとすぐに落ち着きます。テスト用 PC では 1 人につき 1 フレームあたり約 0.1〜0.2 ミリ秒かかるので、大勢を表示するときはオフをおすすめします。

**大勢を表示するとき、スマートフォン向けのとき。** 服を着たキャラクター 1 人の描画回数はおよそ 20〜26 回です。`SDMerger.merge()` は、見た目が同じコピーを 1 つのメッシュとして作り、3〜6 回ほどに減らします。

```gdscript
var merged := SDMerger.merge(character)      # PC で約 35 ミリ秒。読み込み中に呼ぶのがおすすめです
character.queue_free()                       # あとで着替えるなら、消さずに非表示にします
merged.play_motion("Walk")
merged.set_expression("Smile")
```

コピーでもモーション、表情、視線（`look()`）はそのまま使えますが、パーツ、色、スライダーは変更できません。変更するときは、元のキャラクターを直してからもう一度まとめてください。武器などの装備は別のノード（`merged.gear`）で、1 つにつき描画が 1 回増え、しまうこともできます。テスト用 PC で 20 人が歩くとき、描画にかかる CPU 時間は 7.3 ミリ秒から 0.6 ミリ秒に減りました。スマートフォンではまだ計測していません。カスタマイズ画面では、保存タブの **ひとつにまとめる** で効果を確認できます。

**モデルとして使う。** 保存ページで GLB に書き出します。スケルトンと表情(ブレンドシェイプ)が入っています。動きは GLB に含まれません。

## 動作環境

Windows の Godot 4.8、Compatibility レンダラーで制作し、テストしました。ほかのバージョン、レンダラー、OS ではテストしていません。

## フォルダー

- `addons/sd_character_builder`：ツール本体。プロジェクトに必要なのはこれだけです
- `demo`：スクリプトでキャラクターに服を着せる小さな例
- `tools`：パーツと動きを作ったスクリプト、確認と画像用のスクリプト

## ライセンス

[SD Character Builder Community License 1.1](LICENSE.md) に従います。MIT や GPL ではない独自のライセンスです。要点は次のとおりです。

- 作ったキャラクターと内蔵パーツは、クレジットなしで商用利用できます。
- ツールをゲーム内のキャラクターカスタマイズ機能として組み込み、プレイヤーに提供しても問題ありません。商用ゲームでも、機能を変更したツールでも可能です。クレジットの表示だけが必要で、ソースコードの公開は不要です。
- ツール自体の販売はできません。改変版ツール、つまり何らかの機能変更によって元のツールとの互換性が失われたツールも、商用の再配布はできません。元のツールを土台にオープンソースのエコシステムが育ってほしいからです。

機能追加の提案やバグ修正は [Pull Request](https://github.com/escon1004/sd-character-builder-godot/pulls) で受け付けています。

この要約ではなく、ライセンスの原文が適用されます。Noto フォントは SIL Open Font License 1.1 に従います。[Third-Party Notices](Third-Party%20Notices.txt) をご覧ください。
