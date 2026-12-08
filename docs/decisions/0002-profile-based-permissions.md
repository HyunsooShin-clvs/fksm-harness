# 0002. 권한은 기존 Profile 방식을 유지한다

- 일자: 2026-12-08 / 결정자: {PL 이름}
- 관련: 1차 REQ-SAL-002, REQ-SAL-009, REQ-SVC-001, REQ-SVC-002 · 2차 REQ-SAL-011, REQ-SAL-012 · 기준 설계 README §3 #2, `security.md` §5

## 배경

CLVS 권한 모델은 기능 단위 Permission Set + 직무 단위 Permission Set Group 이고 Profile 에는 최소 권한만 둔다. FKSM 운영 Org 는 영업 Profile 4종(활성 53명)이 업무 객체 CRUD 를 Profile 로 받고, 고객사 Permission Set Group 은 없다 (권한·보안 점검 2026-12-08). 개선요청 1차에서 신규 필드 5개의 FLS 와 신규 Apex 클래스 1개(`Lwc_PastApprovalComment`)의 접근 권한이 필요하다 (2차에서 더 늘어난다).

## 결정

현재 Profile 방식을 유지한다. 신규 필드 FLS 와 Apex 클래스 접근은 PL 이 Setup 에서 영업 Profile·시스템 관리자 Profile 에 직접 준다. 기능 Permission Set 은 만들지 않는다.

- 작업 목록: 기준 설계 `security.md` §5 (필드·클래스별 Profile 권한, 배포 시점)
- Org 마다(dev → qa → uat → 운영) 필드 배포 뒤에 설정하고, 운영은 릴리스 이력서 "배포 후 수동 작업" 에 넣는다.
- Claude 는 Profile 메타데이터를 만들거나 고치지 않는다.

예외 기록은 `.claude/rules/security.md` "Profile 에 남겨 두는 권한" 에 둔다.

## 검토한 대안

- 기능 Permission Set 신설 + 대상 사용자 할당: CLVS 표준이지만 이번 개선요청 범위에서 권한 체계 일부만 PS 로 옮기면 Profile 과 PS 가 섞여 운영자가 권한 출처를 두 곳에서 봐야 한다. Profile → PS 전환은 보안 점검 조치 #3 으로 별도 계획한다.

## 영향

- 보안 점검(`/clvs-salesforce:security-audit`)의 "Profile 중심 객체 권한" 지적은 이 ADR 로 예외 처리된다. 영업 Profile 의 Modify All(점검 조치 #2, 높음)은 이 결정과 별개로 남아 있다.
- 신규 필드가 배포만으로는 어떤 Profile 에도 보이지 않으므로, 개발 Org 에서 테스트 전에도 §5 설정이 필요하다.
- 신규 Apex(API 68.0, user mode)가 쓰는 필드는 Profile 에 편집 권한이 있어야 한다. 기능 설계에서 system mode 로 정하면 읽기로 낮춘다.
