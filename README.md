# Seollal (working title)

A first-person rules horror game set in a Korean countryside village at Lunar New Year (Seollal), 2004. Built in Godot 4.7, developed mainly on iPad (Xogot).

You spend the holiday at your grandmother's house. The house and the village have rules: notes in your grandparents' handwriting, and warnings from your grandmother and the village head. Some of them contradict each other, and some contradict what you see. Only you can see your late grandfather, your friend disappears overnight, and the village is preparing a *gut* (shamanic rite) that needs an offering.

**Status:** the full story can be played start to finish in a prototype (opening, three days, three endings), with placeholder art, sound and dialogue. 1,006 headless tests run in CI. Screenshots: [`docs/screenshots/`](docs/screenshots/).

| | |
| --- | --- |
| ![Dinner on day 1](docs/screenshots/01_dinner.png) | ![Grandpa in the kitchen](docs/screenshots/02_kitchen_grandpa.png) |
| ![A figure on the mountain path](docs/screenshots/06_mountain_figure.png) | ![The photo on the phone](docs/screenshots/08_phone_photo.png) |

## How it is built: one developer, three AIs

I write the story and make every decision. Three AI collaborators work through a shared Notion workspace, where they hand work to each other and leave proposals for my review.

- **Grok:** created this repository and drafted the first Seollal data set (rules, anomalies, a data loader), now kept in `archive/`. Wrote the storyboard (v0.1–v0.2) and the Godot implementation plan (scene tree, shaders, milestones). Since late November it has run near-daily sessions on its own: designing new anomalies, drafting temporary rule text, checking asset licences and reviewing the code.
- **Claude:** implemented most of the playable prototype in this repository from the shared plans.
- **GPT:** second opinions and design review.

Full log with dates: [docs/BUILT_WITH_GROK.md](docs/BUILT_WITH_GROK.md).

AI output stays marked as a proposal until I approve it. All dialogue in the build is temporary; the final text will be mine.

---

# 설날 규칙 괴담 (가제)

2004년 설날, 할머니 댁과 시골 마을을 배경으로 한 1인칭 규칙 괴담 공포 게임. Godot 4.7 (iPad Xogot과 같은 버전).

> 2026-10-13 콘셉트 전환: 데이터센터 야간 근무 → 설날 할머니 댁. 데이터센터 시절의 코드·데이터는 지우지 않고 `archive/`에 보관했다.
> 기획의 기준은 노션 「설날 규칙 괴담 게임 (가제)」이다. 특히 「스토리 원안 (사용자)」이 가장 우선한다.

## 지금 상태

- **만들어진 것**: 1일차 전체 데모 흐름
  - 「오프닝」: 차 안(뒷좌석, 바라보기 대사, 핸드폰 신호 안 잡힘) → 마을 입구 장승 앞에서 이장이 차창 너머로 규칙 3개 → 할머니 댁 대문 앞에서 내려 할머니·할아버지와 인사("어서 와" / "네, 오랜만이에요") → 마당에 들어서면 저녁
  - 「1일차 저녁」(노션 「프로토타입 대본 — 1일차 저녁」 장면 1~4): 저녁 식사(앉아서 1.5초 바라보면 그 사람 대사) → 부엌에서 할아버지와 둘만(고개 훽) → 할머니의 규칙 → 골목의 방울 소리 선택 → 「1일차 밤」
  - 「1일차 밤 ~ 2일차 아침」 데모 엔딩(사용자 원안, 확정): 친구가 새벽에 화장실을 두 번 → 아침에 친구가 없다 → 그 시간대의 문자와 대문 너머 남자 사진 → "저게 뭐지?" → 암전
  - 「2일차」(🟡, [docs/DAY2_VILLAGE.md](docs/DAY2_VILLAGE.md)): 아침 밥상의 거짓말(친구는 첫차로 서울 갔다) → 마을 장소 6곳을 시간 4칸으로 뒤지기 → 해 지면 집으로 → 저장. 시작 화면의 「이어하기」로 들어올 수 있다.
  - 「2일차 밤 → 3일차 → 마지막 밤 → 에필로그」(🟡, [docs/STORY_FLOW.md](docs/STORY_FLOW.md)): 엿듣기, 숲길의 아저씨(따라간다/알린다), 움막·당집, 결말 셋(구출·광기·복수)과 결말별 에필로그. **처음부터 끝까지 이어서 플레이할 수 있다.**
  - 수첩(자동 기록, 규칙 / 들은 말 / 본 것 세 쪽, 출처·시점, 부딪힘 표시, 의심 표시), 자막, 폴더폰 문자 화면, 하루 끝 저장
  - 설정(시점 감도·반전·흔들림·자막 크기와 배경·소리 크기·화면 스타일·품질·FPS)과 일시정지 메뉴(Esc/P 또는 「메뉴」 버튼)
