---
name: data-migration
description: 레거시 시스템 데이터를 Salesforce 로 옮기는 데이터 이관을 docs/data-migration/ 에서 관리한다. `계획`은 기준 설계로 대상 객체·로드 순서·자동화 우회·사전·사후 작업을, `매핑`은 원천 추출 CSV 프로파일(값 없이 건수·형태만)과 필드·코드값 매핑 문서·변환 스크립트를, `검증`은 원천 건수와 Org 집계 쿼리 대사를, `리허설`은 회차별 실행 기록과 소요 시간을 만든다. 원천 데이터 값은 읽지 않는다.
when_to_use: '"데이터 이관 계획 세워줘", "이 CSV 매핑해줘", "이관 매핑 문서 만들어줘", "이관 리허설 시작해줘", "리허설 결과 정리해줘", "적재 건수 대사해줘" 라고 할 때.'
argument-hint: "[계획 [Object ...] | 매핑 <Object> [원천 csv ...] | 검증 <Object | 전체> --target-org <alias> | 리허설 [회차] [--target-org <alias>]]"
---

# 데이터 이관

입력: $ARGUMENTS

## 모드

| 첫 단어 | 모드 | 쓰는 때 |
| --- | --- | --- |
| `계획` [Object ...] | 이관 계획 | 이관 범위(REQ-DAT)가 정해지고 기준 설계가 나왔을 때. 기준 설계가 바뀌면 다시 실행 |
| `매핑` <Object> [원천 csv] | 매핑 | 고객이 원천 추출 파일을 주었을 때, 매핑을 고칠 때 |
| `검증` <Object / 전체> | 대사 | 적재 뒤 원천과 Org 건수·분포·합계를 맞춰 볼 때 |
| `리허설` [회차] | 리허설 기록 | 회차를 시작할 때(실행 절차 생성), 끝났을 때(결과·소요 시간 정리) |
| (없음) | 현황 | README 대상 객체 표의 상태와 다음 할 일을 보여 준다 |

## 공통 규칙

- **위치**
  - `docs/data-migration/` — 이관 원장 `README.md`, 객체별 매핑 `mapping/<순번>_<Object>.md`, 회차 기록 `rehearsals/<YYYY-MM-DD>_<회차>.md` (커밋)
  - `scripts/migration/<순번>_<Object>.js` — 변환 스크립트 (커밋. 데이터는 넣지 않는다)
  - `migration-data/` — 원천 추출 `source/`, 적재 파일 `load/`, 적재 결과 `results/`, Org 조회값 `ref/` (**커밋하지 않는다**, `.gitignore`)
- **원천 값을 보지 않는다.** `migration-data/` 의 파일은 고객 실데이터다. Read 도구, `cat`·`head`·`Get-Content`·`Import-Csv`, 임의의 python/node 한 줄 명령으로 열지 않는다 — 템플릿 0.15.0 의 settings 가 Read 를, guard-sf-org hook 이 셸 명령을 확인 창으로 돌린다. 컬럼 구조·건수·코드값·오류 유형은 아래 "이관 도구"로 본다 (hook 통과).
- **문서·대화·커밋에 실데이터를 옮기지 않는다.** 매핑 문서의 예시는 가상 값을 쓴다. 실제 값은 코드값 매핑의 원천 코드뿐이다. 사용자 매핑표(담당자 코드 → Username)는 `migration-data/ref/owner-map.csv` 에 두고 문서에는 규칙과 건수만 적는다.
- **기준 설계가 원장이다.** 대상 필드는 기준 설계(`docs/design/baseline/data-model.md`) 행을 쓴다. 이관에 필요한데 기준 설계에 없는 필드(External ID `LegacyId__c` 등)는 이 skill 이 만들지 않고 README §7 "기준 설계 반영 필요"에 올린다 → REQ-DAT 분석(`req-analysis`) → `design-doc 기준`.
- **이관 요구사항은 영역 `DAT`** REQ 로 관리한다 (예: `REQ-DAT-001` 거래처 이관 범위·조건). 이관 범위·추출 조건·폐기 컬럼은 고객 합의 사항이다.
- **적재는 사람이 지시할 때, 비운영 Org 에서만.** Claude 가 `sf data import|upsert|update bulk` 를 실행하면 settings 가 확인 창을 띄우고, 운영 Org 는 guard-sf-org 가 차단한다. 운영 이관은 배포 담당자가 최종 리허설 기록의 절차대로 직접 한다. 레코드 삭제(`sf data delete bulk`)로 되돌리는 것은 배포 담당자가 한다.
- **멱등 적재**: 모든 이관 객체에 External ID(`LegacyId__c`, Text·External ID·Unique)를 두고 `upsert` 로 적재한다. 재실행해도 중복이 생기지 않고, 부모 참조를 Id 조회 없이 `Account.LegacyId__c` 머리글로 쓸 수 있다.
- **상태**
  - 매핑 문서: `작성중` → `고객검토` → `확정`. `확정` 은 PL 지시와 고객 현업 확인 근거(일자)가 있을 때만 붙인다.
  - README 대상 객체: `계획` → `매핑중` → `리허설중` → `완료`(최종 리허설 통과). `완료` 는 사용자가 지시할 때만.

