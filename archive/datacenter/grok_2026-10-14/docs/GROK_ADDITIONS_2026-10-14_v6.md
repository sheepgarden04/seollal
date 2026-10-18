# Grok 추가 밑작업 (2026-10-14 v6)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_night16.json`: 10일 시스템 최종 삭제/선택, 기록 자신 대화, 선임 마지막, 인터폰 최후 호출, 벽 선택 메시지
- `anomalies_night16.json`: 기록 삭제 시작, 거울 기록 자신, B-13 음성 통합, 일지 자동 삭제, CCTV 빈 자리, 이름 빈 공백
- `rules_night16.json`: 공식(완료 또는 삭제, 루프 금지), 사람 규칙(삭제/유지), 발견 규칙(너는 일지, 선택 종료, 다음 시작)
- `story_flags_night16.json`: 삭제 목격, 기록 시각화, 음성 통합, 일지 삭제, CCTV 접근, 이름 소멸
- `logs_night16.json`: 삭제 시도, 선택 대기, 음성 통합, 다음 초기화 등 모순 일지

### scripts/
- `Night16ContentHelper.gd`: v16 콘텐츠 로드, 날짜별 대화/이상현상/플래그 필터 헬퍼

### docs/
- 이 파일

## 사용 안내
- 기존 DataLoader, Night15ContentHelper 등과 병행 가능
- Autoload로 등록하거나 장면에서 인스턴스화 후 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- 10일 기록 삭제 연출
- 마지막 선택 이벤트 (UI 선택)
- 이름 빈 공백 애니메이션
- B-13 음성 통합 음향

작업자: Grok
날짜: 2026-10-14
