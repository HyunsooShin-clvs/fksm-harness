# 화면 시안

커스텀 화면(LWC·Screen Flow·Quick Action 모달)의 시안 기록이다. 시안은 Salesforce 표준 디자인(SLDS 2, Salesforce Cosmos 테마)으로 만들고, 결정한 안을 Base Component 단위로 나눠 기능 설계서 §4.1 과 개발로 넘긴다. 표준 Record Page·Dynamic Forms 로 되는 화면은 시안을 만들지 않는다.

| 할 일                           | 명령                                                  | 결과                                                               |
| ------------------------------- | ----------------------------------------------------- | ------------------------------------------------------------------ |
| 디자인 시스템 확인 (처음 한 번) | `/clvs-salesforce:screen-design 시스템`               | 아래 "디자인 시스템" 행                                            |
| 시안 만들기·고치기              | `/clvs-salesforce:screen-design <REQ-ID> [화면 이름]` | `<REQ-ID>/brief.md`, Design artifact(안 A·B), `<REQ-ID>/README.md` |
| 안 결정 (PL 지시)               | `/clvs-salesforce:screen-design 결정 <REQ-ID> <안>`   | 시안 기록 §4·§5, 기능 설계서 §4.1                                  |
| 개발                            | "REQ-xxx 설계서대로 개발해줘"                         | `clvs-lwc-standards` §6 이 시안 기록 §5 대로 만든다                |

## 디자인 시스템

| 항목             | 값                                                                                                                |
| ---------------- | ----------------------------------------------------------------------------------------------------------------- |
| 디자인 시스템    | 회사 공통 "CLVS SLDS 2" — https://claude.ai/artifact/V9MMQgZDWrCfPA3UjYgoXy (하네스 오너가 조직에 공유한 뒤 사용) |
| 기준             | SLDS 2 · Salesforce Cosmos (플러그인 `skills/screen-design/references/slds2-design-system.md`)                    |
| 운영 Org UI 테마 | {Salesforce Cosmos / SLDS 1 테마 이름 / 확인 필요} — `docs/org/overview.md`                                       |

## 화면 목록

| REQ-ID | 화면 | 위치 | 상태                              | 결정 안 | 시안 기록            |
| ------ | ---- | ---- | --------------------------------- | ------- | -------------------- |
|        |      |      | 시안작성 / 고객검토 / 결정 / 폐기 |         | `<REQ-ID>/README.md` |

## 규칙

- Design artifact 는 claude.ai 에 올라가고 작성자만 볼 수 있다. 공유 범위(고객·팀)는 사람이 claude.ai 에서 정한다. 고객 보안 정책상 외부 서비스에 화면 설계를 올릴 수 없으면 `.claude/rules/client-conventions.md` "화면 디자인" 에 `화면 시안 artifact: 금지` 를 적는다 — skill 은 brief 까지만 만든다.
- 시안에는 기준 설계의 필드 Label·Picklist 값과 가상 데이터만 쓴다. 실데이터·운영 화면 캡쳐를 넣지 않는다.
- 시안 HTML 은 코드로 옮기지 않는다. 개발은 시안 기록 §5 컴포넌트 분해와 `clvs-lwc-standards` 로 한다.
- 상태 `시안작성` 은 skill 이, `고객검토`·`결정`·`폐기` 는 PL 지시로 바꾼다.
- Claude Code 내장 `/design`(v2.1.265 이상, claude.ai 유료 계정, Enterprise 는 Owner 가 Design 템플릿을 켬)을 쓴다. 단독 Claude Design 사이트·`/design-sync` 는 쓰지 않는다 (2026-12-14 종료).
