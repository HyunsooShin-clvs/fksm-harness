# 설계 결정 기록 (ADR)

되돌리기 어려운 결정(객체 구조, 공유 모델, 연동 방식, Flow vs Apex 경계 예외)을 남긴다. 파일명: `NNNN-<제목>.md`.

## ADR로 남겨야 하는 결정 (Salesforce 권장 사항에서 벗어나는 경우 포함)

- 같은 객체에 Flow 와 Apex Trigger 를 함께 진입점으로 두는 경우
- `without sharing`, `WITH SYSTEM_MODE` / `AccessLevel.SYSTEM_MODE` 로 사용자 권한을 우회하는 처리
- 기존 Apex 클래스 apiVersion 을 67.0 이상으로 올리는 범위와 일정 (기본 실행 모드가 user mode로 바뀐다)
- Profile 에 권한을 남기는 예외 (Permission Set 중심 원칙의 예외)
- Legacy Named Credential 유지, Workflow Rule·Process Builder 잔존 기간
- 배포 테스트 레벨을 `RunSpecifiedTests` / `RunRelevantTests`(Beta) 로 운영하기로 한 결정
- `code-analyzer.yml` 에서 규칙을 끄거나 심각도를 낮춘 결정

```markdown
# NNNN. {결정 제목}

- 일자: YYYY-MM-DD / 결정자: {이름}
- 관련: REQ-xxx-000

## 배경

## 결정

## 검토한 대안

## 영향
```
