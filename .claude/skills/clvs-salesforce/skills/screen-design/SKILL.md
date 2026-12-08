---
name: screen-design
description: 커스텀 화면(LWC·Screen Flow·Quick Action 모달)의 시안을 Salesforce 표준 디자인(SLDS 2, Salesforce Cosmos 테마)으로 만든다. 요구사항 분석·기준 설계·기능 설계서에서 화면 brief 를 만들어 docs/design/screens/<REQ-ID>/ 에 두고, Claude Code 내장 /design 으로 Design artifact(artboard 2~3안)를 만든 뒤 시안 기록을 남긴다. `결정` 모드는 사용자가 고른 안을 Base Component 단위로 분해해 기능 설계서 §4.1 과 개발 기준으로 넘긴다. `시스템` 모드는 SLDS 2 Design System artifact 를 만들거나 확인한다. 표준 Record Page·Dynamic Forms 로 되는 화면에는 쓰지 않는다. 고객과 화면을 합의할 때, 개발 착수 전 화면 구조를 정할 때 사용한다.
argument-hint: "[<REQ-ID> [화면 이름] | 결정 <REQ-ID> <안> | 시스템]"
disable-model-invocation: true
---

# 화면 시안 (SLDS 2)

입력: $ARGUMENTS

## 모드

| 첫 단어 | 모드 | 결과 |
| --- | --- | --- |
| `REQ-...` [화면 이름] | 시안 | `docs/design/screens/<REQ-ID>/brief.md`, Design artifact(안 A·B·C), `docs/design/screens/<REQ-ID>/README.md`(시안 기록) |
| `결정` <REQ-ID> <안> | 결정 | 시안 기록 §4 결정·§5 컴포넌트 분해, 기능 설계서 §4.1 갱신 |
| `시스템` | 디자인 시스템 | SLDS 2 Design System artifact 확인·생성, `docs/design/screens/README.md` "디자인 시스템" 행 |
| 없음 | — | `docs/design/screens/README.md` 의 화면 목록·상태를 보여주고 다음 모드를 제안 |

## 원칙

- **표준 먼저.** 시안은 표준 Record Page·Dynamic Forms·Related List·Path·Quick Action 으로 안 되는 화면에만 만든다 (`clvs-lwc-standards` §1). 표준으로 되는 화면이면 시안을 만들지 않고 그렇다고 알린다. 판단이 애매하면 `sf-architect` 에게 묻는다.
- **SLDS 2 기준.** 모양은 Salesforce Cosmos 테마의 표준 화면과 같아야 한다. 규칙은 `references/slds2-design-system.md` 이고, brief 에 그대로 넣는다. 회사·고객사 브랜드 색을 시안에 새로 만들지 않는다 — 고객사 브랜딩은 Org 테마가 입히고, 코드는 styling hook 으로 그 테마를 따른다.
- **시안은 설계 입력이다.** Design artifact 의 HTML 은 LWC 로 옮기지 않는다. 개발은 `결정` 이 만든 컴포넌트 분해와 `clvs-lwc-standards` 로 한다.
- **기준 설계가 원장.** 필드 Label·Picklist 값·Record Type 은 기준 설계 `data-model.md`(없으면 분석 문서의 구성요소 후보)의 값만 쓴다. 없는 필드를 시안에 그리지 않는다 — 필요하면 "확인 필요" 에 올리고 `design-doc` 으로 기준 설계에 반영한다.
- **가상 데이터만.** 시안의 이름·연락처·금액·회사명은 가상 값이다. Org 레코드를 조회하지 않는다. 고객 실데이터·화면 캡쳐(운영)를 brief 나 artifact 에 넣지 않는다.
- **외부 업로드 확인.** Design artifact 는 claude.ai 에 올라간다 (공유 전까지 작성자만 본다). `.claude/rules/client-conventions.md` "화면 디자인" 의 `화면 시안 artifact` 가 `금지` 면 brief 까지만 만들고 멈춘다. 적혀 있지 않으면 처음 한 번 사용자에게 확인하고, 답을 그 줄에 적도록 PL 에게 안내한다.
- **상태.** 시안 기록의 상태는 `시안작성` 만 skill 이 붙인다. `고객검토`·`결정`·`폐기` 는 사용자 지시로만 바꾼다. REQ 상태는 바꾸지 않는다.

