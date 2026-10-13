# Grok 추가 밑작업 v8 (2026-10-13)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_extra.json`: 1일 늘은 인터폰, 4일 선임 에코, 5일 단말기 자신 점검, 3일 벽 속삭임
- `anomalies_extra.json`: 사원증 이름 바뀜, 래크 라벨 B-13, 자신 리듬 발자국, 온도 하강, 미래 일지, 그림자 방향 이상
- `rules_extra.json`: 숨겨진 규칙 (인원 세기 금지, 5일 새 일지 금지, 조명 꺼기 금지, 자신 이름 답 금지)
- `story_flags_extra.json`: 추가 플래그 (이름 들음, 사원증, 래크, 미래 기록, 그림자, 일지 거부)
- `logs_extra.json`: 자신이 다음 근무자, 미래 기록, 인원 0명, 이름 덮어쓰기

### scripts/
- `ExtraContentHelper.gd`: 추가 콘텐츠 로드 및 날짜별 필터링 헬퍼

### docs/
- 이 파일

## 사용 안내
- 기존 DataLoader / SupplementContentHelper 등과 병행
- ExtraContentHelper를 Autoload 또는 장면에서 호출
- 새 규칙은 RuleManager에 추가 로드 가능

## 다음 가능한 작업
- 사원증 이름 변경 연출
- 래크 라벨 동적 변경
- 미래 일지 표시 로직
- 그림자 이상 효과

작업자: Grok
날짜: 2026-10-13
