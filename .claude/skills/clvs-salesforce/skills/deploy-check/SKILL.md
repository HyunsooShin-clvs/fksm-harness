---
name: deploy-check
description: 배포 전 점검 — 변경 메타데이터로 package.xml 생성, Code Analyzer, SLDS Linter(LWC 변경 시), 권한·공유 변경 확인, Apex 테스트·커버리지, 테스트 현황(SIT·UAT 결함), 대상 Org 의 직접 변경 확인(retrieve 비교), 대상 Org에 대한 validate(검증 배포, 운영은 RunLocalTests)를 순서대로 실행하고 체크리스트로 보고한다. 오래 걸리는 테스트·validate 는 비동기로 시작해 결과를 조회한다. `사후` 모드는 배포 담당자가 반영한 뒤 조회만으로 배포 결과·반영 일치·Flow 활성 상태·수동 작업·배포 후 오류 건수를 확인해 변경 이력서 §7 에 적는다. 실제 운영 배포는 하지 않는다.
argument-hint: "--target-org <alias> [--source-dir force-app | --manifest manifest/package.xml] | 사후 --target-org <alias> [--job-id <배포 Job ID>] [--since <YYYY-MM-DDThh:mm:ssZ>]"
disable-model-invocation: true
---

# 배포 전 점검 · 배포 후 확인

인자: $ARGUMENTS — `--target-org` 는 필수. 없으면 묻는다.

| 첫 단어 | 모드 | 결과 |
| --- | --- | --- |
| 없음·`--target-org`… | 배포 전 점검 (아래 "절차") | 체크리스트, validate Job ID |
| `사후` | 배포 후 확인 (아래 "배포 후 확인") | 변경 이력서 §7 |

## 대상 구분

`.claude/clvs.json` 으로 대상 Org 를 먼저 구분한다. 이 구분이 테스트 레벨과 확인 항목을 정한다.

| 구분 | 판단 | validate 테스트 레벨 | 테스트 현황 기준 |
| --- | --- | --- | --- |
| 운영 | `orgs.production` · `productionDomains` · `productionOrgIds` | `RunLocalTests` (고객 합의 시 `RunSpecifiedTests` — 이력서에 기록) | UAT |
| UAT·QA 등 비운영 | `orgs.nonProduction` | `RunSpecifiedTests` (변경 클래스의 테스트). 릴리스 직전 UAT 반영은 `RunLocalTests` 로 한 번 | UAT 반영이면 SIT |

`git.branchOrgs`(예: `release` → UAT)가 있으면 현재 브랜치·PR 대상과 대상 Org 가 맞는지도 본다. 다르면 알린다.

## 긴 명령 (비동기)

Claude 세션의 셸 명령은 시간 제한(기본 2분, 최대 10분)이 있다. 테스트·validate 는 `--async` 로 시작해 Id 를 받고, 조회 명령으로 결과를 본다. 조회는 1~2분 간격으로, 사용자에게 진행 상황을 알리며 한다.

| 작업 | 시작 | 조회 |
| --- | --- | --- |
| Apex 테스트 | `sf apex run test … --async` → Test Run Id | `sf apex get test --test-run-id <Id> --code-coverage --result-format human` |
| validate | `sf project deploy validate … --async` → Job ID | `sf project deploy report --job-id <Job ID>` (끝나지 않았으면 `InProgress`) |

## 절차

