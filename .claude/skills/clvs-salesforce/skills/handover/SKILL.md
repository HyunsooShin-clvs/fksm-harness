---
name: handover
description: 운영 인수인계와 유지보수(SM) 문서를 docs/handover/ 에 만든다. `매뉴얼` 모드는 고객 운영팀용 운영 매뉴얼(시스템 구성, 사용자·권한 관리, 시스템 로그 확인, 배치·스케줄 재실행, 연동 장애 재처리, 배포·롤백, 정기 작업, 연락 체계)을 기준 설계·설계서·인터페이스 정의서·변경 이력서에서 모아 쓴다. `인수인계` 모드는 CLVS 유지보수 담당자용 인수인계서(문서 지도, 결함·변경이 몰린 구성요소, 미종료 결함·보류 REQ·진행 CR·기술 부채, 고객 결정 이력, 예상 문의와 답변 근거, 환경·접근, 만료 일정, 인계 세션과 확인)를 저장소 문서와 git 이력에서 모으고, `--target-org` 를 주면 구축 인력 계정과 실행 사용자(스케줄 작업, 대시보드 실행 사용자, 권한·그룹, Named Credential, 인증서 만료)를 읽기 전용으로 점검한다. `점검` 모드는 Salesforce 정기 릴리스(연 3회) 전후와 분기 점검용 읽기 전용 점검(API 버전 분포, 오래된 API 버전, Process Builder·Workflow 잔존, 스케줄 작업 상태, 실패 비동기 작업, 시스템 로그 오류 건수, 라이선스)을 한다. 오픈 후 안정화 종료, 유지보수 담당자 인계, 운영팀 인계, 정기 릴리스 대비에 사용한다.
when_to_use: '"운영 매뉴얼 만들어줘", "유지보수 인수인계서 써줘", "SM 인계 자료 만들어줘", "인계 전에 계정·실행 사용자 점검해줘" 라고 할 때.'
argument-hint: "매뉴얼 | 인수인계 [--target-org <운영 alias>] | 점검 --target-org <alias>"
---

# 운영 인수인계 · 유지보수 인수인계 · 정기 점검

입력: $ARGUMENTS

| 첫 단어 | 결과 | 읽는 사람 | Org 접속 |
| --- | --- | --- | --- |
| `매뉴얼` | `docs/handover/operations-manual.md` (있으면 갱신, 변경 이력 행 추가) | 고객 운영팀 | 없음 |
| `인수인계` | `docs/handover/sm-handover.md` (있으면 갱신, 변경 이력 행 추가) | CLVS 유지보수 담당자 | `--target-org` 를 줄 때만 읽기 전용 조회 |
| `점검` | `docs/handover/checks/<YYYY-MM-DD>_<alias>.md` | PL·유지보수 담당자 | 읽기 전용 조회 |

## 매뉴얼

`templates/operations-manual-template.md` 양식으로 쓴다. 각 절은 아래 자료에서 가져오고, 자료가 없는 절은 "자료 없음 — {담당}에게 확인" 으로 둔다. 추측으로 채우지 않는다.

| 절 | 자료 |
| --- | --- |
| 시스템 구성 | 기준 설계 README(객체 목록·ERD), `automation.md` 진입점, `docs/org/overview.md` |
| 사용자·권한 | 기준 설계 `security.md` (PSG·직무), `docs/roles.md` 운영 담당. 사용자 추가·비활성화·PSG 할당 절차를 Setup 화면 경로로 적는다 |
| 시스템 로그 | CLVS Core `logger` 설치 시: `PS_LogViewer` 할당, `SystemLog__c` 목록 보기, 오류 추적 순서, `SystemLogPurgeBatch` 보관 기간. 고객사 로그 프레임워크면 `client-conventions.md` |
| 배치·스케줄 | `automation.md` §4 — 작업마다 이름, 주기, 실행 사용자, 실패 시 확인(Apex Jobs·Scheduled Jobs 화면), 재실행 방법(익명 Apex 문장은 "운영 담당자가 직접 실행" 으로 명시) |
| 연동 | `automation.md` §5 + `docs/design/interfaces/` §7 오류·재처리, §3 인증 갱신 주기(인증서 만료일은 "확인 필요") |
| 배포·롤백 | `docs/release/README.md`, `docs/git-workflow.md`, 최근 변경 이력서의 롤백 절 |
| 정기 작업 | 정기 릴리스 점검(이 skill `점검`), 인증서·비밀번호 만료, 라이선스 갱신, Sandbox refresh 주기 |
| 연락 체계 | `docs/roles.md` 담당자 표, cutover 계획 §4 (이름·연락처는 사람이 채운다) |

