# {순번} {객체 Label} (`{Object}`) 이관 매핑

| 항목 | 내용 |
| --- | --- |
| 관련 REQ | {REQ-DAT-001} |
| 원천 | {시스템} · {테이블 / 화면} · 추출 파일 `migration-data/source/{파일}` (커밋하지 않음) |
| 추출 조건 | {기간·상태 조건 — 예: 최근 5년 거래, 해지 고객 제외} |
| 대상 | `{Object}` · Record Type {DeveloperName 목록 / 없음} · 기준 설계 {v1.0} |
| 적재 방식 | {insert / upsert} · External ID `{LegacyId__c}` · Bulk API 2.0 (`sf data {import / upsert} bulk`) |
| 로드 순서 | {n} (README §3) · 선행 객체: {Account} |
| 변환 스크립트 | `scripts/migration/{순번}_{Object}.js` |
| 상태 | 작성중 / 고객검토 / 확정 |
| 작성 / 검토 | {작성자} / {PL} · 고객 확인 {현업 담당}, {일자} |

> 이 문서에는 레코드 값을 넣지 않는다. 예시가 필요하면 가상 값을 쓴다. 코드값 매핑(§3)의 원천 코드만 실제 값이다.

## 1. 원천 프로파일

- 프로파일 일자: {YYYY-MM-DD} · 파일: `{파일}` · 인코딩: {utf-8 / euc-kr} · 행 수: {n} · 컬럼 수: {n}
- 변환 결과 ({YYYY-MM-DD}): 원천 {n}행 → 적재 {n}행, 거부 {n}행 ({거부 사유별 건수})

| # | 원천 컬럼 | 채움 | 채움률 | 고유값 | 최대 길이 | 값 형태 | 코드성 | 개인정보 추정 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `CUST_ID` | | | | | | | |

> `node .claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js profile <csv>` 결과를 붙인다.

## 2. 필드 매핑

| # | 원천 컬럼 | 대상 Label | 대상 API Name | 유형·길이 | 필수 | 변환 규칙 | 기준 | 비고 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `CUST_ID` | 구시스템ID | `LegacyId__c` | Text(50) · External ID · Unique | 필수 | 그대로 | 확정 | |
| 2 | `CUST_NM` | 거래처명 | `Name` | Text(255) | 필수 | trim | 기존 | |
| 3 | `BIZ_TYPE_CD` | 유형 | `Type` | Picklist | | 코드값 매핑 §3-1, 매핑 없으면 거부 | 확정 | |
| 4 | `REG_DT` | 설립일 | `EstablishedDate__c` | Date | | 날짜 YYYYMMDD → YYYY-MM-DD | 설계 | |

- 변환 규칙 표기: `그대로` / `trim` / `날짜 <원천 형식> → YYYY-MM-DD` / `날짜시간 (KST) → ISO 8601` / `숫자 (쉼표 제거)` / `예·아니오 → true·false` / `코드값 매핑 §3-n` / `고정값 <값>` / `부모 참조 <Object>.<External ID>` / `조합 <컬럼 + 컬럼>` / `계산 <식>`
- 기준: 기준 설계 행 상태 (`확정` / `설계` / `잠정` / `변경중` / `기존`(표준 필드) / `없음` — 기준 설계 반영 필요)
- 비고: `(추정)` 은 원천 의미를 확인하지 않은 매핑 → §8. 원천 최대 길이가 대상 길이보다 길면 `길이 초과 n건`.

## 3. 코드값 매핑

### 3-1. `BIZ_TYPE_CD` → `Account.Type`

| 원천 값 | 건수 | 원천 의미 (고객 확인) | 대상 값 (API Name) | 대상 Label | 비고 |
| --- | --- | --- | --- | --- | --- |
| A01 | | | `Customer` | 고객 | |

- 매핑에 없는 값: 거부 / 기본값 `{값}` (고객 합의 {일자})

## 4. 대상 필드 중 원천이 없는 것

| 대상 API Name | 필수 | 처리 | 근거 |
| --- | --- | --- | --- |
| | | 기본값 `{값}` / 고정값 / 이관 후 현업 입력 / 비움 | |

## 5. 옮기지 않는 원천 컬럼

| 원천 컬럼 | 사유 | 고객 합의 |
| --- | --- | --- |
| | 사용 안 함 / 폐기 합의 / 다른 객체로 ({객체}) | {일자 · 근거} |

## 6. 관계 · 소유자 · Record Type · 감사 필드

| 항목 | 방식 |
| --- | --- |
| 부모 참조 | 적재 파일 머리글 `{Account.LegacyId__c}` (External ID 관계 표기, Id 조회 없음) |
| 자기 참조·순환 | {없음 / 1차 insert 때 비우고 2차 update (`{순번}b_{Object}` 단계)} |
| Owner | {원천 담당자 코드 → 사용자 매핑표 `migration-data/ref/owner-map.csv` (README §6) / 이관 사용자 고정} |
| Record Type | {DeveloperName → 적재 직전 조회한 `migration-data/ref/recordtype.csv` 의 Id / 해당 없음} |
| 감사 필드 (`CreatedDate`, `CreatedById` 등) | {옮기지 않음 / 옮김 — Set Audit Fields upon Record Creation 권한, insert 만} |

## 7. 검증

대사 쿼리는 집계만 쓴다 (레코드 값을 조회하지 않는다).

| # | 항목 | 원천 | Org 쿼리 | 기대 |
| --- | --- | --- | --- | --- |
| 1 | 건수 | 원천 행 − 변환 거부 | `SELECT COUNT() FROM {Object} WHERE LegacyId__c != null` | 일치 |
| 2 | 분포 | 코드값별 건수 (§3) | `SELECT Type, COUNT(Id) FROM {Object} WHERE LegacyId__c != null GROUP BY Type` | 일치 |
| 3 | 합계 | {금액 컬럼} 합 | `SELECT SUM({Field}) FROM {Object} WHERE LegacyId__c != null` | 일치 |
| 4 | 부모 연결 | 0 | `SELECT COUNT() FROM {Object} WHERE LegacyId__c != null AND {ParentField} = null` | 0 |
| 5 | 표본 확인 | 고객 현업이 화면에서 {n}건 대조 | 대조 대상 구시스템ID 목록만 전달 | 이상 없음 |

## 8. 확인 필요

| # | 내용 | 담당 | 기한 | 상태 |
| --- | --- | --- | --- | --- |
| | | | | 미회신 / 회신 |

## 9. 변경 이력

| 일자 | 내용 | 변환 스크립트 커밋 |
| --- | --- | --- |
| | 최초 작성 | |
