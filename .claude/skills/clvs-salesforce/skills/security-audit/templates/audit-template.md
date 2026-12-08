# 권한·보안 점검 — {YYYY-MM-DD} {alias}

| 항목 | 내용 |
| --- | --- |
| 대상 Org | {alias} ({운영 / UAT / QA / 개발}) |
| 점검 범위 | {전체 / 기준 / 권한 / 공유 / guest / health} |
| 기준 설계 | {v1.0 (docs/design/baseline/security.md) / 없음} |
| 점검 시점 | {YYYY-MM-DD HH:mm}, Claude 초안 · 검토 {PL 이름} |
| 원자료 | `reports/security-audit/{YYYY-MM-DD}_{alias}/` (커밋하지 않음) |

## 요약

| 등급 | 건수 | 주요 항목 |
| --- | --- | --- |
| 높음 | | |
| 중간 | | |
| 낮음 | | |
| 확인 불가 | | |

Health Check 점수: {n} / 기준 설계 차이: {n}건 / 기준 설계 갱신 후보: {n}건

## 1. 기준 설계 대조

| # | 구분 | 대상 | 기준 설계 | Org | 등급 | 조치 제안 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | OWD | `Quote` | Controlled by Parent | Public Read/Write | 높음 | |
| 2 | PS | `PS_QuoteApprover` | 있음 | 없음 | 중간 | 미배포 — 배포 대상 확인 |
| 3 | FLS | `Quote.IsFreeOfCharge__c` | `PS_QuoteUser` 읽기 | 권한 없음 | 중간 | |

> 구분: OWD / PS / PSG / 객체 권한 / FLS / Sharing Rule. Org에만 있는 PS는 "기준 설계에 없음".

## 2. 고위험 권한

| 권한 | 활성 사용자 수 | 주는 PS / Profile | 등록된 관리자 PS | 등급 |
| --- | --- | --- | --- | --- |
| ModifyAllData | | | 예 / 아니오 | |

### Profile에 남은 객체 권한

| Profile | 객체 | 권한 | 예외(rules/security.md) | 등급 |
| --- | --- | --- | --- | --- |
| | | | | |

### View All / Modify All

| Permission Set | 객체 | 권한 | 기준 설계 근거 | 등급 |
| --- | --- | --- | --- | --- |
| | | | | |

### 미사용 Permission Set

| Permission Set | 설명 | 마지막 수정일 | 제안 |
| --- | --- | --- | --- |
| | | | 확인 후 삭제 / 유지 |

## 3. 공유

| 객체 | 항목 | 값 | 기준 설계 근거 | 등급 |
| --- | --- | --- | --- | --- |
| | OWD / Sharing Rule | | | |

## 4. Guest · Experience Cloud

| 사이트 / Guest Profile | 항목 | 값 | 등급 |
| --- | --- | --- | --- |
| | 객체 권한 / Guest Sharing Rule / Apex 접근 | | |

## 5. Health Check

| 위험 | 설정 그룹 | 설정 | Org 값 | 표준 값 |
| --- | --- | --- | --- | --- |
| HIGH_RISK | | | | |

## 6. 기준 설계 갱신 후보

Org 쪽 설정이 맞아 보여 기준 설계를 고쳐야 할 수 있는 항목. 결정은 PL.

| # | 대상 | 기준 설계 | Org | 근거 추정 |
| --- | --- | --- | --- | --- |
| | | | | |

## 7. 조치 제안

| # | 등급 | 조치 | 방법 (메타데이터 / 수동 / CR) | 담당 | 기한 |
| --- | --- | --- | --- | --- | --- |
| 1 | | | | | |

## 확인 불가 항목

| 항목 | 오류 요약 |
| --- | --- |
| | |