1. **변경 범위**
   - **기준(`<기준>`)** 을 대상 구분으로 정하고 체크리스트에 적는다. 사용자가 `--from` 처럼 기준을 주면 그것을 쓴다.

     | 대상 | 기준 |
     | --- | --- |
     | 운영 | 직전 릴리스 태그 — `git describe --tags --abbrev=0 --match "release-*"` (운영에 반영된 상태). 태그가 없으면(첫 오픈) diff 대신 `--source-dir force-app` 전체를 범위로 하고, 그렇게 했다고 알린다 |
     | UAT·QA 등 비운영 | PR 대상 브랜치(`origin/release`·`origin/develop`, `docs/git-workflow.md`). 모르면 묻는다 |

   - `git status` 로 커밋되지 않은 변경이 있으면 알린다. 변경 파일은 `git diff --name-status -M <기준>...HEAD -- force-app` 으로 모으고 `A`(추가)·`M`(수정)·`D`(삭제)·`R`(이름 변경: 옛 경로 → 새 경로)로 나눈다.
   - **기존 매니페스트를 그대로 쓰지 않는다.** `manifest/package.xml` 이 이미 있으면 그 파일의 구성요소 수·수정 시각과 이번 범위(A·M·R 새 경로)의 구성요소 수를 나란히 보여 주고 다시 만들지 묻는다 (사람이 손으로 만든 매니페스트일 수 있다). 사용자가 `--manifest` 로 지정했으면 그 파일을 쓰되, 이번 범위에서 빠진 구성요소가 있으면 알린다.
   - 다시 만들거나 없을 때: `sf project generate manifest --source-dir <A·M·R 새 경로...> --name package --output-dir manifest`. 만든 뒤 매니페스트 구성요소를 A·M·R 목록과 대조해 빠진 것을 알린다.
   - **삭제·이름 변경** (`D`, `R` 의 옛 경로)이 있으면 아래를 한다. 없으면 체크리스트에 "없음" 으로 적는다.
     - 경로를 메타데이터 유형·API Name 으로 바꿔 표로 보여 준다 (변환은 release-note 3단계와 같다): 유형 / API Name / 구분(`삭제` · `이름 변경 — 옛 이름`) / 커밋. LWC·Aura 번들이나 정적 리소스처럼 **구성요소 안의 파일 일부만** 지워진 경우는 구성요소 수정이지 삭제가 아니다 — A·M 쪽으로 옮긴다. `-meta.xml` 과 본문이 함께 지워져야 구성요소 삭제다.
     - 이름 변경은 Salesforce 에서 "새 구성요소 생성 + 옛 구성요소 삭제" 다. 필드·객체 이름 변경이면 데이터가 새 필드로 옮겨지지 않는다고 알리고, 의도한 것인지와 데이터 이관·수동 작업(이력서 §5) 필요 여부를 묻는다.
     - `destructiveChangesPost.xml` 초안(XML)을 **대화에 보여 준다**. 기본은 Post(이번 배포로 참조를 먼저 없앤 뒤 삭제)다. 참조하는 쪽이 아닌 삭제 대상이 먼저 지워져야 배포가 되는 경우(예: 같은 API Name 으로 다른 유형을 만드는 경우)만 Pre 를 제안한다.
     - 필드·객체·Custom Metadata 레코드 삭제는 데이터도 지운다고 적고, 이력서 §6 롤백 계획(데이터 백업·복원 방법)에 넣을 내용을 제안한다.
     - 초안을 파일로 쓰는 것은 사용자가 지시할 때만 `manifest/destructiveChangesPost.xml`(또는 `Pre`)에 쓴다. guard-config-edit 가 확인 창을 띄운다. 파일이 있으면 7단계 validate 에 함께 붙인다. 삭제를 실행하지 않는다.
2. **정적 분석**
   ```bash
   sf code-analyzer run --workspace . --target <변경 파일 또는 폴더> --rule-selector Recommended --severity-threshold 2 --output-file reports/code-analyzer.html
   ```
   - Severity 1~2(Critical/High) 위반이 있으면 중단하고 목록을 보고한다.
   - **SLDS Linter** (0.21.0) — 변경 범위에 `lwc/`·`aura/` 파일이 있을 때. 변경된 컴포넌트 폴더만 본다:
     ```bash
     npx @salesforce-ux/slds-linter lint <변경 컴포넌트 폴더...>
     ```
     - 프로젝트에 devDependency 로 설치돼 있으면 그 버전을, 없으면 npx 가 내려받는다 (설치 확인이 뜨면 사용자에게 맡긴다). 네트워크·npm 오류로 실행하지 못하면 체크리스트에 `실행 불가` 로 적고 다음 단계로 간다.
     - error·warning 건수와 규칙별 대표 위치를 보고한다. Code Analyzer 와 달리 자동으로 중단하지 않는다 — error 가 있으면 목록을 보여 주고 고친 뒤 진행할지 묻는다 (기존 Org 에서 retrieve 한 컴포넌트의 오래된 위반일 수 있다).
     - `--fix` 는 실행하지 않는다 (이 skill 은 코드를 바꾸지 않는다). 고치려면 개발자가 `--fix` 후 결과를 확인하도록 안내한다 (`clvs-lwc-standards` §6.3).
