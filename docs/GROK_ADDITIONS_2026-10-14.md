# Grok 추가 밑작업 (2026-10-14)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_night10.json`: 4일 선임 인원 세기 경고, 5일 시스템 혼자 안내, 3일 벽 속삭임, 4일 동료 이름 덮어쓰기
- `anomalies_night10.json`: CCTV 빈 복도+발자국, 급격 추위, 미래 일지, 조명 반대 그림자, 팬 멈춤, 단말기 이름 바뀜
- `rules_night10.json`: 숨겨진 규칙 (천장 카메라 금지, 이름 두 번 금지, 규칙 제공자 불신, 인원 확인 금지, B-13은 당신)
- `story_flags_night10.json`: 추가 플래그 (이름 들음, 미래 일지, 이름 변경, 인원 세기, 이름 두 번, 카메라 발아보기)
- `logs_night10.json`: 당신이 다음 근무자, 인원 0명, B-13 플레이어, 이름 덮어쓰기

### scripts/
- `Night10ContentHelper.gd`: v10 콘텐츠 로드 및 날짜별 필터링 헬퍼

### docs/
- 이 파일

## 사용 안내
- 기존 Night9ContentHelper / DataLoader 등과 병행
- Night10ContentHelper를 Autoload 또는 장면에서 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- CCTV 모순 연출
- 온도 급감 이펙트
- 미래 일지 UI
- 이름 덮어쓰기 테미널 이벤트

작업자: Grok
날짜: 2026-10-14
