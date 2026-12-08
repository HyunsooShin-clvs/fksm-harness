# 사용자 교육자료

고객 전달용 사용자 교육자료(PPT)를 `/clvs-salesforce:user-training` 으로 만들고 보관한다. PPT는 회사 교육자료 양식(표지 → 목차 → 섹션 속지 → 화면 캡쳐 + 사용 방법 → Thank you)으로 생성된다.

## 구성

```
docs/training/
├─ README.md                      ← 이 파일
├─ assets/client-logo.png         ← 고객사 로고 (PNG, 가로형 권장). 없으면 로고 자리를 비운다
└─ <deck>/                        ← 교육자료 묶음 (예: sales, service, admin)
   ├─ outline.yaml                ← 원본: 슬라이드 구성·설명 문구·캡쳐 목록
   ├─ shots/                      ← 캡쳐 이미지 <슬라이드 id>_<내용>.png, 강조 위치 *.marks.json
   └─ <고객사>_사용자교육자료_<버전>.pptx   ← 생성 결과 (고객 전달본만 커밋)
```

- **outline.yaml 이 원본이다.** 문구를 고칠 때는 outline 을 고치고 다시 생성한다. PPT를 직접 다듬었다면 그 파일은 다음 생성 때 덮어쓰지 않게 버전을 올린다.
- 캡쳐 이미지(`shots/`)는 **PL이 화면을 확인한 뒤** 커밋한다 (갱신 때 바뀐 화면만 다시 찍기 위해). 실제 고객·직원 이름, 연락처, 금액 같은 운영 데이터가 보이는 이미지는 커밋하지 않고 테스트 데이터로 다시 찍거나 outline 의 `mask` 로 가린다 (템플릿 0.16.0).
- 교육 Org(`training.org`)가 개인정보 Org(`orgs.personalData`, Full Sandbox 등)면 `shots/` 를 커밋하지 않는다 — `.gitignore` 에 `docs/training/*/shots/` 를 넣는다 (`gitignore.append` 의 주석 줄). 교육 캡쳐는 테스트 데이터만 있는 Developer·Partial Sandbox 를 권한다.
- 로그인 세션 `reports/training-auth/` 는 커밋하지 않는다 (`.gitignore` 의 `reports/*`). Claude 세션은 이 파일을 읽을 수 없다.

## 준비 (PL, 프로젝트당 1회)

1. Python 3.10+ 에 패키지 설치: `pip install python-pptx pyyaml pillow` — 자동 캡쳐까지 하면 `pip install playwright` 후 `python -m playwright install chromium`
2. `.claude/clvs.json` 의 `training`
   - `org`: 교육 화면을 찍을 Sandbox alias. `orgs.nonProduction` 에 있어야 한다 (운영이면 스크립트가 중단한다. alias 대소문자는 가리지 않는다)
   - `baseUrl`: 그 Sandbox의 Lightning 주소 `https://<mydomain>--<sandbox>.sandbox.lightning.force.com` (`orgs.productionDomains` 의 도메인이면 중단한다)
   - `viewport`: 캡쳐 화면 크기 (기본 1600×900)
3. 역할별 교육용 사용자: 그 Sandbox에 역할(직무 PSG)마다 사용자 1명을 만들고 해당 PSG만 할당한다. 관리자 계정으로 찍으면 실제 사용자에게 없는 탭·버튼이 보인다
4. 교육용 테스트 데이터: 승인 대기 견적처럼 앞 단계가 필요한 화면은 테스트 레코드를 미리 만든다 (실제 고객 데이터 복사 금지)
5. `assets/client-logo.png` 에 고객사 로고

캡쳐 스크립트는 저장·삭제·제출·승인·발송 버튼 클릭, Ctrl/Cmd+S·Ctrl/Cmd+Enter, 모달 창·레코드 생성·편집 화면의 Enter 를 거부한다. outline 의 `steps` 는 화면을 여는 동작(이동·클릭·입력 칸 채우기)까지만 쓴다.

## 진행

| 시점         | 누가        | 할 일                                                                                                                                                                                    |
| ------------ | ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| UAT 2주 전   | PL          | `/clvs-salesforce:user-training 구성 [영역]` → outline 검토 (역할·순서·용어)                                                                                                             |
| UAT 1주 전   | Dev         | 역할마다 1회 `python .claude/skills/clvs-salesforce/skills/user-training/scripts/capture_shots.py --login <역할>` (브라우저에서 직접 로그인·MFA) → `/clvs-salesforce:user-training 캡쳐` |
| 〃           | Dev         | 수동 캡쳐 목록(로그인·MFA·메일 등) 찍어 `shots/` 에 저장                                                                                                                                 |
| 〃           | PL          | `shots/` 화면 확인 (운영 데이터·개인정보 없음) 후 커밋                                                                                                                                   |
| 〃           | Dev         | `/clvs-salesforce:user-training 생성` → 캡쳐 필요 0건 확인                                                                                                                               |
| UAT 전       | PL·컨설턴트 | PPT 검수 (고객 용어, 화면과 설명 일치). 고칠 내용은 outline 에 반영 후 다시 생성                                                                                                         |
| 전달         | PM          | `deck.version` v1.0, `--strict` 생성본 고객 전달, 커밋 `[CMN] 사용자 교육자료 <deck> v1.0`                                                                                               |
| CR·재배포 후 | Dev         | `/clvs-salesforce:user-training 갱신 <REQ-ID / CR-ID>` → 버전 v1.n                                                                                                                       |

운영 담당자(관리자)용 내용 — 사용자 추가, 권한 할당, 시스템 로그 확인, 배치 재실행 — 은 교육 덱 대신 운영 매뉴얼(`/clvs-salesforce:handover 매뉴얼` → `docs/handover/`)에 둔다.

## 교육자료 이력

| 덱  | 버전 | 일자 | 범위 | 전달 대상 | 비고 |
| --- | ---- | ---- | ---- | --------- | ---- |
|     |      |      |      |           |      |
