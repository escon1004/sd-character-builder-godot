# SD Character Builder for Godot

[English](README.md) | **한국어** | [中文](README_zh.md) | [日本語](README_ja.md)

Godot 4.8용 무료 SD(치비) 캐릭터 제작 툴입니다. 파츠를 섞고, 색을 바꾸고, 체형을 조절하고, 동작을 재생해 게임에 쓸 수 있습니다. GDScript로 만들었습니다.

**[AI에게 설치 맡기기](#설치)**

![](docs/ko_1_hair.webp)

## 영상

https://github.com/user-attachments/assets/4a74d999-c7e1-43a3-81fc-a583f8a69865

## 기능

- 머리 파츠 79개, 콧수염과 턱수염 26개, 눈, 눈썹, 입, 홍조, 귀, 뿔, 날개, 꼬리
- 현대, 판타지, SF 의상과 모자, 장갑, 신발. 시대 의상 76벌(원시시대, 로마, 삼국지, 중세 유럽, 십자군, 사무라이, 닌자, 조선, 왕실). 포스트 아포칼립스 의상 15벌(사막 유목민, 신호 사냥꾼, 폐허 배달꾼, 고철 정비사, 무리의 두목 등). 모자를 쓰면 머리카락이 안으로 정리됩니다
- 머리카락, 눈, 피부, 옷의 색을 팔레트나 원하는 색으로 변경
- 체형, 목, 팔, 눈, 눈썹, 귀, 뿔, 머리카락, 날개, 꼬리 슬라이더. 옷이 체형을 따라갑니다. 근육도 넣을 수 있습니다
- 양손, 등, 허리에 다는 장비: 검, 창, 활부터 라이플, 빔 세이버까지 무기·도구·방패 49개. 위치, 각도, 크기를 조절할 수 있습니다
- 캐릭터가 움직이면 머리카락, 긴 수염, 동물 귀, 꼬리가 따라 흔들립니다
- 표정 7개, 동작 149개(생활과 작업 73개, 전투 76개). 꾸미기 화면에서 동작을 고르면 맞는 무기나 도구를 잠시 쥐여 주고, 전투 동작은 무기를 든 손에 맞춰 바뀝니다
- 버튼 하나로 좀비 만들기: 창백한 초록 피부, 풀린 눈, 찢어지고 때 묻은 옷(피는 없음), 좀비 동작 4개. 옷이 헤진 정도는 어떤 캐릭터든 슬라이더로 조절합니다
- 캐릭터 저장과 불러오기, GLB 내보내기
- 한국어, 영어, 중국어, 일본어 화면
- 로우폴리, 단색 툰 스타일 또는 부드러운 피규어 느낌, 공용 뼈대 하나

## 스크린샷

| | |
|---|---|
| ![](docs/ko_10_outfits.webp) | ![](docs/ko_2_hats.webp) |
| ![](docs/ko_3_eyes.webp) | ![](docs/ko_4_ears.webp) |
| ![](docs/ko_5_body.webp) | ![](docs/ko_11_zombie.webp) |
| ![](docs/ko_9_gear.webp) | ![](docs/ko_7_combat.webp) |
| ![](docs/ko_6_motions.webp) | ![](docs/ko_8_save.webp) |

## 설치

직접 내려받을 필요가 없습니다. Claude Code, Codex(GPT), Gemini CLI처럼 파일을 다룰 수 있는 AI 코딩 도구에서 자신의 Godot 프로젝트를 열고 아래 글을 붙여 넣으세요.

```text
이 Godot 프로젝트에 SD Character Builder를 넣어 줘: https://github.com/escon1004/sd-character-builder-godot

1. 저장소의 README_ko.md, LICENSE_ko.md, "Third-Party Notices.txt"를 읽어. 스크립트에 위험한 부분이 없는지, 내 프로젝트와 충돌하지 않는지 검사해. Godot 버전(4.8용), 렌더러(Compatibility에서 시험함), "SD"로 시작하는 클래스 이름을 확인해. 무엇이든 바꾸기 전에 결과를 먼저 알려 줘.
2. 내 프로젝트 밖의 임시 폴더에 저장소를 클론해. addons/sd_character_builder만 내 프로젝트의 같은 경로로 복사해. 저장소의 project.godot은 복사하지 말고, 내 파일과 설정은 묻지 않고 바꾸지 마. 이전 버전이 이미 있으면 바꾸기 전에 내가 고친 부분이 있는지 알려 줘.
3. Godot이 파일을 가져오게 한 뒤 addons/sd_character_builder/customizer/customizer.tscn을 실행해서 오류가 없는지 확인해.
4. 무엇을 추가했는지와 라이선스에서 내가 지켜야 할 것을 알려 줘. 그다음 캐릭터만 만들지, 게임 내 커스터마이즈 기능으로 넣을지 물어봐.
```

프로젝트 폴더를 열 수 없는 채팅창에서는 할 수 없습니다. 나중에 업데이트할 때도 같은 방법으로 부탁하면 됩니다.

## 게임에서 캐릭터 쓰기

**저장한 캐릭터.** 저장한 캐릭터는 `user://Characters`의 JSON 파일입니다(프로젝트 > 사용자 데이터 폴더 열기). 파일을 프로젝트에 복사하고, `SDCharacter` 노드를 추가한 뒤 `preset`에 그 파일을 고릅니다.

**코드로 만들기.** 파츠, 색, 동작의 id는 모두 `catalog.json`에 있습니다.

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
character.make_zombie()      # make_zombie(false) = 원래대로
character.wear = 0.5      # 옷이 헤진 정도: 0 = 새 옷, 1 = 누더기
```

**시선.** 눈동자는 모양을 그대로 유지한 채 상하좌우로 자유롭게 움직입니다. 꾸미기 화면에서는 눈 탭의 **눈동자 좌우**, **눈동자 위아래**이고, 코드로는 이렇게 씁니다.

```gdscript
character.look(Vector2(1, 0.5))      # x: 1 = 캐릭터의 왼쪽, y: 1 = 위, (0, 0) = 정면
```

GLB 파일은 언제나 정면을 봅니다.

**부드러운 느낌.** 위쪽의 **부드럽게** 버튼으로 툰 스타일과 부드러운 피규어 느낌을 바꿉니다. 코드에서는 `character.vinyl = true`입니다. 합친 캐릭터는 합칠 때의 느낌을 그대로 가지므로, 먼저 바꾼 다음 합치세요. 저장한 캐릭터 파일에는 이 설정이 들어가지 않습니다.

**머리카락 흔들림.** 긴 머리, 옆머리, 묶은 머리, 동물 귀, 꼬리가 몸의 움직임을 따라 흔들립니다. 합친 캐릭터에서도 그대로 됩니다. 짧은 머리와 올림머리는 흔들리지 않습니다. `character.hair_swing = false`로 끕니다. 캐릭터를 먼 곳으로 순간 이동시킨 뒤에는 `character.swing.settle()`을 부르면 바로 가라앉습니다. 시험한 PC에서 한 명당 한 프레임에 0.1~0.2ms쯤 걸리므로, 많은 인원이 나올 때는 끄는 것이 좋습니다.

**여러 명이 나오거나 모바일 게임이라면.** 옷을 입은 캐릭터 하나는 그리기 횟수가 20~26번쯤 됩니다. `SDMerger.merge()`는 모습이 똑같은 복사본을 메시 하나로 만들어 3~6번쯤으로 줄입니다.

```gdscript
var merged := SDMerger.merge(character)      # PC에서 약 35ms, 로딩 중에 부르는 것이 좋습니다
character.queue_free()                       # 나중에 옷을 바꾸려면 지우지 말고 숨기세요
merged.play_motion("Walk")
merged.set_expression("Smile")
```

합친 캐릭터도 동작, 표정, 시선(`look()`)은 그대로 쓸 수 있지만 부품, 색, 슬라이더는 바꿀 수 없습니다. 바꾸려면 원본 캐릭터를 고친 뒤 다시 합치세요. 무기 같은 장비는 따로 떼어 둔 노드(`merged.gear`)라서 하나마다 그리기가 한 번 늘고, 넣었다 뺐다 할 수 있습니다. 시험한 PC에서 20명이 걸을 때 그리기에 드는 CPU 시간이 7.3ms에서 0.6ms로 줄었습니다. 휴대폰에서는 아직 재지 않았습니다. 꾸미기 화면에서는 저장 탭의 **하나로 합치기**로 효과를 볼 수 있습니다.

**모델 파일.** 저장 탭에서 GLB로 내보냅니다. 뼈대와 표정(블렌드 셰이프)이 들어 있습니다. 동작은 GLB에 들어 있지 않습니다.

## 필요한 환경

Windows의 Godot 4.8, Compatibility 렌더러에서 만들고 시험했습니다. 다른 버전, 렌더러, 운영체제에서는 시험하지 않았습니다.

## 폴더

- `addons/sd_character_builder`: 툴 본체. 프로젝트에는 이것만 있으면 됩니다
- `demo`: 스크립트로 캐릭터에 옷을 입히는 작은 예제
- `tools`: 파츠와 동작을 만든 스크립트, 확인과 그림용 스크립트

## 라이선스

[SD Character Builder Community License 1.1](LICENSE.md)([한국어 번역](LICENSE_ko.md))을 따릅니다. MIT나 GPL이 아닌 자체 라이선스입니다. 요약하면 다음과 같습니다.

- 만든 캐릭터와 내장 파츠는 출처 표기 없이 상업적으로 써도 됩니다.
- 툴을 게임 내 커스터마이즈 기능으로 넣어 유저에게 제공하는 것은 아무 문제가 없습니다. 상업적인 게임도 되고, 기능을 수정한 툴도 됩니다. 출처만 표기하면 되고 소스 코드는 공개하지 않아도 됩니다.
- 툴 자체를 파는 것은 안 됩니다. 수정한 툴, 곧 어떤 식으로든 기능이 바뀌어 원본 툴과 호환이 깨진 툴도 상업적으로 재배포할 수 없습니다. 원본 툴을 바탕으로 오픈소스 생태계가 만들어지기를 바라기 때문입니다.

기능 추가 제안이나 버그 수정은 [PR(Pull Request)](https://github.com/escon1004/sd-character-builder-godot/pulls)로 받습니다.

이 요약이 아니라 라이선스 원문이 적용됩니다. Noto 글꼴은 SIL Open Font License 1.1을 따릅니다. [Third-Party Notices](Third-Party%20Notices.txt)를 참고하세요.
