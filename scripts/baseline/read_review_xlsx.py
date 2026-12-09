"""기준 설계 검토서(xlsx)에서 검토 칸이 채워진 행만 뽑아 보여준다.

Claude 가 '기준 설계 검토 의견 반영해줘 <파일>' 요청을 받으면 이 출력으로 반영할 행을 찾고,
'PL 결정 = 반영' 인 행만 원장(docs/design/baseline/*.md)에 고친다.
'PL 결정 = 기능 설계로' 인 행은 원장을 고치지 않고, 그 행의 REQ 기능 설계서 '확인 필요' 로 넘긴다
(설계서가 아직 없으면 기능 설계 때 넣을 항목으로 목록만 알려준다).

사용: python scripts/baseline/read_review_xlsx.py <검토서.xlsx> [--all]
  --all 이 없으면 'PL 결정' 이 있는 행만, 있으면 검토 칸이 하나라도 채워진 행 전부.
"""

import sys

from openpyxl import load_workbook

REVIEW_COLS = ["검토 결과", "검토 의견", "검토자", "PL 결정", "결정 메모"]
KEY_COLS = ["행 구분", "구분", "객체", "API Name", "대상", "#"]


def main(path, show_all):
    wb = load_workbook(path, read_only=True, data_only=True)
    found = 0
    for ws in wb.worksheets:
        rows = list(ws.iter_rows(values_only=True))
        hi = next((i for i, r in enumerate(rows) if r and r[0] == "ID"), None)
        if hi is None:
            continue
        header = [str(h) if h is not None else "" for h in rows[hi]]
        if "검토 결과" not in header:
            continue
        idx = {h: i for i, h in enumerate(header)}
        for r in rows[hi + 1:]:
            # 구역 머리 행(ID 없음)과 다른 REQ 구역의 참조 행('↳ R-001')은 건너뛴다
            if not r or not r[0] or not r[1] or str(r[0]).startswith("↳"):
                continue
            review = {c: r[idx[c]] for c in REVIEW_COLS if c in idx and r[idx[c]] not in (None, "")}
            if not review or (not show_all and "PL 결정" not in review):
                continue
            key = " / ".join(str(r[idx[c]]) for c in KEY_COLS if c in idx and r[idx[c]])
            print(f"[{ws.title}] {r[0]} — {key}")
            for c, v in review.items():
                print(f"    {c}: {v}")
            found += 1
    print(f"\n대상 행: {found}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    main(sys.argv[1], "--all" in sys.argv)