- 고객 운영팀에 전달하는 문서다. 개인정보·비밀값·내부 메모를 넣지 않는다. 화면 경로는 고객 Org 언어(한국어 Setup 메뉴 이름)로 쓴다.

## 인수인계

구축팀이 CLVS 유지보수 담당자에게 넘기는 문서다. 유지보수 담당자가 고객 문의를 받았을 때 **어디를 보면 되는지, 무엇이 아직 끝나지 않았는지, 왜 이렇게 만들었는지**를 한곳에서 찾게 하는 것이 목적이다. `templates/sm-handover-template.md` 양식으로 쓴다.

운영 매뉴얼(`매뉴얼`)과 내용이 겹치는 절차(사용자 추가, 배치 재실행, 연동 재처리)는 다시 쓰지 않고 운영 매뉴얼의 절을 링크한다. 운영 매뉴얼이 없으면 먼저 `매뉴얼` 을 실행하라고 안내하고, 인수인계서는 계속 쓴다.

### 쓰는 원칙

- 저장소 문서·git 이력에 있는 것만 쓴다. 자료가 없는 칸은 "자료 없음 — {담당}에게 확인" 으로 둔다. 원인·의도를 추측해 채우지 않는다.
- 고객 저장소에 커밋되는 문서다. 고객이 읽어도 되는 내용만 쓴다 — 고객사 직원 평가, 계약 금액·단가, 내부 공수·인력 평가, 비밀값, 레코드 값, 개인 연락처를 넣지 않는다. 이런 내용이 필요하면 PM 이 사내 위치에 따로 둔다고 요약에 적는다.
- 상태를 바꾸지 않는다. 결함·REQ·CR·기준 설계 행의 상태는 읽기만 하고, 정리가 필요한 항목은 "인계 전 정리 제안" 으로 요약에 적는다 (상태 변경 권한은 `docs/roles.md` §4).
- 사람이 채우는 칸(유지보수 범위·SLA·문의 채널, 이름·연락처, 인계 세션 일정, 확인 서명)은 비워 두고 `{…}` 표시를 남긴다.
- 문서가 이미 있으면 사람이 채운 칸은 그대로 두고, Claude 가 모으는 절만 다시 만든다. §13 변경 이력에 행을 추가한다.
- §12.3 확인이 끝나면 PL이 `.claude/clvs.json` 의 `phase` 를 `"maintenance"` 로 바꾼다 (Claude 는 PL 이 지시할 때만 바꾼다). 그 뒤 세션 시작 안내가 inquiry·hotfix 중심으로 바뀌고 문의 원장·§10 만료·정기 점검 시기를 알린다.

### 1. 자료 수집 (Org 접속 없음)