## 파일

| 위치 | 내용 |
| --- | --- |
| `docs/design/screens/README.md` | 디자인 시스템 링크, 화면 목록(REQ·화면·상태·결정 안·기록 링크). 없으면 템플릿 프로젝트의 같은 파일 양식으로 만든다 |
| `docs/design/screens/<REQ-ID>/brief.md` | /design 에 넘기는 brief. 양식: `templates/brief-template.md` |
| `docs/design/screens/<REQ-ID>/README.md` | 시안 기록 — 시안 이력(artifact 링크·버전), 고객 리뷰, 결정, 컴포넌트 분해. 양식: `templates/screen-record-template.md` |

화면이 여러 개인 REQ 는 `docs/design/screens/<REQ-ID>/<화면 영문명>/` 로 나눈다.

## /design 사용 조건

- Claude Code 내장 `/design` (Claude Code v2.1.265 이상 또는 desktop app 1.13576.0 이상, claude.ai Pro·Max·Team·Enterprise 계정, 조직에서 artifact 사용 가능). Enterprise 는 조직 Owner 가 Design 템플릿을 켜야 한다.
- 단독 Claude Design 사이트(claude.ai/design)와 `/design-sync`·`/design-login`·Claude Design MCP 는 쓰지 않는다 (사이트가 2026-12-14 종료). 디자인 시스템은 Design System artifact 로 관리한다.
- `-p`(헤드리스) 세션에서는 `/design` 이 그리지 않는다. 대화형 세션에서 실행한다.
- `/design` 은 기본(default)으로 표시된 디자인 시스템을 쓰고, 없으면 무엇을 쓸지 묻는다. brief 에 Design System artifact 링크를 적어 두면 그 시스템을 읽는다.

## 시안

1. **대상 확인**
   - `docs/requirements/README.md` 에서 REQ 상태를 본다. `확정` 이후면 진행한다. `분석완료`·`고객확인중` 이면 "확정 전 시안" 으로 진행하고 brief·시안 기록 머리말에 적는다 (고객 확인용으로 시안이 먼저 필요할 수 있다). `접수`·`보류`·`제외` 면 만들지 않는다.
   - 분석 문서 §2 구성요소 후보의 `UI` 행, 기능 설계서 §4.1(있으면)을 읽어 화면 목록을 만든다. 화면 이름이 인자로 왔으면 그 화면만.
   - 화면마다 표준 기능으로 되는지 판단해 표로 보여준다 (화면 / 표준으로 되는가 / 근거). 표준으로 되는 화면은 빼고 커스텀 화면만 진행한다. 사용자가 그래도 그리라고 하면 그린다 (표준 화면 구성을 고객에게 보여 주는 용도).
2. **입력 모으기** (읽기만)
   - 기준 설계 `docs/design/baseline/data-model.md` — 대상 객체의 필드 Label·API Name·유형·필수·Picklist 값·Record Type. `security.md` — 화면을 쓰는 역할과 읽기 전용 역할.
   - 기능 설계서 §3(자동화·승인 흐름), §4.1, §7(예외 처리 메시지).
   - `docs/org/overview.md` "UI 테마 (SLDS)"·"Dark mode", `.claude/rules/client-conventions.md` "화면 디자인". 테마가 SLDS 1(Lightning Blue 등)이면 brief 에 "운영 Org 는 SLDS 1 — 시안(SLDS 2 Cosmos)과 모서리·색이 다르게 보인다" 를 적고, Cosmos 전환 계획을 고객에게 확인할지 "확인 필요" 에 올린다. 시안은 SLDS 2 로 그린다.
   - `docs/design/screens/README.md` 의 디자인 시스템 링크. 없으면 `시스템` 모드를 먼저 할지 묻는다 (안 하면 brief 의 SLDS 2 규칙만으로 그린다).
