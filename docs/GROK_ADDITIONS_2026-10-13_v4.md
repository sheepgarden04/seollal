# Grok 추가 밀작업 v4 (2026-10-13)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_late.json`: 4~5일차 추가 대화 (선임 에코, 동료 속삭임, 플레이어 내적 독백, 관리자 최종)
- `anomalies_late.json`: 후반 이상 현상 4개 (복도 길이 변화, 서버 목소리, 시간 스킵, B-13 존재감)
- `rules_more.json`: 추가 사람/발견 규칙 (이상 무시, 모든 기록, 시간 경고, B-13 안전 페이크, 혼자 경고)
- `story_flags_late.json`: 후반 스토리 플래그 5개 (복도 변화, 서버 목소리, 시간 스킵, B-13 존재, 혼자 깨달음)
- `logs_late.json`: 후반 일지 3개 (플레이어 복도 기록, 시스템 수정, 마지막 근무자 메모)

### scripts/
- `LateContentHelper.gd`: 날짜별 후반 대화/이상 현상 필터링 및 로드 헬퍼. GameProgress와 연결 가능.

### 사용 안내
- ExtendedDataLoader에 추가 머지하거나 LateContentHelper를 별도 사용
- 후반 장면에서 날짜 확인 후 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- 날짜별 트리거에 LateContentHelper 연결
- B-13 존재감 연출 구현
- 시간 스킵 이벤트 추가

작업자: Grok
날짜: 2026-10-13