3. **권한·공유 변경 확인** — 변경 파일에 `permissionsets/`, `permissionsetgroups/`, `mutingpermissionsets/`, `profiles/`, `sharingRules/`, 객체 `sharingModel` 변경이 있을 때
   - 새 필드가 있는데 같은 변경에 그 필드의 `fieldPermissions` 가 어느 PS에도 없으면 알린다 (배포해도 아무에게도 보이지 않는다).
   - Profile 의 객체·필드 권한 추가, 고위험 시스템 권한, OWD 변경은 `check-metadata-edit` 기준으로 다시 확인하고, 기준 설계 `security.md` 근거를 표로 붙인다.
   - OWD 변경이 있으면 공유 재계산 시간과 배포 시간대를 수동 작업·위험에 적는다.
   - 운영 배포 전이면 `/clvs-salesforce:security-audit --target-org <alias>` 실행을 권한다 (이 skill 안에서 대신 돌리지 않는다).
4. **테스트 (비운영 Org)**
   ```bash
   sf apex run test --test-level RunLocalTests --code-coverage --result-format human --async --target-org <sandbox-alias>
   sf apex get test --test-run-id <Id> --code-coverage --result-format human --target-org <sandbox-alias>
   ```
   - 실패 테스트 0건, 변경 클래스별 커버리지 85% 이상을 확인한다.
   - validate 를 `RunSpecifiedTests` 로 할 때 쓸 테스트 클래스 목록을 여기서 정한다: 변경 클래스마다 그 클래스를 커버하는 테스트(`<Class>Test` 이름 규칙, 없으면 커버리지 결과로 찾는다). 지정 테스트만으로 **배포 대상 클래스·Trigger 각각 75%** 를 넘어야 validate 가 통과한다.
5. **테스트 현황** — `docs/test/` 가 있을 때
   - 대상 구분의 "테스트 현황 기준" 단계로 본다. 모르면 묻는다.
   - `docs/test/status/` 의 그 단계 최근 현황 파일과 작성일, `docs/test/defects.md` 의 미종료(`등록`·`분석중`·`조치중`·`조치완료`·`재오픈`) `치명`·`높음` 결함 수를 체크리스트에 넣는다.
   - 현황 파일이 없거나 오래됐으면 `/clvs-salesforce:test-scenario 현황 <SIT|UAT>` 를 권한다. 종료 기준 충족 여부는 PL(SIT)·PM과 고객(UAT)이 정하므로 판단하지 않는다.
6. **Org 직접 변경 확인** — 대상이 UAT·운영이고 변경 메타데이터가 있을 때
   - 고객·관리자가 대상 Org 에서 직접 바꾼 설정(Layout, Picklist 값, Flow, 권한)을 이번 배포가 덮어쓰는지 본다.
   - 임시 폴더로 retrieve: `sf project retrieve start --manifest manifest/package.xml --target-org <alias> --target-metadata-dir reports/org-snapshot/<alias> --unzip` (프로젝트 소스는 바꾸지 않는다). 그 뒤 로컬 소스와 비교한다 (`git diff --no-index` 또는 파일별 비교, source 형식 변환이 필요하면 `sf project convert mdapi --root-dir … --output-dir reports/org-snapshot/<alias>-source`).
   - 차이가 있는 구성요소마다: 로컬이 새 변경(이번 배포 내용)인지, Org 에만 있는 변경인지 구분해 보여준다. Org 에만 있는 변경은 덮어쓰기 전에 사용자에게 묻고, 살릴 것은 retrieve 해 `cmn/` 브랜치로 커밋하도록 안내한다 (`docs/git-workflow.md` §8).
   - `reports/org-snapshot/` 은 커밋하지 않는다 (`.gitignore` 의 `reports/`). 메타데이터만 받고 레코드 데이터는 받지 않는다.
