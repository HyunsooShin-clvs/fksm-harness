# 설계서

설계는 두 층으로 두고, 연동은 인터페이스 정의서, 커스텀 화면은 화면 시안을 따로 둔다.

| 층                   | 위치                                                                      | 만드는 명령                                         | 단위                                                   |
| -------------------- | ------------------------------------------------------------------------- | --------------------------------------------------- | ------------------------------------------------------ |
| 기준 설계 (Baseline) | `docs/design/baseline/`                                                   | `/clvs-salesforce:design-doc 기준 [영역]`           | 객체 기준. 프로젝트 전체 구조                          |
| 기능 설계서          | `docs/design/<REQ-ID>_<영문요약>.md` (예: `REQ-SAL-001_QuoteApproval.md`) | `/clvs-salesforce:design-doc REQ-xxx-000`           | REQ 기준. 기능별 상세                                  |
| 인터페이스 정의서    | `docs/design/interfaces/<IF-ID>.md` (예: `IF-ERP-001.md`)                 | `/clvs-salesforce:design-doc 인터페이스 IF-ERP-001` | 인터페이스 기준. 상대 시스템과 합의하는 문서           |
| 화면 시안            | `docs/design/screens/<REQ-ID>/` (brief·시안 기록)                         | `/clvs-salesforce:screen-design REQ-xxx-000`        | 커스텀 화면 기준. 고객과 화면을 합의하는 자료 (SLDS 2) |

## 기준 설계

요구사항 분석 문서의 "구성요소 후보"(REQ마다 흩어진 객체·필드·자동화·권한)를 객체 기준으로 모은 것이다. **객체·필드·Picklist 값·Record Type·자동화 진입점·권한·인터페이스 목록의 단일 원장**이다.

| 파일                   | 내용                                                                                                |
| ---------------------- | --------------------------------------------------------------------------------------------------- |
| `README.md`            | 기준 버전, 객체 목록, ERD, 충돌·미결, 버전 이력                                                     |
| `data-model.md`        | 객체별 필드, Record Type·화면, Validation Rule, Picklist 값 집합                                    |
| `automation.md`        | 객체별 자동화 진입점과 처리 순서, 승인, 스케줄·비동기, 연동 인터페이스 목록(§5), 알림               |
| `security.md`          | OWD, Role, Permission Set·PSG, 객체·필드 권한, Sharing Rule, system mode 범위, 연동 사용자          |
| `traceability.md`      | REQ × 구성요소 추적표, 여러 REQ가 함께 쓰는 구성요소                                                |
| `requests/<REQ-ID>.md` | 기능 브랜치에서 남긴 기준 설계 변경 요청. 요청자만 쓰고 행은 덧붙이기만. 처리 결과는 `README.md` §5 |

- 언제: 영역(SAL, SVC 등) 단위로 분석이 모이면 만들고, 분석·회신·CR 승인이 쌓일 때마다 다시 실행한다. 개발 착수 전에 PL이 확정한다(G3, `docs/roles.md`).
- 행 상태: `잠정`(근거 REQ 미확정·충돌) → `설계`(PL 확정 대기) → `확정`(이 행대로 메타데이터를 만든다). 확정 행을 바꾸면 `변경중`. `확정`·`폐기` 는 PL 지시로만 붙인다.
- 충돌(같은 필드를 REQ마다 다르게 정의), 중복(이름만 다른 같은 필드), 진입점(같은 객체에 Flow·Trigger 혼재)은 `README.md` §3 에 모인다. PL이 결정하고, 되돌리기 어려운 결정은 `docs/decisions/` 에 ADR로 남긴다.
- 확정 뒤 구조 변경은 `확정` REQ나 `승인` CR 근거로만 한다. 영향 범위는 `/clvs-salesforce:design-doc 추적 <REQ-ID · API Name · IF-ID>` 으로 본다.
- 여러 개발자: 기준 설계 파일(`requests/` 제외)은 PL 이 `cmn/baseline-<요약>` 브랜치에서 `design-doc 기준` 으로 고치고 먼저 develop 에 머지한다. 기능 브랜치에서는 design-doc 이 변경 요청만 쓴다 (`docs/git-workflow.md` §9).

## 기능 설계서

- `확정` 상태의 REQ만 쓴다. 데이터 모델·자동화·권한 절은 기준 설계 행을 가져다 쓰고, "기준" 열에 그 행의 상태를 적는다.
- 승인 프로세스(§3.1), 보고서·대시보드(§4.2), 알림(§4.3)은 해당 REQ 에 있을 때 채운다.
- 화면(§4.1)은 표준/커스텀을 나누고, 커스텀 화면은 화면 시안 기록의 결정 안과 컴포넌트 분해를 가져온다.
- 기준 설계에 없는 구성요소가 필요하거나 확정 행과 다르게 만들어야 하면, `cmn/`·develop 에서는 design-doc 이 기준 설계에 행을 추가·`변경중` 으로 두고("기준" 열 `추가`), 기능 브랜치에서는 `baseline/requests/<REQ-ID>.md` 에 변경 요청을 쓴다("기준" 열 `요청`). 설계서에서 기준 설계와 다른 값을 쓰지 않는다.
- 기준 설계가 없는 프로젝트(소규모, 유지보수)는 기능 설계서만으로 진행해도 된다.

## 인터페이스 정의서

- 인터페이스 목록은 기준 설계 `automation.md` §5 가 원장이고, 정의서는 한 인터페이스의 상세다: 엔드포인트·인증, 필드 매핑(기준 설계 API Name), 코드 매핑, 페이로드 예시(가상 데이터), 건수·주기·한도, 오류·재처리·멱등성 키, 테스트, 오픈 전환 절차.
- 상대 시스템 담당자와 함께 검토하는 문서다. 합의 전 값은 `잠정`, 상대 확인이 필요한 항목은 "확인 필요" 표에 둔다. 상태 `합의` 는 PL 지시로만 붙인다.
- 비밀값(Client Secret, 인증서, 비밀번호)과 실제 고객 데이터는 적지 않는다.
- 커밋 메시지: `[REQ-INT-001][IF-ERP-001] 요약` (`docs/git-workflow.md`).

## 화면 시안

- 표준 Record Page·Dynamic Forms 로 안 되는 커스텀 화면만 만든다. Salesforce 표준 디자인(SLDS 2, Salesforce Cosmos)을 따라 표준 화면과 같은 모양으로 그린다.
- Claude Code 내장 `/design` 으로 Design artifact(안 2~3개)를 만들고, 고객 리뷰 → PL 결정 → Base Component 분해 순으로 진행한다. 상세는 `docs/design/screens/README.md`.
- 시안의 필드·Picklist 값은 기준 설계의 값만 쓰고, 화면 때문에 필드가 바뀌면 기준 설계를 먼저 바꾼다.
- 커밋 메시지: `[REQ-SAL-001] 화면 시안 v0.2 반영` (`docs/git-workflow.md`).
