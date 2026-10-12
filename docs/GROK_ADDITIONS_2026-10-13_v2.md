# Grok 추가 밀작업 v2 (2026-10-13)

## 추가된 새 파일 (기존 파일 더래쓰기 없음)

### data/
- `dialogues_day4_5.json`: 4일차·5일차 대화 (선임 사라짐, 관리자 은폐, 동료 최종, 플레이어 깨달음, 불명 속삭임)
- `anomalies_additional.json`: 추가 이상 현상 5개 (시계 건너뛰, 문 열닫, 사원증 복제, LED 패턴, 인터폰 에코)
- `rules_discovered.json`: 발견 가능한 규칙/메모 4개 (복도 한글, 일지 뒷장, 가짜 메모, 사원증 뒷면)
- `story_flags_additional.json`: 추가 스토리 플래그 5개 (시계 발견, 사원증 발견, 에코 인터폰, 은폐 확인, 마지막 선택)
- `logs_additional.json`: 추가 일지 기록 4개 (3일차 정상, 4일차 자동 수정, 관리자 메모, 5일차 시스템 로그)

### scripts/
- `ExtendedDataLoader.gd`: 기본 + 확장 파일을 머지하는 선택적 로더. DataLoader와 함께 사용 가능.

### 사용 안내
- ExtendedDataLoader를 Autoload에 추가하거나 DataLoader 속에 붙여 사용
- 이상 현상은 day_min, trigger, effect 필드로 후반부 연출 제어 가능
- 발견 규칙은 환경 사물과 연결하여 플레이어가 직접 찾도록 배치

## 다음 가능한 작업
- ExtendedDataLoader를 실제 장면에 연결
- 4일차·5일차 반전 시나리오 구체화
- 인터폰 에코 이벤트 구현

작업자: Grok
날짜: 2026-10-13
