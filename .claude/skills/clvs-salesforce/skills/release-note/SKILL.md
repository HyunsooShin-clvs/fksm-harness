---
name: release-note
description: Git 변경 내역(커밋·diff)과 REQ-ID·DEF-ID를 바탕으로 고객 제출용 배포 변경 이력서(한국어)를 docs/release/ 에 작성한다. `오픈` 모드는 첫 운영 오픈(Cutover) 계획서 — 코드 동결부터 D+3 까지 일정표, Go/No-go 기준, 사용자·권한 준비, 최종 이관, 연동 전환, 스케줄 등록, 롤백 판단 시점 — 를 만든다. 배포 전 승인 요청, 배포 후 이력 정리, 월간 변경 보고, 오픈 준비에 사용한다.
when_to_use: '"배포 이력서 만들어줘", "릴리스 노트 써줘", "이번 배포 변경 목록 정리해줘", "롤백 계획 포함해서 배포 문서 만들어줘", "오픈(Cutover) 계획 세워줘"(오픈) 라고 할 때.'
argument-hint: "[--from <git ref>] [--to <git ref>] [--target-org <alias>] | 오픈 <오픈일 YYYY-MM-DD> [--target-org <운영 alias>]"
---

# 배포 변경 이력서 · 오픈(Cutover) 계획

인자: $ARGUMENTS

| 첫 단어 | 모드 | 결과 |
| --- | --- | --- |
| 없음·`--from`… | 변경 이력서 | `docs/release/<YYYY-MM-DD>_<target-org>.md` |
| `오픈` | 오픈 계획 | `docs/release/cutover-<오픈일>.md` |

## 변경 이력서

- `--from` 이 없으면 최근 릴리스 태그(`git describe --tags --abbrev=0 --match "release-*"`)를 쓰고, 태그가 없으면 `origin/main` 과의 merge-base 를 쓴다. `--to` 기본값은 `HEAD`. 태그 규칙은 아래 "릴리스 태그".

1. `git log --oneline <from>..<to>` 와 `git diff --name-status <from>..<to> -- force-app` 으로 변경을 모은다.
2. 커밋 메시지의 태그로 매핑한다 (형식은 템플릿 `docs/git-workflow.md`).
   - `[REQ-xxx-000]` → 요구사항 (§1).
   - `[DEF-000]` → 결함 조치 (§2). `docs/test/defects.md` 에서 요약·심각도·발견 회차·관련 REQ 를 가져온다. `[REQ-SAL-001][DEF-012]` 처럼 둘 다 있으면 양쪽에 넣는다.
   - `[CR-000]` → §1 의 해당 REQ 행 비고에 CR-ID, `[IF-xxx-000]` → §1 비고에 인터페이스 정의서 링크.
   - `[CMN]` 은 공통 작업(하네스 반영·Core·설정)으로 따로 모은다. 태그가 없는 변경은 "요구사항 미매핑" 으로 표시한다. DEF 태그만 있는 커밋은 미매핑이 아니다.
3. 파일 경로를 메타데이터 유형/API Name 으로 바꾸고 A/M/D 를 신규/수정/삭제로 표기한다.
4. `deploy-check` 결과(테스트, validate Job ID)가 대화나 `reports/` 에 있으면 포함한다.
5. `templates/release-template.md` 양식으로 `docs/release/<YYYY-MM-DD>_<target-org>.md` 를 작성하고, `docs/release/README.md` 의 이력 표에 행을 추가한다.
   §7 "배포 후 확인" 은 비워 두고, 반영 뒤 `/clvs-salesforce:deploy-check 사후` 로 채운다고 적는다.
6. 수동 작업(Post-deploy: 권한 부여, Picklist 값, 데이터 업데이트, 스케줄 등록)과 롤백 방법은 빠짐없이 적고, 모르는 것은 "확인 필요" 로 남긴다.
7. §2 에 넣은 결함은 `docs/test/defects.md` 의 "조치" 열에 이 이력서 파일을 덧붙인다. 결함 상태(`조치완료` 등)는 바꾸지 않는다 — 배포 후 담당 Dev 가 바꾼다.
8. 운영 Org 이력서면 마지막 요약에 배포 후 확인 명령(`/clvs-salesforce:deploy-check 사후 --target-org <alias> --job-id <배포 Job ID>`)과 "운영 반영 후 태그" 명령을 적는다 (아래).

### 릴리스 태그

