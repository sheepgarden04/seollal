# 저장소 정리 내역 (2026-10-18, Claude Code)

노션 메인 페이지 「Claude Code에서 시작할 때」 요청: 데이터센터용 코드 중 재사용할 것(상호작용, 트리거 구역, 상태 머신 패턴, 저장 안전 원칙)과 정리할 것을 나눈다. 아무것도 삭제하지 않았다. 옮긴 파일은 git 기록에도 그대로 있다.

## 재사용

| 데이터센터 때 | 설날 프로토타입에서 |
|---|---|
| `player_interact.gd` (레이캐스트 + Metadata `interact_id`, 연결 누락 방어) | `systems/player_interact.gd` 그대로 + 안내 문구 id(`interact_label_id`) |
| `trigger_zone.gd` (Area3D, 그룹 player) | `systems/trigger_zone.gd` 그대로 |
| `player.gd` (WASD + iPad 터치 이동·시점) | `systems/player.gd` + 앉기(이동만 막기) |
| 상태 머신 패턴 (바로 다음 상태로만, 토큰으로 오래된 대기 무효화, 디버그 건너뛰기) | `scenes/day1_evening.gd` |
| GameProgress 저장 안전 원칙 (검증 후 반영, 손상 파일 자동 덮어쓰기 금지, 임시 파일 후 교체) | `autoload/game_progress.gd` (스키마는 설날용 `version/day/flags/notebook`으로 새로 짰다) |

## 보관 (`archive/`, Godot은 `.gdignore` 때문에 읽지 않는다)

| 위치 | 내용 | 이유 |
|---|---|---|
| `archive/datacenter/grok_drafts_2026-10-13/` | Grok이 만든 데이터센터 스크립트·문서와 원본 데이터 47개 | 콘셉트 전환 |
| `archive/datacenter/grok_2026-10-14/` | night10~16 데이터·헬퍼 스크립트·문서 | 콘셉트 전환 |
| `archive/datacenter/claude_wip_2026-10-13/` | Claude가 데이터센터용으로 통합한 데이터, 3·4일차 컨트롤러, 저장 초안 | 콘셉트 전환 |
| `archive/datacenter/*.md` | DESIGN, STORY_FLOW, NEXT_STEPS, PROJECT_STATUS | 콘셉트 전환 |
| `archive/seollal_grok_proto_2026-10-14/` | Grok의 설날 초안 데이터(rules/anomalies/dialogues/logs_proto) | 노션 「프로토타입 대본 — 1일차 저녁」과 규칙 문구·구성이 다르다(예: 이장의 「집마다 가지 말라는 집」, 할머니 「메모」 재열람). 사용자 원안·대본을 우선했다. 쓸 만한 문장이 있으면 사용자 검토 후 `data/lines_ko.json`으로 옮긴다. Grok이 지적한 오탈자(물지→묻지 등)는 이 보관본에는 고치지 않았다. |

## 확인된 사실 / 추측 구분

- 확인: Godot 4.7.2 헤드리스로 임포트·씬 생성·자동 테스트 398개 통과. iPad Xogot(4.7.2)에서 실행 확인(2026-10-19). 가상 디스플레이(OpenGL 호환 렌더러)로 장면 스크린샷을 찍어 한글 자막과 배치를 눈으로 확인했다.
- 미확인: 실제 플레이 감각(무서운지), 1일차 전체를 iPad에서 끝까지 해 본 결과.
