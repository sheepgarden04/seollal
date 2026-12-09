# Grok 추가 밑작업 v7 (2026-10-13)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_supplement.json`: 인터폰 속삭임, 선임 에코, 시스템 모순, 최종 경고 대화 (2~5일차)
- `anomalies_supplement.json`: 시계 건너뛴, 일지 이름 삭제, B-13 문 열림, 잘못된 반사, 자신 목소리, 서버 소음 단어
- `rules_supplement.json`: 숨겨진 규칙 (일지 수정 금지, 눈 감기, 인원 세기, 이름 부르기 금지)
- `story_flags_supplement.json`: 보충 플래그 (이름, 시계, 일지 삭제, B-13 문, 반사, 일지 거부)
- `logs_supplement.json`: 자동 이름 삭제, 이전 근무자 경고, 플레이어 수정 시도, 시스템 인원 0명

### scripts/
- `SupplementContentHelper.gd`: 보충 콘텐츠 로드 및 날짜별 필터링 헬퍼

## 사용 안내
- 기존 DataLoader / MidContentHelper / LateContentHelper / FinalContentHelper와 별도로 사용
- 2~5일차 장면에서 SupplementContentHelper 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- 시계 건너뛰 연출 구현
- 일지 자동 삭제 로직 연결
- B-13 문 상태 관리
- 자신 목소리 인터폰 트리거

작업자: Grok
날짜: 2026-10-13