7. **검증 배포 (validate)**
   ```bash
   # 운영
   sf project deploy validate --manifest manifest/package.xml --target-org <alias> --test-level RunLocalTests --async
   # 비운영
   sf project deploy validate --manifest manifest/package.xml --target-org <alias> --test-level RunSpecifiedTests --tests <TestClass1> --tests <TestClass2> --async
   sf project deploy report --job-id <Job ID> --target-org <alias>
   # 삭제 목록 파일이 있으면 위 validate 에 덧붙인다
   #   --post-destructive-changes manifest/destructiveChangesPost.xml (또는 --pre-destructive-changes manifest/destructiveChangesPre.xml)
   ```
   - 1단계에서 삭제·이름 변경이 있었는데 삭제 목록 파일이 없으면, validate 전에 "삭제 없이 진행" 인지 다시 확인한다 (옛 구성요소가 Org 에 남는다).
   - 운영 Org 대상이면 validate 까지만 한다. 성공한 Job ID 와 **validate 시작 시각**을 기록한다 (Quick Deploy 는 시작 후 10일 안에, 배포 담당자가 직접 실행).
8. **보고** — 아래 체크리스트를 채워 보여주고, `/clvs-salesforce:release-note` 로 변경 이력서를 만들지, `/clvs-salesforce:pr` 로 PR 설명을 만들지 묻는다. 운영·UAT 대상이면 반영 뒤 `/clvs-salesforce:deploy-check 사후 --target-org <alias>` 로 확인하도록 안내한다.

| 항목 | 결과 |
| --- | --- |
| 대상 구분 / 테스트 레벨 | {운영 · RunLocalTests / UAT · RunSpecifiedTests} |
| 변경 기준 / 매니페스트 | {release-2026-11-13 / origin/develop / 전체(태그 없음)} · {새로 생성 / 기존 파일 사용 — 빠진 구성요소 n} |
| 변경 메타데이터 수 (추가·수정 / 삭제 / 이름 변경) | |
| 삭제 목록 (destructiveChanges) | {없음 / Post n건 — 파일 있음·초안만 / 삭제 없이 진행(사용자 확인)} |
| Code Analyzer Critical/High | |
| SLDS Linter (LWC·Aura 변경 시) | {해당 없음 / error n · warning n / 실행 불가} |
| 권한·공유 변경 (PS·PSG·Profile·Sharing Rule·OWD) | |
| 신규 필드 FLS 누락 | |
| 테스트 실패 | |
| 커버리지 85% 미달 클래스 | |
| Org 직접 변경 (덮어쓸 구성요소) | {없음 / n건 — 사용자 결정} |
| validate 결과 / Job ID / 시작 시각 | |
| 수동 작업 필요 (PS·PSG 할당, 공유 재계산, 데이터 등) | |
| 최근 security-audit (운영 배포 전) | {docs/security/ 파일 / 없음} |
| 테스트 현황 (UAT 반영: SIT, 운영: UAT) | {docs/test/status/ 파일·작성일 / 없음} · 미종료 치명 {n} · 높음 {n} |

`guard-sf-org` hook 이 운영 Org 쓰기를 차단하므로, 차단 메시지가 나오면 우회하지 말고 사용자에게 릴리스 절차(배포 담당자 직접 실행)를 안내한다.

## 배포 후 확인 (`사후`)

배포 담당자가 운영(또는 UAT)에 반영한 뒤 실행한다. 첫 오픈이면 D-day 배포 직후와 D+1 에, 증분 배포면 반영 직후에 한 번 돌린다.

**조회만 한다.** 배포·데이터 변경·권한 할당·스케줄 등록·작업 재실행·Flow 활성화를 하지 않는다. 문제를 찾으면 보고만 하고, 조치는 배포 담당자가 이력서 §5·§6 대로 한다. 모든 명령은 guard-sf-org 가 확인 없이 통과시키는 범위(배포 결과 조회, 메타데이터 retrieve, 집계, 설정 객체)다. 레코드 값(사용자 이름, 로그 메시지, 업무 데이터)은 조회하지 않는다.

### 입력

- **이력서**: `docs/release/` 에서 대상 Org 의 최신 이력서. 없거나 여러 개면 묻는다. §3 변경 메타데이터, §5 수동 작업, §6 롤백 판단 기준을 쓴다.
- **배포 Job ID**: `--job-id` → 이력서 §7 → 대화 순. 없으면 묻는다. Quick Deploy 는 validate 와 **다른 새 Job ID** 를 낸다.
- **기준 시각** `--since`: 배포 완료 시각(UTC, SOQL 날짜 형식 `2026-11-20T09:00:00Z`). 없으면 1단계 결과의 완료 시각을 쓴다. D+1 처럼 다시 돌릴 때는 같은 기준 시각을 준다.
- **첫 오픈**: `docs/release/cutover-*.md` 가 있으면 일정표 #9·#10·#15·#16·#19 행의 확인 근거로도 쓴다.

