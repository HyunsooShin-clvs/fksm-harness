# 배포 변경 이력서 — {YYYY-MM-DD} {대상 Org}

| 항목 | 내용 |
| --- | --- |
| 고객사 / 프로젝트 | |
| 배포 대상 Org | {alias} ({운영/QA/UAT}) |
| 배포 예정 일시 | |
| 작성 / 승인 | {작성자} / {승인자} |
| 변경 범위 (git) | {from}..{to} |

## 1. 요구사항별 변경 요약

| REQ-ID | 내용 | 변경 메타데이터 수 |
| --- | --- | --- |
| | | |

## 2. 결함 조치

| DEF-ID | 요약 | 심각도 | 발견 | 관련 REQ | 변경 메타데이터 수 |
| --- | --- | --- | --- | --- | --- |
| | | | | | |

## 3. 변경 메타데이터

| 유형 | API Name | 구분 | REQ-ID · DEF-ID |
| --- | --- | --- | --- |
| ApexClass | | 신규/수정/삭제 | |

## 4. 검증 결과

| 항목 | 결과 |
| --- | --- |
| Code Analyzer (Critical/High) | |
| Apex 테스트 (실패 / 전체) | |
| 커버리지 (변경 클래스 최저) | |
| validate Job ID | |
| 테스트 현황 (UAT 반영: SIT, 운영: UAT) | {docs/test/status/ 파일 · 미종료 치명·높음 n건} |

## 5. 배포 후 수동 작업

| # | 작업 | 담당 | 완료 |
| --- | --- | --- | --- |
| 1 | | | [ ] |

## 6. 롤백 계획

- 대상: 
- 방법: 이전 버전 재배포 / destructiveChanges / Flow 이전 버전 활성화
- 판단 기준:

## 7. 배포 후 확인

배포 담당자가 반영한 뒤 `/clvs-salesforce:deploy-check 사후 --target-org {alias} --job-id {배포 Job ID}` 로 채운다 (조회만 한다). 판정은 Claude 제안이고 배포 담당자가 확정한다.

| 항목 | 결과 | 근거 | 판정 |
| --- | --- | --- | --- |
| 배포 Job ID / 상태 / 완료 시각 | | `sf project deploy report` | |
| 반영 일치 (다름 · 없음 · 삭제 안 됨) | | retrieve 비교 `reports/org-snapshot/` | |
| Flow · Trigger 활성 상태 | | FlowDefinitionView · ApexTrigger | |
| 수동 작업 (조회 확인 / 사람 확인) | | §5 | |
| 실패 비동기 작업 (배포 후) | | AsyncApexJob 집계 | |
| 시스템 로그 오류 · 경고 (배포 후, CLVS Core) | | SystemLog__c 건수 | |
| 확인 기준 시각 / 확인 일시 / 확인자 | | | |
