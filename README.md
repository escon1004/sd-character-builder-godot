# SD Character Builder (Godot)

Unity용 SD Character Builder를 Godot 4.8로 옮기는 프로젝트입니다. 코드는 GDScript입니다.

Godot 4.8에서 `project.godot`을 열고 실행하면 `demo/first_look.tscn`이 나옵니다. 드래그로 돌리고 휠로 확대합니다.

## 폴더

- `addons/sd_character_builder`: 모델, 텍스처, 부품 목록(`catalog.json`), 셰이더, 스크립트
- `demo`: 시험 장면
- `tools`: Unity 프로젝트에서 부품을 가져오는 스크립트와 확인용 그림 스크립트

## Unity에서 부품 다시 가져오기

두 단계를 순서대로 실행합니다. Python(PyYAML)과 Blender 5.3이 필요합니다.

```
python tools/catalog_to_json.py "<Unity>/Assets/CharacterBuilder" addons/sd_character_builder
blender -b --factory-startup -P tools/convert_models.py -- "<Unity>/Assets/CharacterBuilder/Modules" "<이 폴더>/addons/sd_character_builder"
```

## 라이선스

아직 정하지 않았습니다. Noto 글꼴은 SIL Open Font License 1.1을 따릅니다(`addons/sd_character_builder/fonts`).
