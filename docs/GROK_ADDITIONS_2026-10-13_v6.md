# Grok 추가 밑작업 v6 (2026-10-13)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_mid.json`: 4~5일차 불명 목소리, 선임 에코, 시스템 알림
- `anomalies_mid.json`: 온도 하락, 고스트 타이핑, 잘못된 반사, 일지 자동 수정, 인터폰 속삭임
- `rules_mid.json`: 숨겨진 규칙 (빈 벽, 일지 함정, 혼자 있기)
- `story_flags_mid.json`: 중반 플래그 (목소리, 반사, 일지 수정, 온도, 인원 불일치)
- `logs_mid.json`: 자동 기록 모순, 이전 근무자 경고, 플레이어 기록 자동 수정

### scripts/
- `MidContentHelper.gd`: 중반 콘텐츠 로드 및 날짜/강도별 필터링 헬퍼

## 사용 안내
- 기존 DataLoader / ExtendedDataLoader / LateContentHelper / FinalContentHelper와 별도로 사용
- 4~5일차 장면에서 MidContentHelper 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- 반사/온도 연출 구현
- 일지 자동 수정 로직 연결
- 불명 목소리 트리거 및 에코 연출

작업자: Grok
날짜: 2026-10-13
