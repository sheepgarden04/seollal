# Grok 추가 밀작업 v3 (2026-10-13)

## 추가된 새 파일 (기존 파일 덮어쓰기 없음)

### data/
- `dialogues_more.json`: 1~3일차 추가 대화 (선임 추가, 동료 평소, 관리자 확인, 플레이어 내적 독백)
- `anomalies_more.json`: 추가 이상 현상 4개 (온도 하강, 사원증 비프, 모니터 반사, 종이 서륽이는 소리)
- `story_flags_more.json`: 추가 스토리 플래그 5개 (종이 소리, 모니터 반사, 규칙 의심, 오래된 사원증, 온도 기록)
- `logs_more.json`: 추가 일지 3개 (온도 메모, 이전 근무자 일지, 관리자 수정)

### scripts/
- `AnomalyTriggerHelper.gd`: 이상 현상 트리거를 게임 상태에 맞게 확인하는 헬퍼 클래스. AnomalyManager와 연결 가능.

### 사용 안내
- ExtendedDataLoader에 이 파일들을 추가로 머지하거나, 별도로 로드
- AnomalyTriggerHelper는 장면에서 상태를 넘겨 호출
- 새 일지는 LogSystem에 연결 가능

## 다음 가능한 작업
- 새 데이터를 실제 장면 트리거에 연결
- 모니터 반사 연출 구현
- 오래된 일지 발견 이벤트

작업자: Grok
날짜: 2026-10-13
