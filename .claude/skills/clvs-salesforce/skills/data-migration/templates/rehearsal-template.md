# 데이터 이관 {회차} — {YYYY-MM-DD} {대상 Org}

| 항목 | 내용 |
| --- | --- |
| 회차 | {1차 리허설 / 2차 리허설 / 최종 리허설} |
| 대상 Org | {alias} ({Developer / Partial / Full Sandbox}) |
| 원천 추출 | {추출 일시} · 기준일 {YYYY-MM-DD} · 추출 담당 {고객 IT} |
| 메타데이터 기준 | 배포 이력서 `docs/release/{파일}` · git `{ref}` |
| 매핑 · 변환 기준 | 매핑 문서 상태 {확정 n / 고객검토 n} · 변환 스크립트 커밋 `{sha}` |
| 수행 | 적재 {이름} · 검증 {이름} · 표본 확인 고객 {이름} |
| 결과 | 진행중 / 통과 / 조건부 통과 / 재수행 |

> 이 기록에는 레코드 값을 넣지 않는다. 건수, Job ID, 오류 유형만 적는다.

## 1. 사전 작업

| # | 작업 | 담당 | 시작 | 종료 | 완료 |
| --- | --- | --- | --- | --- | --- |
| 1 | 대상 Org 메타데이터 배포 확인 (기준 설계 `확정` 행, External ID 필드) | 배포 담당자 | | | [ ] |
| 2 | 이관 사용자에 `PS_TriggerBypass` 할당 (README §4) | 배포 담당자 | | | [ ] |
| 3 | 이메일 전송 범위 확인 (Sandbox: System email only) | 배포 담당자 | | | [ ] |
| 4 | 자동화·Validation Rule·Duplicate Rule 조치 (README §4 표) | 배포 담당자 | | | [ ] |
| 5 | Record Type·사용자 Id 조회 → `migration-data/ref/` | 적재 담당 | | | [ ] |
| 6 | 변환 스크립트 실행 → `migration-data/load/` (객체별 거부 건수 §2) | 적재 담당 | | | [ ] |

## 2. 적재

명령은 README §3 로드 순서대로, 프로젝트 루트에서 실행한다. 결과 파일은 `migration-data/results/` 에서 받는다.

```bash
sf data upsert bulk --sobject {Object} --file migration-data/load/{순번}_{Object}.csv --external-id LegacyId__c --line-ending LF --wait 30 --target-org {alias}
(mkdir -p migration-data/results && cd migration-data/results && sf data bulk results --job-id <Job ID> --target-org {alias})   # 결과 CSV 는 현재 폴더에 생긴다
```

| 순서 | 객체 | 원천 | 변환 거부 | 적재 시도 | 성공 | 실패 | Job ID | 시작 | 종료 | 소요 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | | | | | | | | | | |

## 3. 검증 (대사)

| 객체 | 항목 | 원천 | Org | 차이 | 판정 | 비고 |
| --- | --- | --- | --- | --- | --- | --- |
| | 건수 | | | | 일치 / 차이 설명됨 / 불일치 | |

## 4. 거부·실패 유형

| 객체 | 단계 | 오류 유형 (값·Id 가림) | 건수 | 원인 | 조치 | 담당 | 결함·이슈 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | 변환 / 적재 | | | 원천 데이터 / 매핑 / 변환 스크립트 / Org 설정 / 자동화 | 원천 정제 요청 / 매핑 수정 / 스크립트 수정 / 기준 설계 반영 | | DEF-{n} |

## 5. 사후 작업

| # | 작업 | 담당 | 완료 |
| --- | --- | --- | --- |
| 1 | `PS_TriggerBypass` 해제 | 배포 담당자 | [ ] |
| 2 | 자동화·Validation Rule·Duplicate Rule 원복 (README §4) | 배포 담당자 | [ ] |
| 3 | 이메일 전송 범위 원복 | 배포 담당자 | [ ] |
| 4 | 공유 재계산·Roll-up 확인 (README §4) | 배포 담당자 | [ ] |
| 5 | 고객 표본 확인 결과 기록 | PM | [ ] |
| 6 | `migration-data/` 의 이번 회차 파일 보관·삭제 (고객사 정책) | 적재 담당 | [ ] |

되돌리기가 필요하면(재수행) 이번 회차에 생성된 레코드만 지운다 — 성공 파일의 Id 로 `sf data delete bulk` 를 배포 담당자가 확인 후 실행한다. Claude 는 실행하지 않는다.

## 6. 소요 시간과 다음 회차

| 구간 | 소요 | 운영 이관 예상 (원천 건수 비율 반영) |
| --- | --- | --- |
| 사전 작업 | | |
| 변환 | | |
| 적재 | | |
| 검증 | | |
| 사후 작업 | | |
| 합계 | | |

- 통과 기준 (README §2) 충족 여부:
- 다음 회차까지 할 일:

| # | 할 일 | 담당 | 기한 |
| --- | --- | --- | --- |
| | | | |