## 이관 도구

`migration.js` 는 레코드 값을 출력하지 않는다. guard-sf-org 는 `migration-data/` 를 다루는 명령 중 **이 경로의 스크립트만** 확인 없이 통과시키므로, 변수로 줄이지 말고 경로를 그대로 쓴다.

```bash
node .claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js profile migration-data/source/<파일>.csv [--encoding euc-kr] [--delimiter tab]
node .claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js count   migration-data/load/<파일>.csv
node .claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js values  migration-data/source/<파일>.csv --column <코드 컬럼>
node .claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js errors  migration-data/results/<Job ID>-failed-records.csv
```

| 명령 | 출력 |
| --- | --- |
| `profile` | 행 수, 인코딩, 컬럼별 채움 건수·채움률·고유값 수·최대 길이·값 형태(정수·날짜·전화번호 등)·코드성·개인정보 추정. 컬럼 수가 머리글과 다른 행 번호 |
| `count` | 행 수 |
| `values` | 코드성 컬럼의 고유값과 건수. 고유값이 50개를 넘거나, 이름으로 보아 개인정보 컬럼(`CUST_NM`, `TEL_NO` 등)이면 거부한다. 이메일·전화·주민번호 형태 값은 가린다. `--allow-flagged` 는 사용자가 코드 컬럼이라고 확인한 경우만 |
| `errors` | 실패 파일(`sf__Error`, Data Loader `ERROR`)의 오류를 유형별로 센다. 메시지 안의 값·Id 는 가린다. 성공 파일이면 성공·생성·수정 건수 |

- UTF-8 이 아니면 "UTF-8 이 아닌 파일" 오류가 난다. 한국 레거시 시스템 추출은 EUC-KR(CP949)인 경우가 많다 → `--encoding euc-kr`. Bulk API 는 UTF-8 만 받으므로 적재 파일은 변환 스크립트가 UTF-8 로 쓴다.
- 변환 스크립트는 `migration.js` 를 모듈로 불러 CSV 읽기·쓰기와 값 변환(`fmt.date`, `fmt.datetime`, `fmt.bool`, `fmt.number`, `mapCode`)을 쓴다 (`templates/transform-template.js`).

## 계획

1. **맥락**: `docs/requirements/README.md` 의 DAT REQ와 분석 문서, 기준 설계 `README.md`(객체 목록·ERD)·`data-model.md`(관계 필드·External ID·필수·Record Type)·`automation.md` §1(객체별 자동화 진입점)·`security.md` §1(OWD), `.claude/rules/client-conventions.md` "CLVS Core"(TriggerHandler 설치 여부·고객사 프레임워크). 기준 설계가 없으면 `design-doc 기준` 을 먼저 하라고 알리고 멈춘다.
2. **대상 객체** (README §1): 순번, 대상 객체, 원천 시스템·테이블, 예상 건수, 추출 조건, 적재 방식, External ID, 매핑 문서, 상태. 원천 정보가 없으면 빈칸으로 두고 §7 에 질문으로 올린다.
3. **로드 순서** (README §3): data-model 의 Lookup·Master-Detail 로 부모 → 자식 순서를 정한다.
   - 자기 참조(`ParentId`)·상호 Lookup 은 1차에 참조 없이 넣고 2차 update 단계(`<순번>b_<Object>`)를 따로 둔다.
   - 적재 전 준비: 사용자(활성·라이선스), Queue, Record Type, Product·Pricebook 같은 기준 데이터.
   - 같은 순번의 객체는 병렬 적재할 수 있다고 표시한다. Mermaid `flowchart LR` 로 그려도 된다.
