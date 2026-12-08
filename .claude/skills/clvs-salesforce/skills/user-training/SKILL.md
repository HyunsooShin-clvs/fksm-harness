---
name: user-training
description: 개발이 끝난 기능을 요구사항·기준 설계·설계서 기준으로 정리해 고객 전달용 사용자 교육자료(PPT, CLVS 회사 양식)를 만든다. 역할×업무 프로세스 단위로 구성(outline.yaml)하고, Sandbox 화면을 Playwright로 캡쳐하거나 수동 캡쳐를 받아, 화면 캡쳐 + 빨간 강조 박스·번호 + 오른쪽 사용 방법 설명 슬라이드로 생성한다. UAT 전 교육 준비, 오픈 전 사용자 교육, CR·재배포 후 교육자료 갱신에 사용한다.
argument-hint: "[구성 [영역 | 역할 ...] | 캡쳐 [슬라이드 id ...] | 생성 [--role 역할] | 갱신 <REQ-ID | CR-ID ...>]"
disable-model-invocation: true
---

# 사용자 교육자료

입력: $ARGUMENTS

## 모드

| 첫 단어 | 모드 | 결과 |
| --- | --- | --- |
| `구성` [영역 코드 / 역할] | 구성 | `docs/training/<deck>/outline.yaml` (슬라이드 구성·설명 문구·캡쳐 목록) |
| `캡쳐` [슬라이드 id ...] | 캡쳐 | `shots/*.png` + 강조 위치 `*.marks.json` |
| `생성` [`--role` 역할] | 생성 | `.pptx` (회사 양식), 캡쳐 누락 목록 |
| `갱신` <REQ-ID / CR-ID> | 갱신 | 바뀐 슬라이드만 다시 구성·캡쳐·생성, 버전·이력 |
| 없음 | — | `docs/training/` 현황(덱 목록, 버전, 캡쳐 누락)을 보여주고 다음 모드를 제안 |

## 파일

| 위치 | 내용 |
| --- | --- |
| `docs/training/<deck>/outline.yaml` | 교육자료 원본. 양식: 이 skill 의 `templates/outline-template.yaml` |
| `docs/training/<deck>/shots/` | 캡쳐 이미지(`<슬라이드 id>_<내용>.png`)와 자동 캡쳐 강조 위치(`.marks.json`) |
| `docs/training/assets/client-logo.png` | 고객사 로고 (표지·본문 오른쪽 위) |
| `docs/training/<deck>/<고객사>_사용자교육자료_<버전>.pptx` | 생성 결과. 고객 전달본만 커밋한다 |
| `reports/training-auth/<역할>.json` | 캡쳐용 로그인 세션. 커밋 금지 (`reports/` 는 ignore) |

스크립트와 양식은 이 skill 폴더(`.claude/skills/clvs-salesforce/skills/user-training/`)에 있다.
- `scripts/build_deck.py` — outline → PPT (`templates/training-template.pptx`, `templates/clovis-logo.png` 사용)
- `scripts/capture_shots.py` — Sandbox 화면 캡쳐
- 필요 패키지: `pip install python-pptx pyyaml pillow` (캡쳐까지 하면 `playwright` + `python -m playwright install chromium`). 없으면 설치 명령을 안내하고 멈춘다 (직접 설치하지 않는다).

## 원칙