- **마을** (🟡 제안, 2026-10-22): 배산임수 집촌 약 130×145m — 마을 안길, 집 12채(돌담·기와·함석·슬레이트), 마을회관(신발, 방송 스피커), 마을 끝 빈집, 금줄로 막힌 산 입구, 멀리 당집, 개울과 다리, 논, 비닐하우스, 뒷산 숲길·움막·당집(금줄·횃불), 마을 입구(장승·당산나무·정자·버스 정류장), 전봇대와 보안등. 지도: 노션 「공간 설계」 마을 v2.
- **분위기** (🟡): 말없이 쳐다보는 마을 사람(`systems/watcher.gd`), 깜빡이는 보안등, 바람, 멀리 개 짖는 소리(가끔 뚝 그친다), 해 질 녘 마을 방송.
- **그래픽**: 로우폴리 + 코드로 만든 텍스처(`tools/gen_textures.py` → `art/textures/`). 기와·돌담은 Canva로 생성한 이미지를 반복 텍스처로 바꿔 넣었다(`tools/make_tileable.py`). 영정 사진·빈집 가족사진도 Canva 생성 이미지(`art/props/`). 게임 최종본 느낌의 참고 스틸컷: `docs/art_direction/`. 인물은 기본 도형에 얼굴(눈·눈썹·코·입·귀)·머리 모양·팔. 화면 스타일 4가지(아래).
- **소리**: 코드로 합성한 임시 소리(방 배경음, 아궁이, 방울, 눈 밟는 발소리 3개, 바람, 개, 방송 차임). 실제 에셋은 아직 없다.
- **검증**: 헤드리스 자동 테스트 1006개 통과(스크립트 실행 오류가 하나라도 나면 실패, 씬 파일이 생성기와 다르면 CI 실패)(오프닝·저녁 두 갈래·밤·2일차·3일차 두 갈래·마지막 밤 세 결말·에필로그 전체 흐름, 저장 안전, 데이터 무결성). 실제 플레이 감각·무서움은 사람이 직접 해 봐야 한다. iPad(Xogot, Godot 4.7.2)에서 열고 실행되는 것을 확인했다(2026-10-19).

자세한 내용: [docs/PROTOTYPE_DAY1_EVENING.md](docs/PROTOTYPE_DAY1_EVENING.md) · [docs/DEMO_ENDING.md](docs/DEMO_ENDING.md) · 저장소 정리 내역: [docs/REPO_AUDIT.md](docs/REPO_AUDIT.md) · 스크린샷: [docs/screenshots/](docs/screenshots/)

## 실행

1. Godot 4.7(데스크톱) 또는 Xogot(iPad)으로 이 폴더를 연다. iPad에서는 Working Copy 앱으로 저장소를 받은 뒤 Xogot의 폴더 열기로 연다.
2. 실행(F5) → 시작하기.

| 조작 | 키보드·마우스 | iPad(터치) |
|---|---|---|
| 이동 | WASD / 방향키 | 화면 왼쪽 절반을 끈다 (손가락 자리에 조이스틱이 뜬다) |
| 시점 | 마우스 | 화면 오른쪽 절반을 끈다 (부드럽게 따라온다) |
| 조사·말 걸기 | E | 「조사」 버튼 |
| 수첩 | Tab | 「수첩」 버튼 |
| 마우스 풀기 | Esc (클릭하면 다시 잡힘) | — |
| 화면 스타일 바꾸기 | G | 「화면」 버튼 |
| 일시정지·설정 | Esc / P | 「메뉴」 버튼 |
| 다음 단계로 건너뛰기 (테스트 빌드 전용) | F1 | 「건너뛰기」 버튼 |

### 화면 스타일 (그래픽 버전, 🟡 제안)

시작 화면에서 고르거나 게임 중 「화면」 버튼(G 키)으로 바로 바꿔 볼 수 있다. 고른 값은 `user://settings.cfg`에 저장된다(진행 저장과 별개).
코드는 [`autoload/graphics_style.gd`](autoload/graphics_style.gd), 후처리는 [`shaders/screen_style.gdshader`](shaders/screen_style.gdshader). 장면 파일은 바꾸지 않는다.

