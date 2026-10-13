# Grok 추가 밑작업 (2026-10-14 v3)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_night12.json`: 2일 선임 CCTV 경고, 4일 자기 목소리 인터폰, 5일 동료 루프 의심, 6일 시스템 0명, 5일 벽 자기 불신
- `anomalies_night12.json`: CCTV 자기 루프, 자기 목소리 전화, 서버룸 빈 발자국, 시간 점프, B-13 빛, 일지 자동 재작성
- `rules_night12.json`: 공식(CCTV 자기 확인 금지, 자기 전화 무시), 사람 규칙(카메라 항상 확인, 목소리 받기), 발견 규칙(자신이 일지, 루프 계속, B-13 활성)
- `story_flags_night12.json`: 자기 CCTV, 자기 전화, 시간 점프, B-13 무시, 일지 재작성, 시스템 0명
- `logs_night12.json`: CCTV 사람, 자기 발신, 시간 조정, 0명 B-13 등 모순 일지

### scripts/
- `Night12ContentHelper.gd`: v12 콘텐츠 로드, 날짜별 대화/이상현상/플래그 필터 헬퍼

### docs/
- 이 파일

## 사용 안내
- 기존 DataLoader, Night11ContentHelper 등과 병행 가능
- Autoload로 등록하거나 장면에서 인스턴스화 후 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- CCTV 자기 루프 연출
- 자기 목소리 인터폰 이벤트
- 시간 점프 UI
- 일지 자동 재작성 에니메이션

작업자: Grok
날짜: 2026-10-14