- 운영 반영이 끝난 `main` 커밋에 `release-<YYYY-MM-DD>` (같은 날 두 번째는 `release-<YYYY-MM-DD>-2`) 주석 태그를 단다: `git tag -a release-2026-11-20 -m "[CMN] 운영 반영 2026-11-20" <커밋>` → `git push origin release-2026-11-20`.
- 태그는 배포 담당자가 운영 반영과 배포 후 확인(이력서 §7)을 마친 뒤 단다. Claude 는 명령을 안내만 하고, 사용자가 지시할 때만 실행한다. 다음 이력서의 `--from` 기준이 된다.

## 오픈 계획 (Cutover)

첫 운영 오픈(Go-live) 또는 큰 단계 오픈 때 한 번 만든다. 증분 배포는 변경 이력서만 쓴다. 사람이 결정할 칸(Go/No-go 판단, 롤백 결정자, 일시)은 비워 두고 Claude 가 채우지 않는다.

1. **범위**: `docs/requirements/README.md` 에서 이번 오픈 대상 REQ(상태 `테스트완료` 이상, 사용자 지정 영역)와 제외·보류 REQ.
2. **오픈 조건 근거** (있는 것만 링크, 없으면 "미준비"로)
   - 테스트: `docs/test/status/` 최신 UAT 현황, 미종료 치명·높음 결함 (`docs/test/defects.md`)
   - 이관: `docs/data-migration/README.md` 대상·순서, `rehearsals/` 최종 리허설(소요 시간·대사 결과·잔여 이슈)
   - 연동: 기준 설계 `automation.md` §5 인터페이스 목록과 `docs/design/interfaces/` 정의서의 "전환" 절 (Named Credential 운영 값, 상대 시스템 전환 시각, 최초 동기화)
   - 권한: 기준 설계 `security.md` PSG, `docs/security/` 최근 security-audit
   - 교육: `docs/training/` 덱 버전
   - 배포: 최근 운영 validate Job ID 와 시작일 (Quick Deploy 10일 안에 오픈 배포가 들어가는지)
3. **일정표**: `templates/cutover-template.md` 의 D-14 ~ D+3 행을 프로젝트에 맞게 채운다. 행마다 담당(역할: `docs/roles.md`), 선행 작업, 예상 소요, 완료 확인 방법을 둔다. 자동화에서 찾아 넣는 행:
   - 스케줄·배치: `automation.md` §4 행마다 "등록" 작업 (CLVS Core 를 썼으면 `SystemLogPurgeBatch` 예약 포함)
   - 이관 우회: 이관 계획의 사전·사후 작업 (`PS_TriggerBypass` 할당·해제, Flow·Validation Rule·Duplicate Rule 비활성화·재활성화, 이메일 Deliverability)
   - 연동: 인터페이스별 전환 작업
   - 사용자: 사용자 생성·PSG 할당·로그인 안내 (CLVS Core 를 썼으면 `PS_LogViewer` 할당)
   - 배포 후 확인: #9·#10·#15·#19 행의 완료 확인 방법은 `deploy-check 사후` 다 (양식에 있다). #19 는 #9 완료 시각을 `--since` 로 다시 돌린다
4. **Go/No-go 기준**: 양식의 기본 기준을 두고, 프로젝트 합의 기준(`docs/test/README.md` §2 의 G6 기준 등)이 있으면 그것으로 바꾼다.
5. **롤백**: 되돌릴 수 없는 지점(Point of no return: 최종 이관 적재 시작, 연동 운영 전환, 사용자 공지)을 일정표에 표시하고, 그 전·후 롤백 방법(배포 롤백은 이전 태그 기준 재배포·destructiveChanges, 데이터는 이관 롤백 절차)을 적는다.
6. `templates/cutover-template.md` 양식으로 `docs/release/cutover-<오픈일>.md` 를 쓰고 `docs/release/README.md` "오픈 계획" 표에 링크한다.

- 운영 Org 에 대한 명령(배포·적재·사용자 생성)은 실행하지 않는다. 계획서의 명령은 배포 담당자가 실행할 형태로 적는다 (guard-sf-org 가 운영 쓰기를 차단한다).
- 오픈 후 안정화(Hypercare) 기간의 결함은 `docs/test/defects.md` 에 발견 `운영` 으로 등록한다 (`/clvs-salesforce:test-scenario 결함`).

## 마지막 요약

- 변경 이력서: REQ·DEF·CR·IF 건수, 미매핑 커밋, 수동 작업 수, "확인 필요" 수, 운영이면 태그 명령
- 오픈 계획: 범위 REQ 수, 미준비 근거 목록, Point of no return, 사람이 정할 칸(Go/No-go 판단자·롤백 결정자·일시)