- **PPT는 산출물, outline.yaml 이 원본이다.** 문구·순서·강조는 outline 을 고치고 다시 생성한다. 사람이 PPT에서 직접 다듬은 뒤에는 그 PPT를 덮어쓰지 않게 새 버전 파일명으로 만든다.
- **고객이 보는 말로 쓴다.** 화면에 보이는 Label 그대로 쓰고 API Name·클래스명·내부 용어(REQ-ID, Flow 이름)는 슬라이드 본문에 넣지 않는다. REQ-ID는 `req` 필드(슬라이드 노트로 들어감)에만 둔다.
- **표기**: 버튼은 `[새로 만들기]`, 탭·메뉴·필드·핵심 단어는 `**굵게**`. 단계는 "~ 클릭", "~ 선택", "~ 입력 후 저장" 같은 명사형으로 짧게, 설명 문장은 "~합니다". 한 슬라이드 단계는 6개 이하로, 넘으면 슬라이드를 나눈다.
- **강조 번호 = 단계 번호.** 화면의 빨간 번호(marks `n`)는 오른쪽 설명의 단계 번호와 같게 맞춘다.
- **Sandbox·테스트 데이터만.** 운영 Org 화면을 캡쳐하지 않는다. 캡쳐 화면에 실제 고객 개인정보(이름+연락처, 주민번호, 계좌)가 보이면 `mask` 로 가리거나 테스트 데이터로 바꾼다.
- **데이터를 바꾸는 동작을 캡쳐 스크립트에 넣지 않는다.** 저장·삭제·제출·승인·발송 버튼은 강조(highlight)만 하고 클릭하지 않는다 (스크립트도 거부한다). 승인 화면처럼 앞 단계 데이터가 필요한 화면은 사람이 테스트 데이터를 준비하고 `path` 로 그 레코드를 연다.
- **비밀번호·MFA는 사람이 입력한다.** `--login` 은 개발자가 직접 실행하게 안내하고, Claude는 로그인 정보를 묻거나 받지 않는다.
- 모르는 동작(예외 처리, 권한별 차이)은 추측해 쓰지 않고 outline 의 `notes` 에 `확인 필요:` 로 남겨 사용자에게 알린다.

## 구성

1. **대상 기능**: `docs/requirements/README.md` 에서 `테스트완료`·`배포완료` REQ (인자로 영역을 주면 그 영역만). `개발중` 이하는 빼고, 사용자가 포함하라고 하면 그 슬라이드 `notes` 에 "화면 변경 가능"을 적는다. `제외`·`보류` 는 넣지 않는다.
2. **자료 읽기**
   - 기준 설계 `docs/design/baseline/`: `security.md` 의 PSG(직무) → 교육 대상 역할, `data-model.md` 의 Record Type·화면(Layout·FlexiPage)·필수 필드·Validation Rule 메시지, `automation.md` 의 승인(Approval)·알림·자동 처리 → "저장하면 무엇이 일어나는지"
   - 기능 설계서 `docs/design/*.md`: 화면 절과 테스트 시나리오 → 조작 순서
   - `docs/release/` 최근 변경 이력서: 이번 오픈 범위, 수동 작업
   - `docs/org/overview.md`: My Domain·Sandbox 이름 → 로그인 URL, 앱 이름
   - 화면 Label은 `force-app/` 메타데이터의 label(필드·버튼·Layout)에서 확인한다.
3. **묶기**: REQ 단위가 아니라 **역할 × 업무 프로세스** 단위로 섹션을 만든다 (예: "리드 관리", "견적·승인"). 섹션 첫 장은 `overview`(프로세스 흐름: 단계·담당 역할), 이어서 화면 조작 순서대로 `step` 슬라이드. 같은 화면을 여러 REQ가 쓰면 한 슬라이드로 합치고 `req` 에 모두 적는다.
4. **기본 사용법 섹션**: 처음 교육자료면 맨 앞에 넣는다 — 로그인, MFA 등록, 앱 선택, 목록보기(정렬·필터·목록보기 만들기), 검색, 레코드 상세(관련 목록·활동), 알림. 로그인·MFA 화면은 `manual: true`.
5. **끝 섹션**(선택): 자주 묻는 질문(`text`) — 권한·공유로 안 보이는 레코드, 필수값 오류 메시지, 승인 상태 확인 방법 등 설계서·Validation Rule 에서 나온 것만.
6. **캡쳐 지정**: 각 `shots` 에 `capture`(role, path, steps, clip, highlight, mask)를 쓴다. 자동 캡쳐가 어려운 화면(로그인, MFA, 메일 수신 화면, 외부 시스템, 데이터 준비가 필요한 승인 화면)은 `manual: true` 와 `desc`(무엇을 어떤 상태로 캡쳐할지)를 쓴다.
   - 대상 지정: `{role: button, name: 새로 만들기}`, `{role: link, name: 계정}`, `{label: 계정 이름}`, `{text: ...}`, `{selector: ...}` — 화면 Label 기준
   - `clip: modal` 은 팝업만, 두 번째 이미지부터 `place: {x, y, w}` 로 첫 이미지 위에 겹친다
