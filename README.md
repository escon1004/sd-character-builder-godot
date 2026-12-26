# SD Character Builder (Godot)

Unity용 SD Character Builder의 Godot 4.8판입니다. 코드는 GDScript입니다.

Godot 4.8에서 `project.godot`을 열고 실행하면 꾸미기 화면(`addons/sd_character_builder/customizer/customizer.tscn`)이 나옵니다. 드래그로 돌리고 휠로 확대합니다.

- 머리, 얼굴, 귀, 뿔, 날개, 꼬리, 의상 고르기와 색 바꾸기
- 체형, 눈, 눈썹, 귀, 머리 길이 등 슬라이더 조절
- 표정 7개, 동작 17개
- 캐릭터 저장과 불러오기(`user://Characters`), GLB 내보내기
- 한국어, 영어, 중국어, 일본어

저장한 캐릭터를 게임에서 쓰려면 `SDCharacter` 노드를 만들고 `preset`에 저장한 파일을 넣습니다.

## 폴더

- `addons/sd_character_builder`: 모델, 텍스처, 부품 목록(`catalog.json`), 셰이더, 스크립트
- `demo`: 스크립트로 부품을 입히는 간단한 예
- `tools`: Unity 프로젝트에서 부품을 가져오는 스크립트, 동작 생성, 확인용 스크립트

## Unity에서 부품 다시 가져오기

두 단계를 순서대로 실행합니다. Python(PyYAML)과 Blender 5.3이 필요합니다.

```
python tools/catalog_to_json.py "<Unity>/Assets/CharacterBuilder" addons/sd_character_builder
blender -b --factory-startup -P tools/convert_models.py -- "<Unity>/Assets/CharacterBuilder/Modules" "<이 폴더>/addons/sd_character_builder"
```

## 라이선스

[SD Character Builder License 1.0](LICENSE.md)을 따릅니다([한국어 번역](LICENSE_ko.md)). MIT나 GPL이 아닌 자체 라이선스입니다.

- 만든 캐릭터와 내장 파츠는 상업적으로 써도 됩니다.
- 기능을 수정한 툴은 상용으로 재배포하거나 판매할 수 없습니다.
- Noto 글꼴은 SIL Open Font License 1.1을 따릅니다(`addons/sd_character_builder/fonts`).