### 절차

1. **배포 결과**
   ```bash
   sf project deploy report --job-id <배포 Job ID> --target-org <alias> --json
   ```
   - `status` 가 `Succeeded` 인지, 구성요소 성공·실패 수, 완료 시각(`completedDate`)을 기록한다.
   - `checkOnly` 가 `true` 면 validate Job ID 를 넣은 것이다. 실제 배포 Job ID 를 다시 묻는다.
   - `Failed`·`SucceededPartial`·`Canceled` 면 여기서 멈추고 실패 구성요소와 메시지를 보고한다. 롤백 여부는 배포 담당자가 이력서 §6 기준으로 정한다.
2. **반영 일치** — 이력서 §3 의 구성요소가 Org 에 그대로 들어갔는지 본다.
   - 배포한 범위의 매니페스트(배포에 쓴 `manifest/package.xml`, 없으면 이력서 §3 으로 `sf project generate manifest` — 프로젝트 소스는 바꾸지 않는다)로 임시 폴더에 retrieve:
     ```bash
     sf project retrieve start --manifest manifest/package.xml --target-org <alias> --target-metadata-dir reports/org-snapshot/<alias>-post-<YYYYMMDD> --unzip
     ```
   - 배포한 커밋(이력서 "변경 범위" 의 `to`, 운영이면 `main` 머지 커밋)의 로컬 소스와 비교한다. 방법은 배포 전 점검 6단계와 같다.
   - 구성요소마다 `일치` / `다름` / `없음` 으로 적는다. retrieve 가 붙이는 기본값·요소 순서 차이처럼 내용이 같은 것은 `형식 차이` 로 따로 둔다.
   - 삭제 배포(destructiveChanges)한 구성요소는 retrieve 결과에 **없어야** 한다. 있으면 `삭제 안 됨` 으로 적는다.
3. **활성 상태** — 이력서 §3 에 Flow·Trigger 가 있을 때
   ```bash
   sf data query -q "SELECT ApiName, ActiveVersionId, LatestVersionId FROM FlowDefinitionView WHERE ApiName IN ('<Flow1>','<Flow2>')" --target-org <alias>
   sf data query -q "SELECT Name, Status FROM ApexTrigger WHERE Name IN ('<Trigger1>')" --target-org <alias>
   ```
   - Flow 는 `ActiveVersionId` 가 비었거나 `LatestVersionId` 와 다르면 표시한다. 의도한 비활성(이관 기간 등)인지는 이력서 §5 와 대조해 적는다.
   - Trigger 는 `Status` 가 `Active` 가 아니면 표시한다.
4. **수동 작업 확인** — 이력서 §5 행마다, 조회로 확인할 수 있는 것만 본다. §5 의 "완료" 체크는 바꾸지 않는다 (배포 담당자가 한다).

   | 작업 | 조회 (예) | 확인 |
   | --- | --- | --- |
   | PS·PSG 할당 | `sf data query -q "SELECT PermissionSetGroup.DeveloperName, PermissionSet.Name, COUNT(Id) FROM PermissionSetAssignment WHERE PermissionSet.Name IN ('<PS>') OR PermissionSetGroup.DeveloperName IN ('<PSG>') GROUP BY PermissionSetGroup.DeveloperName, PermissionSet.Name" --target-org <alias>` | 할당 건수만. 예상 인원은 이력서·사용자 할당표에서. 누구에게 할당됐는지(사용자 이름)는 조회하지 않는다 |
   | 스케줄·배치 등록 | `sf data query -q "SELECT CronJobDetail.Name, State, NextFireTime FROM CronTrigger WHERE CronJobDetail.JobType = '7'" --target-org <alias>` | 이력서 §5·기준 설계 `automation.md` §4 와 비교: 빠진 작업, `State` 가 `WAITING`·`ACQUIRED` 가 아닌 작업. CLVS Core 를 처음 반영했으면 `SystemLogPurgeBatch` 예약 |
   | Named Credential 운영 값 | `sf data query -q "SELECT DeveloperName, Endpoint FROM NamedCredential" --target-org <alias>` | 인터페이스 정의서 "전환" 절의 운영 엔드포인트와 비교. External Credential 인증정보는 조회하지 않는다 |
   | Picklist 값·레이아웃·권한 파일 | 2단계 retrieve 결과 | 이력서에 적힌 값이 들어 있는지 |
   | 데이터 업데이트 | 조건을 붙인 `SELECT COUNT()` 만 (예: 새 필수 필드가 비어 있는 건수) | 조건은 사용자에게 확인받는다. 레코드 값은 보지 않는다 |
   | 조회로 확인할 수 없는 것 | — | 이메일 Deliverability, Release Updates, 화면 설정, 사용자 공지, 상대 시스템 전환 등은 `사람 확인` 으로 남긴다 |