4. **자동화·설정 영향** (README §4): 대상 객체마다 적재 중 실행되는 것과 조치를 정한다. 조치는 PL 결정이고, 메타데이터를 바꾸는 조치는 기준 설계·ADR 로 남긴다.

| 항목 | 이관 중 동작 | 기본 조치 |
| --- | --- | --- |
| Apex Trigger (CLVS Core `TriggerHandler`) | 이관 사용자에게 `PS_TriggerBypass` 를 할당하면 모든 Handler 를 건너뛴다 | 적재 기간에만 할당. 건너뛴 처리(파생 필드 계산, 하위 레코드 생성)는 원천에서 계산해 넣거나 적재 후 Batch 로 |
| 고객사 Trigger 프레임워크 | 프레임워크마다 다르다 | `client-conventions.md` 의 우회 방법 |
| Record-Triggered Flow | **우회되지 않는다** (Bulk API 적재에도 실행) | 이관 중 실행돼도 되는지 판단. 안 되면 진입 조건에 `NOT({!$Permission.Bypass_Triggers})` 를 넣는 설계 결정(ADR) |
| Validation Rule | **우회되지 않는다** | 원천을 맞춘다(매핑·정제). 안 되면 수식에 `NOT($Permission.Bypass_Triggers)` (ADR) |
| Duplicate Rule | Bulk API 적재에도 적용된다 | 이관 기간 비활성 여부 결정 |
| Assignment Rule (Lead·Case) | `sf data … bulk` 는 지정하지 않으므로 실행되지 않는다 | Owner 를 적재 파일에 넣는다 |
| 이메일 발송 (Flow·Email Alert·Approval) | 적재가 발송을 일으킬 수 있다 | Sandbox: Deliverability "System email only". 운영: 해당 자동화 우회 |
| 공유 계산 (OWD Private, Sharing Rule) | 대량 적재 시 시간이 길어진다 | 적재 시간대·순서 조정. 공유 계산 지연(Defer Sharing Calculations)은 Salesforce 지원 요청이 필요해 미리 결정 |
| Roll-Up Summary · 집계 필드 | 자식 적재 때 다시 계산된다 | 부모-자식 순서 유지, 적재 후 값 대사 |
| 감사 필드 (`CreatedDate`, `CreatedById` 등) | 기본은 적재 시각·이관 사용자 | 옮기려면 "Set Audit Fields upon Record Creation" 권한(insert 만)을 이관 사용자에게 |
| 비활성 사용자 소유 | 비활성 사용자를 Owner 로 넣을 수 없다 | "Update Records with Inactive Owners" 권한 또는 대체 Owner 규칙 (README §6) |

5. **사전·사후 작업** (README §5): §4 조치를 할 일·담당(배포 담당자)·되돌리기로 나눠 체크리스트로 만든다. 이 목록이 리허설 기록 §1·§5 의 원본이다.
6. **사용자 매핑 규칙** (README §6): 원천 담당자 코드 → Salesforce 사용자 매핑 방식, 퇴사자·미매핑 담당자 처리(대체 Owner), 매핑표 위치(`migration-data/ref/owner-map.csv`, 고객 제공).
7. **회차와 통과 기준** (README §2): 기본은 1차(개발·QA Sandbox, 표본) → 2차(Full Sandbox, 전체 건수) → 최종 리허설(운영과 같은 절차, 시간 측정) → 운영 이관. 통과 기준 기본값: 건수 차이 0(변환 거부·적재 실패는 원인 확정과 고객 합의), 합계·분포 일치, 고객 표본 확인 이상 없음. 프로젝트에서 고객과 합의해 바꾼다.
8. **확인 필요** (README §7): 원천 정보 미확인, 기준 설계 반영 필요(External ID·매핑 대상 필드 없음), 자동화 조치 결정 필요, 고객 결정(폐기 데이터·추출 조건).

## 매핑