7. **저장**: `docs/training/<deck>/outline.yaml` (`deck` 은 영문 소문자, 예: `sales`, `service`). 이미 있으면 덮어쓰지 않고 차이를 보여준 뒤 묻는다. `deck.basis` 에 근거 문서와 기준 설계 버전을 적고 `history` 에 한 줄 추가.
8. **요약**: 섹션·슬라이드 수, 역할별 슬라이드 수, 자동/수동 캡쳐 수, `확인 필요` 항목. 다음 단계로 `.claude/clvs.json` `training` 설정과 `--login` 안내.

## 캡쳐

1. `.claude/clvs.json` 의 `training.org` 가 `orgs.nonProduction` 에 있고 `training.baseUrl` 이 Sandbox 도메인인지 확인한다 (스크립트도 확인한다). 없으면 PL에게 설정을 요청한다.
2. 역할별 로그인 세션(`reports/training-auth/<역할>.json`)이 없으면, 개발자에게 터미널에서 직접 실행하도록 안내하고 기다린다:
   `python .claude/skills/clvs-salesforce/skills/user-training/scripts/capture_shots.py --login <역할>`
   (교육용 사용자 계정은 역할별 PSG만 할당된 Sandbox 사용자. 관리자 계정으로 찍으면 실제 사용자에게 없는 버튼·탭이 보인다)
3. `python .../capture_shots.py docs/training/<deck>/outline.yaml [--only <id,...>]`
4. 결과를 확인한다: 실패 건은 원인(대상 이름 불일치, 세션 만료)에 따라 outline 을 고쳐 다시 실행. 캡쳐된 이미지는 Read 로 열어 강조 위치가 맞는지, 개인정보가 없는지 본다.
5. 수동 캡쳐 목록(`manual`)을 사용자에게 파일명·화면 상태와 함께 전달한다. 받은 이미지는 `shots/` 에 그 파일명으로 둔다. 수동 이미지의 강조는 Claude가 이미지를 보고 `marks` 의 `box`(0~1 비율)로 적는다.

## 생성

1. `python .../build_deck.py docs/training/<deck>/outline.yaml` — 역할별 교육이면 `--role <역할>` 로 역할마다 만든다 (역할이 빈 슬라이드는 모두에 들어간다).
2. 출력의 "캡쳐 필요" 목록과 "주의"(로고 없음 등)를 사용자에게 그대로 전한다. 고객 전달본은 캡쳐 필요 0건이어야 한다 (`--strict`).
3. 점검: PPT를 PDF로 바꿀 수 있으면(LibreOffice `soffice --headless --convert-to pdf`) 몇 장을 이미지로 확인한다 — 설명 상자 글자 넘침, 강조 박스 위치, 번호와 단계 일치. 넘치면 단계를 줄이거나 슬라이드를 나눈다.
4. 전달 버전이면 `deck.version` 을 올리고(`v1.0`, 이후 `v1.n`) `history` 에 기록, 커밋 `[CMN] 사용자 교육자료 <deck> <버전>`.

## 갱신

1. 대상: REQ-ID 면 `req` 에 그 ID가 있는 슬라이드, CR-ID 면 `docs/requirements/README.md` CR 표의 대상 REQ. `design-doc 추적` 결과로 화면이 바뀌는 구성요소(Layout·필드·버튼·Approval)를 쓰는 슬라이드도 포함한다.
2. 바뀐 내용(필드 추가, 단계 변경, 승인 단계 추가)을 outline 에 반영하고, 해당 슬라이드만 `캡쳐 --only` 로 다시 찍는다.
3. 다시 생성하고 `deck.version` 을 올린다. `history` 에 "v1.n — 날짜 — CR-001 반영: 견적 승인 단계 추가(슬라이드 03-04, 03-05)" 형식으로 남긴다.

## 마지막 요약

- 덱별 슬라이드 수, 캡쳐 완료/필요, `확인 필요` 항목
- 다음 할 일: 수동 캡쳐 전달, PL·컨설턴트 문구 검수(고객 용어), 고객 전달 전 `--strict` 생성