5. **배포 후 오류** — `--since` 이후
   ```bash
   sf data query -q "SELECT ApexClass.Name, JobType, COUNT(Id) FROM AsyncApexJob WHERE Status = 'Failed' AND CreatedDate >= <since> GROUP BY ApexClass.Name, JobType" --target-org <alias>
   # CLVS Core 가 설치된 프로젝트 (.claude/clvs.json core.version)
   sf data query -q "SELECT COUNT() FROM SystemLog__c WHERE Level__c = 'Error' AND CreatedDate >= <since>" --target-org <alias>
   sf data query -q "SELECT COUNT() FROM SystemLog__c WHERE Level__c = 'Warn' AND CreatedDate >= <since>" --target-org <alias>
   ```
   - 시스템 로그는 건수만 본다. 출처별 건수가 필요하면 `SELECT Source__c, COUNT(Id) FROM SystemLog__c WHERE … GROUP BY Source__c` 를 쓸 수 있지만, hook 이 개인정보 여부를 판단하지 못해 확인 창이 뜬다 — 사용자에게 먼저 알린다. `Message__c`·`RecordIds__c`·`StackTrace__c` 는 조회하지 않는다. 내용은 담당자가 "시스템 로그" 탭의 "오류" 목록보기에서 본다.
   - CLVS Core 가 없으면 시스템 로그 행은 `확인 불가 — Apex 예외 메일·Flow 오류 메일 수신함 확인 (사람)` 으로 적는다.
   - 첫 오픈이면 로그인 건수도 본다: `SELECT COUNT() FROM User WHERE IsActive = true AND LastLoginDate >= <since>`.
   - 같은 기준 시각으로 다시 돌리면(D+1) 직전 결과와 증감을 적는다.
6. **기록** — 이력서 §7 "배포 후 확인" 표를 채운다 (0.19.0 이하 양식으로 만든 이력서면 §6 다음에 §7 을 추가한다).
   - 결과와 근거(명령·파일)를 적는다. "판정" 칸에는 Claude 가 `이상 없음` / `확인 필요` / `조치 필요` 를 **제안** 으로만 쓰고, 확정은 배포 담당자가 한다.
   - `조치 필요` 가 이력서 §6 롤백 판단 기준에 걸리면 `롤백 검토 필요` 로 표시만 한다. 롤백을 실행하거나 권하지 않는다.
   - 안정화(Hypercare) 기간이면 결함 후보를 `/clvs-salesforce:test-scenario 결함` 으로 등록할지 묻는다 (발견 `운영`).
   - REQ 상태 `배포완료`, `docs/release/README.md` 이력 표, 릴리스 태그는 바꾸거나 달지 않는다. 확인이 끝났으면 배포 담당자에게 남은 일로 안내한다 (`release-note` "릴리스 태그").
   - `reports/org-snapshot/` 은 커밋하지 않는다.

### 마지막 요약 (사후)

- 배포 결과(상태·구성요소 수·완료 시각), 반영 불일치 n건(다름·없음·삭제 안 됨), 비활성 Flow·Trigger n건
- 수동 작업: 조회로 확인 n / 전체 m, `사람 확인` k건
- 배포 후 오류: 실패 비동기 작업 n건, 시스템 로그 오류 n건·경고 n건 (직전 대비 증감)
- `롤백 검토 필요` 항목이 있으면 맨 위에. 배포 담당자에게 남은 일: §7 판정 확정, §5 완료 체크, REQ `배포완료`, README 이력 표, 릴리스 태그