대상: Object 하나. 원천 csv 가 있으면 프로파일부터 한다.

1. **착수 조건**: README §1 에 그 객체가 있어야 한다 (없으면 `계획` 먼저). 기준 설계 data-model 에 객체 절이 있어야 한다.
2. **프로파일** (§1): `migration.js profile`. 인코딩 오류면 `--encoding euc-kr` 로 다시. 컬럼 수가 다른 행이 있으면 구분자·따옴표·줄바꿈 문제이므로 추출 담당자에게 재추출을 요청하라고 알린다.
3. **필드 매핑** (§2): 원천 컬럼 이름·값 형태·최대 길이와 기준 설계 필드의 Label·유형·Description 으로 초안을 만든다.
   - 의미를 확인하지 않은 매핑은 비고 `(추정)` 과 §8 질문. 원천 컬럼 이름만으로 확정하지 않는다.
   - 원천 최대 길이 > 대상 길이 → 비고 `길이 초과`, §8 (자르지 않는다. 대상 길이 변경이면 기준 설계 반영 필요).
   - 날짜·숫자·예/아니오 형태 차이 → 변환 규칙. 날짜시간은 원천 시간대(기본 KST)를 적는다.
   - 대상이 필수인데 채움률 100% 미만 → §4 처리와 §8 질문.
   - 대상 필드가 기준 설계에 없으면 "기준" 열 `없음`, README §7 "기준 설계 반영 필요".
4. **코드값** (§3): 프로파일의 "코드성" 컬럼마다 `migration.js values --column` → 원천 값·건수, 대상 Picklist 값(기준 설계 "Picklist 값 집합")으로 매핑 초안. 원천 의미는 고객 확인 전까지 비워 두고 §8 로. 매핑에 없는 값의 처리(거부/기본값)는 고객 합의.
5. **원천 없는 대상 필드** (§4), **옮기지 않는 원천 컬럼** (§5 — 사유와 고객 합의 근거, 없으면 §8).
6. **관계·Owner·Record Type·감사 필드** (§6): README §3·§6 규칙을 이 객체에 적용한다.
7. **검증 쿼리** (§7): 건수·분포·합계·부모 연결을 **집계 쿼리로만** 적는다. guard-sf-org 는 `COUNT()`·`SUM()` 과 표준 코드성 필드(`Type`, `Status`, `RecordTypeId` 등) `GROUP BY` 를 통과시킨다. Custom 필드로 `GROUP BY` 하면 개인정보 Org 에서 확인 창이 뜰 수 있다.
8. **변환 스크립트**: `templates/transform-template.js` 로 `scripts/migration/<순번>_<Object>.js` 를 만들거나 고친다.
   - 매핑 문서 §2·§3·§4 와 1:1 로 맞춘다. 거부 사유 문구는 매핑 문서 표현을 쓴다.
   - 화면에는 건수·거부 사유별 건수만 출력한다. `console.log(row)` 같은 값 출력을 넣지 않는다.
   - 실행(`node scripts/migration/... migration-data/source/...`)은 hook 이 확인 창을 띄운다. 사용자가 승인하면 결과 건수를 §1 "변환 결과" 줄에 적는다.
9. **문서**: `templates/mapping-template.md` 로 `docs/data-migration/mapping/<순번>_<Object>.md` 를 쓰거나 고친다. 고칠 때는 §9 변경 이력에 한 줄. 상태는 `작성중`, 고객 검토를 요청하면 `고객검토`. README §1 상태를 `매핑중` 으로.
10. 기준 설계·메타데이터·요구사항 목록은 바꾸지 않는다.

## 검증

대상: Object 또는 `전체`. `--target-org` 는 필수(없으면 묻는다).