| 절 | 자료 |
| --- | --- |
| 머리말 | `.claude/clvs.json` `client`·`orgs`, 기준 설계 README 버전, 최근 릴리스 태그(아래 명령), `docs/release/README.md` 이력 표, `.claude/skills/clvs-salesforce/SOURCE`(플러그인 버전), `.claude/clvs.json` `core.version` |
| §1 범위 | `docs/requirements/README.md` 영역별 REQ 수와 상태별 건수, `제외`·`보류` REQ 와 비고. 유지보수 범위·SLA·문의 채널은 사람이 채운다 |
| §2 문서 지도 | 양식의 표에서 경로가 실제로 있는지만 확인해 "있음 / 없음" 을 적는다 |
| §3.1 영역 요약 | 기준 설계 README 객체 목록, `automation.md` 객체별 진입점·§4 배치·§5 연동, `docs/design/` 설계서 목록 |
| §3.2 주의 구간 | git 이력(아래 명령): `[DEF-…]`·`[CR-…]` 커밋이 바꾼 파일을 구성요소 이름(클래스·Flow·객체)으로 묶어 횟수 상위 10개 |
| §3.3 고유 규칙 | `.claude/rules/client-conventions.md`, CLAUDE.md "하지 말 것" 중 고객사 고유 항목 |
| §4.1 미종료 결함 | `docs/test/defects.md` 에서 상태가 `종료`·`결함아님`·`CR전환` 이 아닌 행 (`보류` 포함), 심각도 순 |
| §4.2 요구·변경 | `docs/requirements/README.md` 의 `보류` REQ, CR 표의 `검토중` CR, `승인` 인데 대상 REQ 가 `배포완료` 가 아닌 CR |
| §4.3 기준 설계 | `docs/design/baseline/` 의 `잠정`·`설계`·`변경중` 행, README §3 미결 |
| §4.4 기술 부채 | 최근 `docs/handover/checks/` 점검 결과(오래된 API 버전, Process Builder·Workflow 잔존, 반복 실패 작업), 최근 변경 이력서의 검증 결과(Code Analyzer·커버리지 예외), `client-conventions.md` 의 Core 대체·Core 파일 수정 기록, `force-app` 의 `TODO`·`FIXME`·`HACK` 주석 수와 위치(아래 명령) |
| §4.5 알려진 제약 | 결함 원인 `표준 기능 제약` 행, ADR 중 표준 기능 한계로 정한 결정 |
| §5 결정 이력 | `docs/decisions/` ADR, 결함 `결함아님` 행의 근거, `반려` CR 사유, 기준 설계 README 변경 이력의 주요 결정 |
| §6 예상 문의 | `결함아님` 판정(사용자가 결함으로 오해한 동작), 원인 `요구사항`·`표준 기능 제약` 결함, `반려`·`보류` 된 요청, UAT 결함 중 사용법 문의였던 것, `docs/sm/inquiries/` 의 종료된 `사용법` 문의(유지보수 중 다시 만들 때). 행마다 근거 문서를 단다. 근거 없는 답변은 쓰지 않는다 |
| §7 환경·접근 | `.claude/clvs.json` `orgs`·`git.branchOrgs`, `docs/org/overview.md`, `docs/git-workflow.md` §6(GitHub 설정·Environments), `docs/design/interfaces/` §3 인증 |
| §10 만료·정기 | 운영 매뉴얼 §7, 인터페이스 정의서 §3(인증서·토큰 갱신), §8 점검 결과의 인증서 만료일. 날짜를 모르면 "확인 필요" |
| §11 연락 체계 | `docs/roles.md` 담당자 표의 역할 구분만 가져오고 이름·연락처는 사람이 채운다 |
| §12 인계 세션 | 양식의 기본 주제를 두고 일정·참석·완료는 사람이 채운다. 인수자 확인 질문은 이 문서의 "자료 없음"·"확인 필요" 칸을 모아 초안으로 만든다 |

git 명령 (bash 예. PowerShell 이면 같은 뜻으로 바꿔 실행한다):

```
git tag -l "release-*" --sort=-creatordate
git log --no-merges --grep="\[DEF-" --name-only --format= -- force-app
git log --no-merges --grep="\[CR-" --name-only --format= -- force-app
git grep -n -E "TODO|FIXME|HACK" -- force-app
```

### 2. 계정·실행 사용자 점검 (`--target-org` 를 줄 때, 읽기 전용)

구축 인력 계정을 비활성화하면 그 계정으로 예약된 스케줄 작업이 멈추고, 그 계정이 실행 사용자인 대시보드·기본 워크플로 사용자 설정 때문에 비활성화 자체가 막히기도 한다. 계정을 회수하기 **전에** 무엇을 옮겨야 하는지 찾는 점검이다.

- 운영 Org 가 대상이다. 비운영 Org(UAT 등)에도 구축 인력 계정이 있으면 alias 마다 다시 실행한다.
- **조회만** 한다 — 사용자 동결·비활성화, 스케줄 재예약, 권한 해제, 설정 변경을 하지 않는다. 조치는 §9 회수 계획에 적고 고객 관리자(또는 배포 담당자)가 REQ 로 진행한다.
- 사용자 이름·이메일·전화번호는 꺼내지 않는다. 계정은 `Username` 과 Id 로만 적는다.

**2-1. 점검 대상 계정** — 구축 인력(CLVS·협력사)의 `Username` 목록을 사용자에게 받는다. 문서 §8.1 에 이미 있으면 그것을 쓴다. 도메인 같은 패턴으로 짐작하지 않는다.

```
sf data query -q "SELECT Id, Username, IsActive, UserType, Profile.Name, LastLoginDate FROM User WHERE Username IN ('a@…','b@…')" --target-org <alias>
```

