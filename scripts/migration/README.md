# 데이터 이관 변환 스크립트

원천 추출 CSV(`migration-data/source/`)를 Salesforce 적재 CSV(`migration-data/load/`)로 바꾸는 객체별 Node 스크립트다. `/clvs-salesforce:data-migration 매핑 <Object>` 가 매핑 문서(`docs/data-migration/mapping/`)와 함께 만든다.

- 파일 이름: `<순번>_<Object>.js` (매핑 문서와 같은 순번). 자기 참조 2차 update 는 `<순번>b_<Object>.js`
- 실행: 프로젝트 루트에서 `node scripts/migration/<순번>_<Object>.js migration-data/source/<파일>.csv [--encoding euc-kr]`
- 결과: `migration-data/load/<순번>_<Object>.csv`(적재, UTF-8·LF), `<순번>_<Object>.reject.csv`(거부 행과 사유, 원천 값 포함 — 담당자만 연다)
- 화면에는 건수와 거부 사유별 건수만 출력한다. 레코드 값을 `console.log` 로 찍지 않는다 (Claude 세션 대화에 남는다)
- CSV 읽기·쓰기와 값 변환은 플러그인 이관 도구를 모듈로 쓴다: `require('../../.claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js')`
- 매핑을 바꾸면 매핑 문서 §9 변경 이력과 스크립트를 함께 커밋한다: `[REQ-DAT-001] Account 매핑 수정 — 사유`
- Claude 가 이 스크립트를 실행하면 `migration-data/` 를 읽는 명령이라 확인 창이 뜬다. 스크립트가 값을 출력하지 않는지 확인하고 승인한다