1. **원천 쪽 수치**: 변환 결과(매핑 문서 §1) 또는 `migration.js count migration-data/load/<파일>`. 코드값 분포는 매핑 문서 §3 건수.
2. **적재 결과**: `migration-data/results/` 의 실패 파일이 있으면 `migration.js errors` 로 유형별 건수. 없으면 Job ID 로 `(mkdir -p migration-data/results && cd migration-data/results && sf data bulk results --job-id <ID> --target-org <alias>)` 를 사용자에게 제안한다 (결과 CSV 가 현재 폴더에 생긴다. PowerShell 은 `New-Item -ItemType Directory -Force migration-data/results; Push-Location migration-data/results; …; Pop-Location`).
3. **Org 쪽 수치**: 매핑 문서 §7 쿼리를 `sf data query -q "<쿼리>" --target-org <alias>` 로 실행한다. 레코드 값을 가져오는 쿼리(`SELECT Id, Name …`)는 쓰지 않는다.
4. **대사표**: 객체 × 항목(건수·분포·합계·부모 연결) — 원천 / Org / 차이 / 판정. 차이가 있으면 원인 후보를 붙인다: 변환 거부, 적재 실패, External ID 중복, 추출 조건 차이, 이전 회차 잔존 레코드.
5. 진행 중인 리허설 기록이 있으면 §3·§4 에 넣고, 없으면 대화에 출력한다.

## 리허설

**시작** (회차 기록이 없을 때)

1. `templates/rehearsal-template.md` 로 `docs/data-migration/rehearsals/<YYYY-MM-DD>_<회차>.md` 를 만든다. 회차 이름은 README §2 를 따른다.
2. §1 사전 작업은 README §5 에서, §2 적재 표와 명령은 README §3 순서와 각 매핑 문서의 적재 방식으로 채운다. 명령에는 `--line-ending LF`(변환 스크립트가 LF 로 쓴다. Windows 의 sf 기본값은 CRLF), `--wait`, `--target-org` 를 넣는다.
3. 매핑 문서 중 `확정` 이 아닌 것, README §7 미결을 머리말과 대화에 알린다.

**진행**

- 사용자가 단계별 결과(시각, Job ID, 건수)를 알려 주면 기록한다.
- 사용자가 지시하면 비운영 Org 에서 적재 명령을 실행한다 (확인 창). 같은 순번 객체가 끝나기 전에 다음 순번으로 넘어가지 않는다. 실패가 많으면(예: 10% 이상) 멈추고 `errors` 결과로 원인을 먼저 본다.
- 권한 할당·해제(`PS_TriggerBypass`)와 자동화 끄기는 배포 담당자가 한다. Claude 는 체크리스트만 관리한다.

**정리**

1. `검증` 모드로 §3 대사를 채운다.
2. §4 유형별 원인·조치: 매핑 수정이면 매핑 문서 §9 와 변환 스크립트를 고치고 커밋 `[REQ-DAT-001] <Object> 매핑 수정 — 사유`. Org 결함(자동화·Validation Rule 오류)이면 `/clvs-salesforce:test-scenario 결함` 으로 DEF 를 등록한다.
3. §6 소요 시간과 운영 이관 예상(원천 건수 비율로 환산), 통과 기준 충족 여부, 다음 회차 할 일.
4. 결과 판정(`통과`/`조건부 통과`/`재수행`)은 초안이다. PL 확인 후 사용자가 지시하면 머리말 "결과"와 README §8 회차 이력에 적는다.

## 하지 말 것

- `migration-data/` 파일 내용을 열거나 출력하기, 실데이터를 문서·대화·커밋·이슈로 옮기기
- 운영 Org 적재, 사용자 지시 없는 적재, 레코드 삭제로 되돌리기
- 기준 설계에 없는 객체·필드를 만들거나 매핑 때문에 기준 설계를 직접 고치기
- 길이 초과 값을 말없이 자르기, 매핑에 없는 코드값을 임의 값으로 넣기
- External ID 없이 `insert` 로 반복 적재하기 (재실행 때 중복)
- `PS_TriggerBypass` 할당·해제, Deliverability 변경을 직접 실행하기

## 마지막 요약

- 계획: 대상 객체 수, 로드 순번 수, 자동화 조치가 필요한 객체, README §7 미결·기준 설계 반영 필요 건수
- 매핑: 매핑한 컬럼 수 / 원천 컬럼 수, `(추정)`·길이 초과·코드값 미확인 건수, 변환 스크립트 생성·수정 여부
- 검증·리허설: 객체별 대사 판정, 실패 유형 상위 3개, 소요 시간
- 다음 할 일: 고객 확인 질문 전달(PM), 기준 설계 반영(`req-analysis` → `design-doc 기준`), 매핑 `확정` 지시(PL), 다음 회차 준비