`User` 는 설정 객체가 아니어서 운영 Org 에서는 guard-sf-org 가 확인 창을 띄운다. "구축 인력 계정의 활성 여부만 조회" 라고 이유를 말하고 사람의 승인을 받는다. 거부하면 2-2 를 Id 없이 진행하고, 사용자 Id 와 계정 대조는 사람이 화면(설정 → 사용자)에서 한다고 적는다.

**2-2. 실행 사용자·소유자 조회** — 모두 설정 객체·Tooling API 조회라 확인 창 없이 통과한다. 2-1 의 Id 를 `<ids>` 에 넣는다.

| # | 항목 | 명령 (예) | 판단 |
| --- | --- | --- | --- |
| 1 | 예약된 작업의 실행 사용자 | `sf data query -q "SELECT CronJobDetail.Name, CronJobDetail.JobType, State, NextFireTime, OwnerId FROM CronTrigger" --target-org <alias>` | `OwnerId` 가 구축 인력 → **이전 필요**. 운영 매뉴얼 §4 의 실행 사용자와 다르면 함께 적는다 |
| 2 | 최근 비동기 작업 제출자 (30일) | `… -q "SELECT CreatedById, JobType, ApexClass.Name, COUNT(Id) FROM AsyncApexJob WHERE CreatedDate = LAST_N_DAYS:30 GROUP BY CreatedById, JobType, ApexClass.Name"` | 구축 인력이 수동으로 돌리던 작업이 있으면 운영 매뉴얼에 재실행 담당을 정해야 한다 |
| 3 | 대시보드 실행 사용자 | `… -q "SELECT Title, FolderName, RunningUserId FROM Dashboard WHERE Type = 'SpecifiedUser'"` | `RunningUserId` 가 구축 인력 → **이전 필요** |
| 4 | 구축 인력의 권한 | `… -q "SELECT AssigneeId, PermissionSet.Name, PermissionSetGroup.DeveloperName FROM PermissionSetAssignment WHERE AssigneeId IN (<ids>) AND PermissionSet.IsOwnedByProfile = false"` | 회수 대상 목록. `security.privilegedPermissionSets` 에 든 관리자 PS 는 따로 표시 |
| 5 | 구축 인력의 그룹·큐 | `… -q "SELECT Group.DeveloperName, Group.Type, UserOrGroupId FROM GroupMember WHERE UserOrGroupId IN (<ids>)"` | 큐에 남아 있으면 레코드가 계속 배정될 수 있다 — 회수 대상 |
| 6 | Named Credential | `… -q "SELECT DeveloperName, Endpoint FROM NamedCredential"` | 인증 주체(사용자별·Named Principal)와 OAuth 승인 사용자는 화면에서 확인 (2-3) |
| 7 | 인증서 만료 | `sf data query --use-tooling-api -q "SELECT DeveloperName, ExpirationDate FROM Certificate" --target-org <alias>` | 90일 안에 만료 → §10 에 올린다. 조회가 실패하면 "설정 → 인증서 및 키 관리 화면 확인" 으로 적는다 |

- 쿼리가 실패하면(필드·객체가 그 API 버전에 없음 등) 그 행은 "확인 불가 — {오류 요약}" 으로 적고 다음 항목으로 넘어간다.
- 결과의 Id 는 2-1 표와 대조해 `Username` 으로 바꿔 적는다. 구축 인력이 아닌 Id 는 "고객 사용자" 로만 적는다.

**2-3. 화면 확인 항목 (사람)** — 조회로 확인할 수 없는 설정이다. Claude 는 체크리스트로만 적고 결과는 사람이 채운다.

- 프로세스 자동화 설정의 기본 워크플로 사용자
- Apex 예외 이메일 수신자 (구축 인력 메일이면 고객 운영 담당·유지보수 담당으로)
- 승인 프로세스의 지정 승인자, 할당 규칙·에스컬레이션 규칙의 대상 사용자
- Case·Lead 설정의 기본 담당자, Web-to-Lead·Web-to-Case 기본 생성자
- 이메일 경고·보고서 구독의 수신자
- Named Credential·External Credential 의 인증 주체, Connected App 의 OAuth 승인 사용자 (연동 사용자가 구축 인력 계정이면 연동이 멈춘다)
- GitHub 저장소 권한, Environments secrets(JWT Connected App·인증서) 등록자, CI 에 쓰는 Org 사용자

**2-4. 판단과 기록** — 결과를 양식 §8 에, 조치를 §9 에 쓴다.