| 스타일 | 느낌 |
|---|---|
| 기본 | 지금까지의 회색 상자 화면 |
| 레트로 | 낮은 해상도·적은 색·짙은 안개 (옛 PS1 공포 게임) |
| 저화질 | 레퍼런스(Chilla's Art)처럼 낮은 해상도·거친 노이즈·짙은 가장자리 |
| 캠코더 | 2004년 비디오카메라 — 색 번짐·노이즈·주사선, 물 빠진 색 |
| 영화 | 빛 번짐·색 보정(푸른 그림자)·벽과 눈에 결·부드러운 그림자 |

## 대사 고치기

- 모든 대사와 화면 문구: [`data/lines_ko.json`](data/lines_ko.json) — 코드를 몰라도 이 파일만 고치면 된다. `speaker`가 빈 문자열이면 이름 없이 나온다.
- 수첩 항목: [`data/notebook_entries.json`](data/notebook_entries.json) — `conflicts_with`에 적은 항목이 둘 다 수첩에 있으면 부딪힘 표시가 뜬다.
- 데모 엔딩 문자는 같은 파일의 `phone_messages`에 있다(시각은 원안에 없어 임시로 넣었다).
- 지금 들어 있는 문구는 전부 **임시 대사**다. 2026-10-19에 Claude가 말투를 자연스럽게 다듬었다(의미·단서는 그대로). 원안의 빈칸 `○○하는 사람`은 「산에서 혼자 사는 남자」로 임시로 채웠다.

## 폴더 (노션 「프로젝트 구조 v2」 기준)

```
autoload/     GameProgress(플래그·저장), Notebook(수첩), Lines(대사)
spaces/       house.tscn — 할머니 댁 + 대문 앞 골목 (모든 날 재사용, 조명 프리셋 day_snow/dusk/night/ritual), car.tscn — 오프닝 차 안
characters/   person.tscn(공통 인물), grandpa.tscn(할아버지: 발소리 없음, 다시보기용 숨김)
scenes/       day1_car, day1_arrival, day1_evening, day1_night, day2_village, day2_night, day3, last_night, epilogue — 장면 진행 (공통: scene_director.gd)
systems/      player, 조사 레이캐스트(조준 보정), 바라보기 대사, 트리거 구역, 따라오기, 쳐다보는 마을 사람
ui/           title_menu, hud, subtitles, notebook_ui, phone_ui
data/         lines_ko.json, notebook_entries.json
audio/        placeholder/ — 임시 합성 소리
docs/         문서와 리뷰용 스크린샷
tools/        build_scenes.gd(씬·마을 생성), gen_placeholder_audio.py(임시 소리), gen_textures.py(텍스처)
art/          textures/ — 반복 텍스처, props/ — 사진 소품(영정·가족사진), fonts/
shaders/      screen_style.gdshader — 화면 스타일 후처리
tests/        run_tests.gd
archive/      데이터센터 콘셉트 자료, Grok의 설날 초안 데이터 (Godot이 읽지 않는다)
```

## 개발 도구

```sh
# 씬 다시 만들기 — 권장: unique_id만 바뀐 파일은 원래대로 돌려 준다 (Working Copy에 가짜 변경이 안 뜬다)
GODOT=godot sh tools/rebuild.sh

# 직접 실행할 때 (배치를 바꿀 때 tools/build_scenes.gd를 고치고 실행)
godot --headless -s tools/build_scenes.gd     # 처음 한 번은 설정만 저장하고 끝난다. 한 번 더 실행.
godot --headless --import

# 자동 테스트 (GitHub Actions에서도 같은 명령을 쓴다)
godot --headless -s tests/run_tests.gd
```

## 한글 글꼴

Noto Sans KR(SIL OFL 1.1, `art/fonts/OFL.txt`)을 굵기 500으로, KS X 1001 한글 2350자 + 게임에 쓰인 글자만 남겨 넣었다(약 0.5MB, `art/fonts/NotoSansKR-Medium.ttf`). 프로젝트 기본 글꼴로 지정돼 있어 기기마다 글꼴이 달라지지 않는다. 대사에 흔하지 않은 글자가 들어가면 자동 테스트가 알려 주고, `tools/subset_font.py`로 다시 만든다.

## 협업

- AI는 작업 전에 노션 「협업 규칙 · 개발 환경」과 「결정 로그」를 먼저 읽는다.
- 스토리는 「스토리 원안 (사용자)」을 벗어나게 부풀리지 않는다(뇌절 금지). AI의 제안은 「제안」으로 표시한다.
