# Autoload 설정 가이드

Godot에서 프로젝트를 열 후 다음을 Autoload로 등록하세요.

## 등록 목록

| 이름 | 경로 |
|------|------|
| RuleManager | res://scripts/RuleManager.gd |
| AnomalyManager | res://scripts/AnomalyManager.gd |
| GameProgress | res://scripts/GameProgress.gd |
| LogSystem | res://scripts/LogSystem.gd |
| IntercomSystem | res://scripts/IntercomSystem.gd |
| DialogueManager | res://scripts/DialogueManager.gd |

## 설정 방법
1. Project > Project Settings > Autoload
2. 각 스크립트를 추가
3. 위 이름으로 설정

## 사용
```gdscript
var rules = get_node("/root/RuleManager")
rules.add_person_rule("test", "테스트 규칙", "NPC")
```
