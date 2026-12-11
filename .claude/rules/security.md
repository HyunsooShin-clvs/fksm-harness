---
paths:
  - "force-app/**/permissionsets/**"
  - "force-app/**/permissionsetgroups/**"
  - "force-app/**/mutingpermissionsets/**"
  - "force-app/**/profiles/**"
  - "force-app/**/sharingRules/**"
  - "force-app/**/customPermissions/**"
  - "force-app/**/objects/*/*.object-meta.xml"
---

# FKSM 권한·보안 규칙

> 회사 공통 표준(clvs-salesforce `clvs-security-standards`)에 더하는 이 고객사의 규칙만 적는다. 권한 메타데이터를 다룰 때 로드되고, `/clvs-salesforce:security-audit` 이 예외 판단에 읽는다.
> 객체별 OWD·PS·필드 권한 자체는 기준 설계(`docs/design/baseline/security.md`)에 둔다. 이 파일에는 정책과 예외만 둔다.

## 직무 (Permission Set Group 단위)

| 직무          | PSG                          | 사용자 수(예상) | 비고                            |
| ------------- | ---------------------------- | --------------- | ------------------------------- |
| {영업사원}    | `PSG_SalesRep`               | {n}             |                                 |
| {영업팀장}    | `PSG_SalesManager`           | {n}             |                                 |
| {연동 사용자} | — (`PS_Integration<시스템>`) | {n}             | Salesforce Integration 라이선스 |

## 관리자용 Permission Set

고위험 시스템 권한(ModifyAllData 등)을 주는 PS. `.claude/clvs.json` 의 `security.privilegedPermissionSets` 와 같게 유지한다 (PL만 바꾼다).

| Permission Set            | 용도 | 할당 대상 | 근거 (ADR) |
| ------------------------- | ---- | --------- | ---------- |
| {없음 / `PS_SystemAdmin`} |      |           |            |

## 개인정보 · 민감 필드

별도 PS로 분리하고 보고서 반출(`ExportReport`) 권한과 함께 검토한다.

| 객체.필드             | 구분 (개인정보 / 영업비밀 등) | 조회 허용 PS | 암호화 (Shield / Classic / 없음) |
| --------------------- | ----------------------------- | ------------ | -------------------------------- |
| {Contact.MobilePhone} | 개인정보                      |              |                                  |

## 고객사 보안 정책

| 항목                           | 값                          |
| ------------------------------ | --------------------------- |
| 로그인 IP 제한                 | {Profile별 / 없음}          |
| MFA                            | {모든 사용자 / SSO로 대체}  |
| SSO                            | {IdP 이름 / 없음}           |
| 세션 타임아웃                  | {예: 2시간}                 |
| 데이터 반출 제한               | {보고서 내보내기 허용 직무} |
| 외부 사용자 (Experience Cloud) | {사이트 이름 / 없음}        |

## CLVS 표준의 예외

다르게 운영하는 항목만 적고 ADR 번호를 단다. 없으면 "없음".

- Profile 에 남겨 두는 권한: 영업 Profile 4종(`FKSM 사용자`, `(팀장)`, `(부서장/본부장)`, `(대표)`)의 객체·필드 권한과 Apex 클래스 접근. 현재 운영 방식을 유지하고, 신규 필드 FLS·클래스 접근도 PL 이 Setup 에서 Profile 에 직접 준다. Claude 는 Profile 메타데이터를 고치지 않고 작업 목록만 만든다(기준 설계 `security.md` §5) — ADR 0002 (2026-12-08 PL 결정)
- Public Read/Write OWD 객체: {객체·사유 — ADR 번호 / 없음}
- 전체 내부 사용자 대상 Sharing Rule: {규칙·사유 / 없음}
- Guest 사용자 공유: {사이트·객체·사유 / 없음}