3. **brief 작성**: `templates/brief-template.md` 로 `docs/design/screens/<REQ-ID>/brief.md` 를 쓴다. `references/slds2-design-system.md` §2~§6 의 규칙을 brief §6 에 그대로 넣는다 (디자인 시스템이 없어도 brief 만으로 SLDS 2 모양이 나오게).
   - 화면 위치(Record Page 의 어느 영역·폭, App Page, Quick Action 모달, Screen Flow, Utility Bar)와 주변 표준 영역(Highlights Panel, Path, 탭, Related List)을 적는다. 시안은 그 주변까지 그려야 표준 화면과의 이질감을 볼 수 있다.
   - 상태 화면: 기본, 로딩, 데이터 없음, 오류(필드 오류 + 오류 토스트), 읽기 전용(권한 없음). 해당 없는 것은 뺀다.
   - 안 수: 기본 2안 (A: Base Component 만으로 가장 단순한 구성, B: 정보 밀도·흐름을 다르게). 사용자가 정하면 따른다.
   - 문구는 한국어. 필드는 기준 설계 Label, 버튼은 Salesforce 한국어 표준 문구(`저장`, `취소`, `편집`, `새로 만들기`, `삭제`)를 우선한다.
4. **/design 실행**: 사용자에게 brief 요약(화면·안 수·디자인 시스템)을 보여주고 진행할지 확인받는다 (토큰을 많이 쓴다). 확인되면 내장 `/design` skill 을 brief 와 함께 호출한다. Skill 도구로 호출할 수 없는 환경이면 사용자에게 아래 한 줄을 실행해 달라고 안내하고 기다린다.
   ```
   /design docs/design/screens/<REQ-ID>/brief.md 의 내용대로 그려줘
   ```
5. **확인**: 만든 artifact 를 brief §6 체크리스트(`references/slds2-design-system.md` §7)로 확인한다. 어긋난 점(임의 색·그림자·둥근 카드, 기준 설계에 없는 필드, 비표준 아이콘 세트)이 있으면 /design 에 고쳐 달라고 한 번 더 요청하고, 남는 차이는 시안 기록 "확인 필요" 에 적는다.
6. **기록**: `templates/screen-record-template.md` 로 시안 기록을 만들거나 갱신한다 — §1 시안 이력에 artifact 링크·버전(v0.1, v0.2 …)·안 목록·변경 요약을 한 행씩 덧붙이고, 상태 `시안작성`. `docs/design/screens/README.md` 화면 목록 행도 갱신한다.
7. **안내**: artifact 는 작성자만 볼 수 있다. 고객 리뷰는 미팅 화면 공유나 사람이 내려받은 이미지로 하고, 링크 공유 범위는 사람이 claude.ai 에서 정한다고 알린다. 리뷰가 끝나면 피드백을 주면 같은 artifact 를 고치고(버전 행 추가), 안을 고르면 `결정` 을 실행하라고 안내한다.

### 고객 피드백 반영

사용자가 리뷰 피드백을 주면: 시안 기록 §3 에 일자·출처(회의록·메일)·피드백·반영 여부를 적고, 같은 artifact 를 /design 으로 고친다 (새 artifact 를 만들지 않는다). 필드 추가·Picklist 변경처럼 기준 설계가 바뀌는 피드백은 시안에 먼저 그리지 않고 "확인 필요" 에 올려 `req-analysis 회신`·`design-doc` 으로 처리하게 한다.

## 결정

사용자가 안을 골랐다고 지시할 때만 한다 (PL 또는 고객 합의 후).

