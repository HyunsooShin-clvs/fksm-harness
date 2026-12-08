# 권한 · 공유

> 기준 버전 v{x.y}. 권한은 Permission Set / Permission Set Group 중심으로 준다. Profile에는 최소 권한(로그인 시간·IP·기본 앱)만 둔다 (CLAUDE.md 플랫폼 기준).
> 권한 주체가 원문에 없으면 `잠정` 으로 두고 `README.md` §3 `미결` 로 올린다.

## 1. OWD (조직 전체 기본값)

| 객체 | 내부 | 외부 | Grant Access Using Hierarchies | 변경 여부 | 근거 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Quote` | Controlled by Parent | — | — | 기존 | `Opportunity` 따름 | REQ-SAL-001 | 설계 |

> OWD 변경은 되돌리기 어렵고 공유 재계산이 일어나므로 ADR 대상이다.

## 2. Role 계층 (변경분만)

| Role (DeveloperName) | 상위 Role | 용도 | 구분 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- |
| | | | 신규 / 수정 | | |

## 3. Permission Set · Permission Set Group

| API Name | Label | 대상 사용자 | 포함 Permission Set (PSG만) | 시스템 권한·Custom Permission | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| `PS_QuoteApprover` | 견적 승인자 | 영업팀장, 영업본부장 | | | REQ-SAL-003 | 설계 |
| `PSG_SalesManager` | 영업 관리자 | 영업팀장 | `PS_QuoteUser`, `PS_QuoteApprover` | | REQ-SAL-003 | 설계 |

## 4. 객체 권한 매트릭스

표기: R 읽기 · C 생성 · E 편집 · D 삭제 · VA View All · MA Modify All · 빈칸 권한 없음

| 객체 | `PS_QuoteUser` | `PS_QuoteApprover` | `PS_<연동 사용자>` |
| --- | --- | --- | --- |
| `Quote` | RCE | RE | |

## 5. 필드 권한 (기본과 다른 필드만)

기본: 객체 R이면 필드 읽기, 객체 E이면 필드 편집. 기본과 다른 필드(읽기 전용, 숨김, 특정 PS만 편집)만 적는다.

| 객체.필드 | Permission Set별 권한 | 사유 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- |
| `Quote.IsFreeOfCharge__c` | `PS_QuoteUser` 읽기 · `PS_QuoteApprover` 편집 | 결재자만 변경 | REQ-SAL-003 | 잠정 |

## 6. Sharing Rule · Team · 수동 공유

| 객체 | 이름 (API) | 유형 | 조건 | 공유 대상 | 권한 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | Owner-based / Criteria-based / Account·Opportunity Team / Apex Managed | | | 읽기 / 읽기·쓰기 | | |

## 7. System mode 사용 범위

API 67.0+ 에서 사용자 권한을 넘어야 하는 처리만 적는다. 코드에는 사유 주석을 남긴다 (`check-apex-edit`).

| 클래스·처리 | 방식 | 사유 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- |
| | `WITH SYSTEM_MODE` / `AccessLevel.SYSTEM_MODE` / `without sharing` | | | |