- 구축 인력이 실행 사용자·소유자인 항목은 "이전 필요" 로 표시하고, 옮길 대상(고객 운영 담당·통합 사용자)은 "{고객 결정}" 으로 둔다.
- §9 회수 순서는 이전 → 동결(설정 → 사용자 → 동결) → 이상 없음 확인 → 비활성화·권한 제거로 제안한다. 실행은 고객 관리자, 예정일은 사람이 채운다.
- 이전 필요 항목이 있는데 회수 예정일이 먼저면 요약 맨 위에 경고로 적는다.

## 점검 (읽기 전용)

`--target-org` 필수. 운영 Org 도 대상이 될 수 있으므로 **조회만** 한다 — 배포·데이터 변경·작업 재실행·스케줄 변경을 하지 않는다. 모든 조회는 집계·설정 객체·Tooling API 로 한다 (guard-sf-org 가 확인 없이 통과시키는 범위). 레코드 값은 조회하지 않는다.

| # | 항목 | 명령 (예) | 판단 |
| --- | --- | --- | --- |
| 1 | Org API 버전 · 프로젝트 기준 | `sf org display --target-org <alias> --json` 의 apiVersion, `sfdx-project.json` sourceApiVersion | 차이가 3 이상이면 상향 검토 |
| 2 | Apex API 버전 분포 | `sf data query --use-tooling-api -q "SELECT ApiVersion, COUNT(Id) FROM ApexClass WHERE NamespacePrefix = null GROUP BY ApiVersion" --target-org <alias>` (Trigger 도 같은 방식) | 40.0 이하는 retire 일정 위험(`sf-architect` 기준), 67.0 미만은 user mode 전환 계획 |
| 3 | Process Builder · Workflow 잔존 | `… -q "SELECT ProcessType, COUNT(Id) FROM FlowDefinitionView WHERE IsActive = true GROUP BY ProcessType"` | `Workflow` 가 있으면 Flow 전환 대상 |
| 4 | 스케줄 작업 | `sf data query -q "SELECT CronJobDetail.Name, State, NextFireTime, PreviousFireTime FROM CronTrigger" --target-org <alias>` | `automation.md` §4 와 비교: 빠진 작업, 멈춘 작업(`State` ≠ WAITING/ACQUIRED) |
| 5 | 실패한 비동기 작업 (30일) | `… -q "SELECT ApexClass.Name, JobType, COUNT(Id) FROM AsyncApexJob WHERE Status = 'Failed' AND CreatedDate = LAST_N_DAYS:30 GROUP BY ApexClass.Name, JobType"` | 반복 실패 클래스 |
| 6 | 시스템 로그 오류 건수 (Core) | `SystemLog__c` 의 오류 수준 `SELECT COUNT()` (필드 이름은 `force-app/` 의 객체 정의에서 확인) | 직전 점검 대비 증가 |
| 7 | 라이선스 | `… -q "SELECT Name, TotalLicenses, UsedLicenses FROM UserLicense"` | 사용률 90% 이상 |
| 8 | 정기 릴리스 | 사용자에게 다음 릴리스 일정·Release Updates 화면 확인을 요청 (Claude 가 Org 설정을 바꾸지 않는다). 공개 릴리스 노트에서 프로젝트 사용 기능 관련 변경을 찾을 때는 WebSearch 를 쓴다 | 영향 항목 목록 |

- 결과는 `templates/check-template.md` 양식으로 쓴다. 직전 점검 파일이 있으면 증감을 적는다.
- 조치가 필요한 항목은 "조치 제안" 으로만 적고, 실제 조치는 REQ(유지보수 요청)나 CR 로 진행한다.

## 마지막 요약

- 매뉴얼: 채운 절 / "자료 없음" 절과 확인 담당
- 인수인계: (경고가 있으면 맨 위) 미종료 결함 수(심각도별), 보류 REQ·진행 CR 수, 기술 부채 항목 수, 예상 문의 행 수, "자료 없음"·"확인 필요" 칸 수와 담당, 계정 점검을 했으면 이전 필요 항목 수와 회수 대상 계정 수, 인계 전 정리 제안(상태 정리가 필요한 결함·REQ·기준 설계 행), 사내 위치로 옮길 내용이 있으면 그 사실, §12.3 확인 뒤 `phase` 전환 안내
- 점검: 위험 항목 수, 직전 대비 변화, 조치 제안