1. 시안 기록 §4 에 결정 안·결정일·결정 근거(고객 리뷰 일자·회의록)를 적고 상태를 `결정` 으로 바꾼다 (지시받은 상태만).
2. **컴포넌트 분해** (§5): 결정 안의 화면 요소마다 한 행 — 화면 요소 / 구현(Base Component·하위 LWC·표준 기능) / 데이터(LDS `getRecord`·`lightning-record-edit-form` / Apex `@wire`·imperative / 정적) / 이벤트·통신(`@api`, CustomEvent, LMS) / 비고.
   - Base Component 로 그릴 수 없는 요소(임의 차트, 드래그 보드 등)는 "커스텀 CSS 필요" 로 표시하고 근거를 적는다. 이 경우에도 색·간격·모서리는 SLDS 2 hook 으로 만든다고 적는다.
   - 컴포넌트 하나가 300줄을 넘을 것 같으면 하위 컴포넌트로 나눠 적는다 (`clvs-lwc-standards` §2).
   - 화면 문구는 Custom Label 후보(`<Object>_<Purpose>`)로 목록을 만든다.
3. 기능 설계서(`docs/design/<REQ-ID>_*.md`)가 있으면 §4.1 표의 "시안" 열에 시안 기록 링크·결정 안을 적고, 컴포넌트 분해 요약을 §4.1 아래에 넣는다. 설계서가 없으면 `design-doc <REQ-ID>` 를 실행할 때 가져간다고 알린다. 기준 설계는 고치지 않는다 (화면에 새 필드가 필요하면 기능 설계에서 변경 요청으로).
4. `docs/design/screens/README.md` 목록 행을 갱신한다.

개발자는 "REQ-SAL-001 설계서대로 개발해줘" 로 요청하면 된다. `clvs-lwc-standards` §6 이 시안 기록 §5 를 읽고 그 분해대로 만든다.

## 디자인 시스템

회사 공통으로 하나만 둔다 (SLDS 2 Salesforce Cosmos). 고객사마다 새로 만들지 않는다.

1. `docs/design/screens/README.md` "디자인 시스템" 행의 링크를 Artifact 도구로 읽어 본다. 읽히면 `project/README.md` 가 `references/slds2-design-system.md` 와 같은 버전(머리말의 `기준 버전`)인지 확인하고 결과를 알린다.
2. 링크가 없거나 읽을 수 없으면, 사용자가 이미 가진 디자인 시스템 목록을 보여주고 SLDS 2 시스템이 있는지 묻는다 (하네스 오너가 만든 회사 공통 시스템이 있으면 그 링크를 쓰고 README 에 적는다).
3. 없고 사용자가 만들라고 하면 Design System artifact 를 새로 만든다.
   - `project/README.md`: `references/slds2-design-system.md` 의 내용 그대로 (brand book).
   - `project/tokens.json`: `references/slds2-design-system.md` §3 의 styling hook 이름을 키로 쓰고, 값은 만드는 날 공식 출처(lightningdesignsystem.com Styling Hook Index 또는 SLDS Linter 메타데이터 `@salesforce-ux/metadata-slds` 의 SLDS 2 값)에서 Salesforce Cosmos 값을 확인해 넣는다. 확인하지 못한 값은 넣지 않는다 (추측 금지). 확인일을 `_source` 에 적는다.
   - 만든 뒤 링크를 README 에 적고, 사람이 claude.ai 에서 이 시스템을 기본으로 표시하고 회사 조직에 공유해야 다른 개발자의 `/design` 이 같은 시스템을 쓴다고 안내한다 (공유·기본 표시는 Claude 가 하지 않는다).
4. `references/slds2-design-system.md` 가 플러그인 갱신으로 바뀌면 하네스 오너가 Design System artifact 의 README 를 같은 내용으로 고친다 (CHANGELOG 에 적힌다).

## 마지막 요약

- 시안: 대상 화면(커스텀 n / 표준으로 처리 m), 안 수, artifact 링크, 디자인 시스템 사용 여부, 운영 Org 테마, 확인 필요 건수
- 결정: 결정 안, 컴포넌트 분해 행 수(Base Component / 하위 LWC / 커스텀 CSS 필요), Custom Label 후보 수, 갱신한 설계서
- 다음 할 일: 고객 리뷰 → 피드백 반영 또는 `결정` / `design-doc <REQ-ID>` 로 설계서 §4.1 반영 / 개발 요청
