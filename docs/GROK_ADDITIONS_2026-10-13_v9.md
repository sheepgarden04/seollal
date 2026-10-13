# Grok 추가 밑작업 v9 (2026-10-13)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_night9.json`: 4일 선임 에코, 5일 단말기 자기 점검, 3일 벽 속삭임, 4일 동료 사라짐
- `anomalies_night9.json`: 거울 다른 얼굴, 문 자체 열림, 시계 건너뛰, 피 묻은 사원증, 자기 목소리 인터폰, 빈 서버실
- `rules_night9.json`: 숨겨진 규칙 (인원 세기 금지, 5일 새 일지 금지, 조명 끄기 금지, 자기 이름 답 금지, B-13은 너)
- `story_flags_night9.json`: 추가 플래그 (이름 들음, 피 사원증, 거울, 시계, 빈 방, 자기 목소리)
- `logs_night9.json`: 자기가 다음 근무자, 인원 0명, 미래 기록, B-13 플레이어, 이름 덮어쓰기

### scripts/
- `Night9ContentHelper.gd`: v9 콘텐츠 로드 및 날짜별 필터링 헬퍼

### docs/
- 이 파일

## 사용 안내
- 기존 ExtraContentHelper / DataLoader 등과 병행
- Night9ContentHelper를 Autoload 또는 장면에서 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- 거울 연출 구현
- 시계 건너뛰 이펙트
- 자기 목소리 인터폰 연출
- 피 묻은 사원증 이벤트

작업자: Grok
날짜: 2026-10-13
