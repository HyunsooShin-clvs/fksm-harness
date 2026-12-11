"""기준 설계 원장(docs/design/baseline/*.md)에서 검토·협의용 xlsx 를 만든다.

원장(md)이 단일 기준이고, 이 파일이 만드는 xlsx 는 사람이 읽고 검토 의견을 적는 산출물이다.
검토 의견은 노란 칸에 적고, 반영은 Claude 가 의견을 읽어 원장 md 를 고친 뒤 이 스크립트로 다시 만든다.

사용: python scripts/baseline/build_review_xlsx.py [출력 경로]
기본 출력: docs/design/deliverables/FKSM_기준설계_검토_v<버전>.xlsx

시트 (2026-12-09 검토 피드백으로 검토 단위 → 요구사항 단위로 재구성):
  표지 · 미결·결정
  객체·필드      — 객체 행 아래 그 객체의 필드 (README §1 + data-model 필드)
  요구사항별 검토 — 화면·검증, 자동화 진입점, 자동화 처리(승인·비동기), 연동을 REQ 구역으로 묶음.
                   여러 REQ 가 쓰는 행은 처음 나온 REQ 에만 검토 칸, 나머지 REQ 에는 '↳ R-nnn' 참조 행
  권한·공유      — OWD + Profile 작업 (security §1·§5)
  추적표 · 공유 구성요소 (참고용, 검토 칸 없음)
"""

import re
import sys
from pathlib import Path

from openpyxl import Workbook
from openpyxl.formatting.rule import FormulaRule
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "docs" / "design" / "baseline"

FONT = "Arial"
HEAD_FILL = PatternFill("solid", fgColor="1F3864")
INPUT_FILL = PatternFill("solid", fgColor="FFF2CC")
SECTION_FILL = PatternFill("solid", fgColor="D9E1F2")
REF_FILL = PatternFill("solid", fgColor="F2F2F2")
THIN = Side(style="thin", color="BFBFBF")
BORDER = Border(left=THIN, right=THIN, top=THIN, bottom=THIN)

REVIEW_COLS = ["검토 결과", "검토 의견", "검토자", "PL 결정", "결정 메모"]
REVIEW_WIDTHS = [12, 40, 10, 12, 30]
RESULT_LIST = '"동의,수정 필요,질문"'
DECISION_LIST = '"반영,원안 유지,보류,기능 설계로"'

STATUS_COLORS = {
    "확정": "C6EFCE",
    "설계": "DDEBF7",
    "잠정": "FCE4D6",
    "변경중": "FFEB9C",
    "폐기": "D9D9D9",
    "미결": "FCE4D6",
    "결정": "C6EFCE",
}


# ---------------------------------------------------------------- md 파싱


def clean(text):
    """표 셀의 md 표기를 사람이 읽는 글자로 바꾼다."""
    t = text.strip()
    t = t.replace("\\|", "|")
    t = re.sub(r"`([^`]*)`", r"\1", t)
    t = re.sub(r"\*\*([^*]*)\*\*", r"\1", t)
    t = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", t)
    return t


def split_row(line):
    body = line.strip()
    if body.startswith("|"):
        body = body[1:]
    if body.endswith("|"):
        body = body[:-1]
    cells = re.split(r"(?<!\\)\|", body)
    return [clean(c) for c in cells]


def parse_tables(path):
    """md 파일의 표를 (제목 경로, 머리글, 행 목록) 로 돌려준다."""
    lines = path.read_text(encoding="utf-8").splitlines()
    heads = {}
    tables = []
    i = 0
    while i < len(lines):
        line = lines[i]
        m = re.match(r"^(#{1,4})\s+(.*)$", line)
        if m:
            level = len(m.group(1))
            heads = {k: v for k, v in heads.items() if k < level}
            heads[level] = clean(m.group(2))
            i += 1
            continue
        if line.startswith("|") and i + 1 < len(lines) and re.match(r"^\|\s*:?-{3,}", lines[i + 1]):
            header = split_row(line)
            rows = []
            j = i + 2
            while j < len(lines) and lines[j].startswith("|"):
                cells = split_row(lines[j])
                if any(cells):
                    cells = (cells + [""] * len(header))[: len(header)]
                    rows.append(dict(zip(header, cells)))
                j += 1
            tables.append({"heads": dict(heads), "header": header, "rows": rows})
            i = j
            continue
        i += 1
    return tables


def section(t, level):
    return t["heads"].get(level, "")


def object_of(t):
    """'견적 (`Quote`)' 같은 절 제목에서 객체 표기를 뽑는다."""
    h = section(t, 2)
    m = re.search(r"\(([^)]+)\)", h)
    return m.group(1) if m else h


# ---------------------------------------------------------------- 시트 쓰기


def style_header(ws, row, ncol):
    for c in range(1, ncol + 1):
        cell = ws.cell(row=row, column=c)
        cell.font = Font(name=FONT, size=10, bold=True, color="FFFFFF")
        cell.fill = HEAD_FILL
        cell.alignment = Alignment(wrap_text=True, vertical="center", horizontal="center")
        cell.border = BORDER


def write_sheet(wb, title, columns, widths, rows, prefix, status_col=None, review=True, note=None):
    """rows 항목:
    - list: 검토 대상 행. 맨 앞에 행 ID(<prefix>-001), 뒤에 검토 칸을 붙인다.
    - ("section", 글자): 구역 머리 행 (ID 없음, 검토 칸 없음).
    - ("ref", list, 원래 ID): 다른 구역에 이미 나온 행을 다시 보여준다. 검토 칸 대신 원래 행 ID 를 가리킨다.
    표지 집계는 A 열이 '<prefix>-' 로 시작하는 행만 센다.
    """
    ws = wb.create_sheet(title)
    start = 1
    ncol = len(columns) + 1 + (len(REVIEW_COLS) if review else 0)
    if note:
        ws.cell(row=1, column=1, value=note).font = Font(name=FONT, size=9, italic=True, color="595959")
        ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=min(8, len(columns) + 1))
        start = 2
    header = ["ID"] + columns + (REVIEW_COLS if review else [])
    for c, h in enumerate(header, 1):
        ws.cell(row=start, column=c, value=h)
    style_header(ws, start, len(header))
    r = start
    n = 0
    ids = {}
    for item in rows:
        r += 1
        if isinstance(item, tuple) and item[0] == "section":
            cell = ws.cell(row=r, column=1, value=item[1])
            ws.merge_cells(start_row=r, start_column=1, end_row=r, end_column=ncol)
            cell.font = Font(name=FONT, size=10, bold=True, color="1F3864")
            cell.fill = SECTION_FILL
            cell.alignment = Alignment(vertical="center")
            ws.row_dimensions[r].height = 20
            continue
        is_ref = isinstance(item, tuple) and item[0] == "ref"
        values = item[1] if is_ref else item
        if is_ref:
            ws.cell(row=r, column=1, value=f"↳ {item[2]}")
        else:
            n += 1
            ws.cell(row=r, column=1, value=f"{prefix}-{n:03d}")
        for c, v in enumerate(values, 2):
            ws.cell(row=r, column=c, value=v)
        if is_ref and review:
            ws.cell(row=r, column=len(columns) + 2, value=f"{item[2]} 행에 적는다")
        for c in range(1, len(header) + 1):
            cell = ws.cell(row=r, column=c)
            cell.font = Font(name=FONT, size=10, color="808080" if is_ref else "000000")
            cell.alignment = Alignment(wrap_text=True, vertical="top")
            cell.border = BORDER
            if review and c > len(columns) + 1:
                cell.fill = REF_FILL if is_ref else INPUT_FILL
    all_widths = [9] + widths + (REVIEW_WIDTHS if review else [])
    for c, w in enumerate(all_widths, 1):
        ws.column_dimensions[get_column_letter(c)].width = w
    last = max(r, start + 1)
    ws.freeze_panes = f"C{start + 1}"
    ws.auto_filter.ref = f"A{start}:{get_column_letter(len(header))}{last}"
    if review and rows:
        rc = len(columns) + 2
        dv1 = DataValidation(type="list", formula1=RESULT_LIST, allow_blank=True)
        dv1.add(f"{get_column_letter(rc)}{start + 1}:{get_column_letter(rc)}{last}")
        dv2 = DataValidation(type="list", formula1=DECISION_LIST, allow_blank=True)
        dv2.add(f"{get_column_letter(rc + 3)}{start + 1}:{get_column_letter(rc + 3)}{last}")
        ws.add_data_validation(dv1)
        ws.add_data_validation(dv2)
    if status_col and rows:
        col = get_column_letter(columns.index(status_col) + 2)
        rng = f"{col}{start + 1}:{col}{last}"
        for word, color in STATUS_COLORS.items():
            ws.conditional_formatting.add(
                rng,
                FormulaRule(formula=[f'LEFT({col}{start + 1},{len(word)})="{word}"'], fill=PatternFill("solid", fgColor=color)),
            )
    ws.sheet_view.zoomScale = 90
    return ws, start, last, prefix


def count_ids(sheet):
    ws, start, last, prefix = sheet
    return sum(1 for r in range(start + 1, last + 1) if str(ws.cell(row=r, column=1).value or "").startswith(prefix + "-"))


# ---------------------------------------------------------------- REQ 표기


def req_ids(text):
    """'REQ-SAL-002~004, REQ-INT-001 (요청에 X 추가)' → {REQ-ID: 그 REQ 에 붙은 괄호 메모}.
    'REQ-SAL-002·003', 'REQ-SAL-001, 006' 처럼 영역을 생략한 번호도 앞 영역으로 읽는다."""
    out = {}
    area = None
    tokens = re.finditer(r"REQ-([A-Z]+)-(\d{3})|~\s*(\d{3})|[·,]\s*(\d{3})(?!\d)|\(([^)]*)\)", text)
    last = []
    for m in tokens:
        if m.group(1):
            area = m.group(1)
            last = [f"REQ-{area}-{m.group(2)}"]
        elif m.group(3) and area and last:
            lo = int(last[-1][-3:])
            last = [f"REQ-{area}-{i:03d}" for i in range(lo, int(m.group(3)) + 1)]
        elif m.group(4) and area:
            last = [f"REQ-{area}-{m.group(4)}"]
        elif m.group(5) is not None:
            for k in last:
                out[k] = m.group(5).strip()
            continue
        else:
            continue
        for k in last:
            out.setdefault(k, "")
    return out


# ---------------------------------------------------------------- 시트 내용


def build(out_path):
    readme = parse_tables(BASE / "README.md")
    dm = parse_tables(BASE / "data-model.md")
    auto = parse_tables(BASE / "automation.md")
    sec = parse_tables(BASE / "security.md")
    trace = parse_tables(BASE / "traceability.md")

    summary = {r["항목"]: r["내용"] for t in readme if t["header"][:2] == ["항목", "내용"] for r in t["rows"]}
    version = re.match(r"(v[\d.]+)", summary.get("기준 버전", "v0.0")).group(1)

    wb = Workbook()
    wb.remove(wb.active)

    # 표지 (자리만, 내용은 마지막에)
    cover = wb.create_sheet("표지")

    sheets = {}

    # 미결·결정
    t = next(t for t in readme if "해결안" in t["header"])
    cols = ["#", "구분", "대상", "관련 REQ", "내용", "해결안", "권장", "ADR", "상태", "결정 (일자·결정자·근거)"]
    rows = [[r.get(c, "") for c in cols] for r in t["rows"]]
    sheets["미결·결정"] = write_sheet(
        wb, "미결·결정", cols, [5, 9, 24, 18, 45, 40, 30, 18, 8, 40], rows, "I", status_col="상태",
        note="README §3. 미결 항목은 'PL 결정' 칸에 결정을, '결정 메모' 에 선택한 안과 근거를 적는다.",
    )

    # 요구사항 (제목·구현 방식) — 대상 REQ 는 추적표에 있는 REQ, REQ-ID 순
    req_tables = parse_tables(ROOT / "docs" / "requirements" / "README.md")
    req_list = next(t for t in req_tables if t["header"][:2] == ["REQ-ID", "요구사항"])
    trace_main = next(t for t in trace if t["header"][:2] == ["REQ-ID", "유형"])
    in_scope = {r["REQ-ID"] for r in trace_main["rows"]}
    reqs = sorted((r for r in req_list["rows"] if r["REQ-ID"] in in_scope), key=lambda r: r["REQ-ID"])

    # 객체·필드 — 객체 행 아래에 그 객체의 필드
    obj_t = next(t for t in readme if "예상 건수" in t["header"])
    fields_by_obj = {}
    for t in dm:
        if "API Name" in t["header"] and "Label" in t["header"] and "유형" in t["header"]:
            fields_by_obj.setdefault(object_of(t), []).extend(t["rows"])
    cols = ["행 구분", "객체", "Label", "API Name", "유형", "길이·정밀도", "필수", "기본값", "설명·규칙 / 용도·관계", "Help Text", "구분", "출처 REQ", "상태"]
    rows = []
    for o in obj_t["rows"]:
        api = o.get("API Name", "")
        rows.append(("section", f'{o.get("객체", "")} ({api})'))
        rows.append(["객체", api, o.get("객체", ""), api, "", "", "", "",
                     f'{o.get("용도", "")} / 관계: {o.get("주요 관계", "")} / 예상 건수: {o.get("예상 건수", "")}', "",
                     o.get("구분", ""), o.get("출처 REQ", ""), o.get("상태", "")])
        frs = sorted(fields_by_obj.get(api, []), key=lambda r: {"신규": 0, "수정": 1}.get(r.get("구분", ""), 2))
        for r in frs:
            rows.append(["필드", api] + [r.get(c, "") for c in ["Label", "API Name", "유형", "길이·정밀도", "필수", "기본값", "설명·규칙", "Help Text", "구분", "출처 REQ", "상태"]])
    sheets["객체·필드"] = write_sheet(
        wb, "객체·필드", cols, [7, 16, 16, 26, 18, 14, 6, 7, 50, 26, 7, 22, 8], rows, "F", status_col="상태",
        note="README §1 객체 목록 + data-model.md 필드. 객체마다 객체 행 → 필드(신규 → 수정 → 기존). 기존 필드는 이 범위가 읽거나 쓰는 필드로 속성을 바꾸지 않는다",
    )

    # 요구사항별 검토 — 화면·검증, 자동화 진입점, 자동화 처리(승인·비동기 포함), 연동을 REQ 별로 묶는다
    KIND_ORDER = ["화면", "Validation Rule", "Picklist 값", "진입점", "처리", "승인", "비동기", "연동"]
    items = []  # (구분, 객체, 대상, 내용, 구현 위치, 실행 모드·방식, 출처 REQ 원문, 상태)
    for t in dm:
        h = t["header"]
        if "Page Layout / Lightning Page" in h:
            for r in t["rows"]:
                items.append(["화면", object_of(t), f'{r.get("Record Type (DeveloperName)", "")} {r.get("용도", "")}'.strip(),
                              r.get("Page Layout / Lightning Page", ""), "", "", r.get("출처 REQ", ""), r.get("상태", "")])
        elif "Lightning Page" in h and "대상" in h:
            for r in t["rows"]:
                items.append(["화면", object_of(t), f'{r.get("Lightning Page", "")} ({r.get("대상", "")})',
                              r.get("변경", ""), "", "", r.get("출처 REQ", ""), r.get("상태", "")])
        elif "조건 요약" in h:
            for r in t["rows"]:
                items.append(["Validation Rule", object_of(t), r.get("이름", ""), r.get("조건 요약", ""), "", "",
                              r.get("출처 REQ", ""), r.get("상태", "")])
        elif "값 API Name" in h:
            for r in t["rows"]:
                items.append(["Picklist 값", r.get("객체.필드 또는 Global Value Set", ""), r.get("값 API Name", ""),
                              f'Label {r.get("Label", "")} · 순서 {r.get("순서", "")} · RT {r.get("Record Type 제한", "")}', "", "",
                              r.get("출처 REQ", ""), r.get("상태", "")])
    for t in auto:
        h = t["header"]
        if "진입점" in h and "기존 Org 자동화" in h:
            for r in t["rows"]:
                items.append(["진입점", r.get("객체", ""), r.get("진입점", ""),
                              f'처리 수 {r.get("처리 수 (이 범위)", r.get("처리 수 (이 영역)", ""))} · 기존 자동화: {r.get("기존 Org 자동화", "")} · 판단 근거: {r.get("판단 근거", "")}',
                              r.get("이름 (API)", ""), "", r.get("출처 REQ", ""), r.get("상태", "")])
        elif "이벤트" in h and "구현 위치" in h:
            obj = section(t, 3) if section(t, 3) != "화면·서비스 처리 (Trigger 밖)" else "화면·서비스"
            for r in t["rows"]:
                items.append(["처리", obj, r.get("이벤트", ""), r.get("처리", ""), r.get("구현 위치", ""),
                              r.get("실행 모드", ""), r.get("출처 REQ", ""), r.get("상태", "")])
        elif "진입 조건" in h:
            for r in t["rows"]:
                items.append(["승인", r.get("객체", ""), r.get("이름 (API)", ""),
                              f'진입 조건: {r.get("진입 조건", "")} / 결재 단계: {r.get("결재 단계", "")} / {r.get("승인·반려 시 처리", "")}',
                              "", "", r.get("출처 REQ", ""), r.get("상태", "")])
        elif "주기·트리거" in h:
            for r in t["rows"]:
                items.append(["비동기", "", r.get("이름 (API)", ""), f'{r.get("주기·트리거", "")} → {r.get("대상·처리", "")}',
                              r.get("유형", ""), r.get("실행 사용자 (Permission Set)", ""), r.get("출처 REQ", ""), r.get("상태", "")])
        elif "Named Credential" in h and "ID" in h:
            for r in t["rows"]:
                items.append(["연동", r.get("대상 객체", ""), f'{r.get("ID", "")} {r.get("시스템", "")} {r.get("방향", "")}',
                              f'주기: {r.get("주기", "")} · 키: {r.get("키 필드 (External ID)", "")} · 오류: {r.get("오류 처리", "")} · 정의서: {r.get("정의서", "")}',
                              r.get("방식", ""), f'Named Credential: {r.get("Named Credential", "")}', r.get("출처 REQ", ""), r.get("상태", "")])
    items.sort(key=lambda x: KIND_ORDER.index(x[0]))

    cols = ["구분", "객체", "대상", "내용", "구현 위치", "실행 모드·방식", "이 REQ 메모", "함께 쓰는 REQ", "상태"]
    rows = []
    first_id = {}  # 항목 번호 → 처음 나온 행 ID
    n = 0
    order = [q["REQ-ID"] for q in reqs]
    for q in reqs:
        rid = q["REQ-ID"]
        rows.append(("section", f'{rid}  {q.get("요구사항", "")}  —  구현 방식: {q.get("구현 방식", "")}'))
        for i, it in enumerate(items):
            owners = req_ids(it[6])
            if rid not in owners:
                continue
            others = ", ".join(k for k in sorted(owners, key=lambda k: order.index(k) if k in order else 99) if k != rid)
            values = it[:6] + [owners[rid], others, it[7]]
            if i in first_id:
                rows.append(("ref", values, first_id[i]))
            else:
                n += 1
                first_id[i] = f"R-{n:03d}"
                rows.append(values)
    leftover = [it for it in items if not set(req_ids(it[6])) & set(order)]
    if leftover:
        rows.append(("section", "공통 (대상 REQ 표기 없음)"))
        for it in leftover:
            rows.append(it[:6] + ["", it[6], it[7]])
    sheets["요구사항별 검토"] = write_sheet(
        wb, "요구사항별 검토", cols, [10, 16, 28, 60, 34, 20, 22, 22, 8], rows, "R", status_col="상태",
        note="data-model.md 화면·Validation Rule + automation.md §1 진입점·§2 처리·§3 승인·§4 비동기·§5 연동을 REQ 별로 묶었다. 여러 REQ 가 쓰는 행은 처음 나온 REQ 에만 검토 칸이 있고, 뒤에는 '↳ 행 ID' 로 다시 보여준다",
    )

    # 권한·공유 — OWD + Profile 작업
    cols = ["구분", "대상", "설정 값", "근거", "출처 REQ", "상태"]
    rows = [("section", "OWD (security.md §1) — 이 범위는 OWD 를 바꾸지 않는다")]
    t = next(t for t in sec if "Grant Access Using Hierarchies" in t["header"])
    for r in t["rows"]:
        rows.append(["OWD", r.get("객체", ""), f'내부 {r.get("내부", "")} / 외부 {r.get("외부", "")} · 변경 여부: {r.get("변경 여부", "")}',
                     r.get("근거", ""), r.get("출처 REQ", ""), r.get("상태", "")])
    rows.append(("section", "Profile 작업 (security.md §5) — PL 이 Setup 에서 직접 설정 (ADR 0002). 필드·클래스 배포 뒤 Org 마다 dev → qa → uat → 운영"))
    for t in sec:
        h = t["header"]
        if "객체.필드" in h and "영업 Profile 4종" in h:
            for r in t["rows"]:
                rows.append(["필드 권한", r.get("객체.필드", ""),
                             f'영업 Profile 4종: {r.get("영업 Profile 4종", "")} / 시스템 관리자: {r.get("시스템 관리자", "")}',
                             r.get("근거", ""), r.get("출처 REQ", ""), r.get("상태", "")])
        elif "Apex 클래스" in h and "대상 Profile" in h:
            for r in t["rows"]:
                rows.append(["Apex 클래스 접근", r.get("Apex 클래스", ""), r.get("대상 Profile", ""),
                             r.get("근거", ""), r.get("출처 REQ", ""), r.get("상태", "")])
    sheets["권한·공유"] = write_sheet(
        wb, "권한·공유", cols, [14, 34, 46, 56, 24, 8], rows, "P", status_col="상태",
        note="security.md §1 OWD + §5 Profile 작업. 영업 Profile 4종 = FKSM 사용자 / (팀장) / (부서장/본부장) / (대표)",
    )

    # 추적표 (검토 칸 없음 — 참고용)
    t = next(t for t in trace if t["header"][:2] == ["REQ-ID", "유형"])
    cols = ["REQ-ID", "유형", "구성요소", "위치", "구분", "기능 설계서", "비고"]
    rows = [[r.get(c, "") for c in cols] for r in t["rows"]]
    write_sheet(wb, "추적표", cols, [13, 13, 44, 32, 7, 16, 40], rows, "T", review=False,
                note="traceability.md §1 REQ × 구성요소 (참고용 — 의견은 해당 구성요소 시트에 적는다)")

    t = next(t for t in trace if "REQ 수" in t["header"])
    cols = ["구성요소", "유형", "REQ 수", "REQ", "기준 상태"]
    rows = [[r.get(c, "") if c != "REQ 수" else int(r.get(c) or 0) for c in cols] for r in t["rows"]]
    write_sheet(wb, "공유 구성요소", cols, [30, 12, 8, 80, 10], rows, "S", review=False,
                note="traceability.md §2 — 2개 이상 REQ 가 함께 쓰는 구성요소. 바꿀 때 영향이 크다")

    # ------------------------------------------------ 표지
    ws = cover
    ws.column_dimensions["A"].width = 24
    ws.column_dimensions["B"].width = 16
    ws.column_dimensions["C"].width = 16
    ws.column_dimensions["D"].width = 16
    ws.column_dimensions["E"].width = 16
    ws.column_dimensions["F"].width = 16
    ws["A1"] = "FKSM 기준 설계 검토서 — 개선요청"
    ws["A1"].font = Font(name=FONT, size=18, bold=True)
    info = [
        ("고객사", "FKSM"),
        ("문서명", "기준 설계 검토서 (미결·결정, 객체·필드, 요구사항별 화면·자동화·연동, 권한·공유)"),
        ("기준 버전", summary.get("기준 버전", "")),
        ("대상 REQ", summary.get("대상 REQ", "")),
        ("최종 갱신", summary.get("최종 갱신", "")),
        ("확정", summary.get("확정", "")),
        ("원장", "docs/design/baseline/ (md). 이 파일은 원장에서 만든 검토용 산출물이다. 원장이 바뀌면 scripts/baseline/build_review_xlsx.py 로 다시 만든다"),
        ("문서 구분", "내부 협의용 (Dev·PL). 고객 리뷰에 쓸 때는 미결·결정, 객체·필드, 요구사항별 검토 시트를 골라 공유한다"),
    ]
    r = 3
    for k, v in info:
        ws.cell(row=r, column=1, value=k).font = Font(name=FONT, size=10, bold=True)
        c = ws.cell(row=r, column=2, value=v)
        c.font = Font(name=FONT, size=10)
        c.alignment = Alignment(wrap_text=True, vertical="top")
        ws.merge_cells(start_row=r, start_column=2, end_row=r, end_column=6)
        ws.row_dimensions[r].height = 30 if len(str(v)) > 60 else 16
        r += 1

    r += 1
    ws.cell(row=r, column=1, value="현황 (자동 집계)").font = Font(name=FONT, size=12, bold=True)
    r += 1
    head = ["시트", "행 수", "설계·결정", "잠정·미결", "검토: 수정 필요", "검토: 질문"]
    for c, h in enumerate(head, 1):
        ws.cell(row=r, column=c, value=h)
    style_header(ws, r, len(head))
    r += 1
    first_stat = r
    for name in ["미결·결정", "객체·필드", "요구사항별 검토", "권한·공유"]:
        wsx, start, last, prefix = sheets[name]
        ncols = wsx.max_column
        status_idx = None
        for c in range(1, ncols + 1):
            if wsx.cell(row=start, column=c).value == "상태":
                status_idx = c
        result_idx = [c for c in range(1, ncols + 1) if wsx.cell(row=start, column=c).value == "검토 결과"][0]
        q = f"'{name}'"
        sc = get_column_letter(status_idx)
        rc = get_column_letter(result_idx)
        rng_s = f"{q}!${sc}${start + 1}:${sc}${last}"
        rng_r = f"{q}!${rc}${start + 1}:${rc}${last}"
        rng_a = f"{q}!$A${start + 1}:$A${last}"
        idp = f'"{prefix}-*"'
        ws.cell(row=r, column=1, value=name)
        ws.cell(row=r, column=2, value=f"=COUNTIF({rng_a},{idp})")
        ws.cell(row=r, column=3, value=f'=COUNTIFS({rng_a},{idp},{rng_s},"설계*")+COUNTIFS({rng_a},{idp},{rng_s},"결정*")+COUNTIFS({rng_a},{idp},{rng_s},"확정*")')
        ws.cell(row=r, column=4, value=f'=COUNTIFS({rng_a},{idp},{rng_s},"잠정*")+COUNTIFS({rng_a},{idp},{rng_s},"미결*")')
        ws.cell(row=r, column=5, value=f'=COUNTIFS({rng_a},{idp},{rng_r},"수정 필요")')
        ws.cell(row=r, column=6, value=f'=COUNTIFS({rng_a},{idp},{rng_r},"질문")')
        for c in range(1, 7):
            cell = ws.cell(row=r, column=c)
            cell.font = Font(name=FONT, size=10)
            cell.border = BORDER
            if c > 1:
                cell.number_format = "#,##0"
        r += 1
    ws.cell(row=r, column=1, value="합계").font = Font(name=FONT, size=10, bold=True)
    for c in range(2, 7):
        col = get_column_letter(c)
        cell = ws.cell(row=r, column=c, value=f"=SUM({col}{first_stat}:{col}{r - 1})")
        cell.font = Font(name=FONT, size=10, bold=True)
        cell.border = BORDER
        cell.number_format = "#,##0"
    ws.cell(row=r, column=1).border = BORDER

    r += 2
    ws.cell(row=r, column=1, value="검토 방법").font = Font(name=FONT, size=12, bold=True)
    guide = [
        ("범위", "이 검토서는 기준 설계(구조) 검토다 — 객체·필드 속성, 자동화 진입점, 권한·공유, 연동 목록, REQ 사이 충돌을 본다. '요구사항별 검토' 시트도 기준 설계 행을 REQ 별로 다시 보여주는 것이고 기능 설계서가 아니다. 동작·예외·화면 문구·테스트(예: 'Comment 가 없으면 어떤 메시지를 보여주나', '회수는 어떻게 처리하나')에 대한 의견은 원장에 반영하지 않고, 해당 REQ 의 기능 설계서 '확인 필요' 로 넘겨 기능 설계 리뷰(G3 기능 설계서)에서 정한다."),
        ("1.", "노란 칸만 적는다: 검토 결과(목록: 동의 / 수정 필요 / 질문), 검토 의견, 검토자. 다른 칸은 원장에서 만든 값이라 고치지 않는다 — 고칠 내용은 '검토 의견' 에 적는다."),
        ("2.", "예) 객체·필드 시트 Std_Dir_Cost__c 행 → 검토 결과 '수정 필요', 검토 의견 'ERP 응답이 소수 없는 원 단위라 Currency(18,0) 으로', 검토자 '홍길동'."),
        ("3.", "PL 이 협의 후 'PL 결정'(목록: 반영 / 원안 유지 / 보류 / 기능 설계로)과 '결정 메모' 를 적는다. '기능 설계로' 는 동작·예외 의견을 해당 REQ 기능 설계서 '확인 필요' 로 넘기는 것이다. 미결·결정 시트의 미결 항목은 선택한 안과 근거를 '결정 메모' 에 적는다."),
        ("4.", "반영: 파일을 저장하고 Claude 에게 '기준 설계 검토 의견 반영해줘 <파일 경로>' 라고 하면, 'PL 결정 = 반영' 인 행을 원장(md)에 고치고 README §4 이력에 남긴 뒤 다음 버전 검토서를 다시 만든다."),
        ("5.", "행 ID(I-001, F-001, R-001, P-001)는 이 버전 안에서만 쓰는 번호다. 의견을 말로 주고받을 때 ID 와 API Name 을 함께 쓴다. 요구사항별 검토 시트에서 여러 REQ 가 함께 쓰는 행은 처음 나온 REQ 에만 검토 칸이 있고, 다른 REQ 구역에는 회색 '↳ R-nnn' 행으로 다시 보인다 — 의견은 원래 행에 적는다."),
        ("6.", "상태 색: 설계(파랑) — PL 확정 대기 / 잠정(주황) — 근거 REQ 미확정·미결 / 확정·결정(초록) / 폐기(회색)."),
    ]
    r += 1
    for k, v in guide:
        ws.cell(row=r, column=1, value=k).font = Font(name=FONT, size=10)
        c = ws.cell(row=r, column=2, value=v)
        c.font = Font(name=FONT, size=10)
        c.alignment = Alignment(wrap_text=True, vertical="top")
        ws.merge_cells(start_row=r, start_column=2, end_row=r, end_column=6)
        ws.row_dimensions[r].height = 30 if len(v) <= 120 else 58
        r += 1
    for row in ws.iter_rows(min_row=3, max_row=10):
        for cell in row:
            if cell.column == 1:
                cell.alignment = Alignment(vertical="top")

    if out_path is None:
        out_path = ROOT / "docs" / "design" / "deliverables" / f"FKSM_기준설계_검토_{version}.xlsx"
    out_path = Path(out_path)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    # openpyxl 은 수식 결과를 저장하지 않으므로 Excel 이 열 때 다시 계산하게 한다
    wb.calculation.fullCalcOnLoad = True
    wb.save(out_path)
    return out_path, {k: count_ids(v) for k, v in sheets.items()}


if __name__ == "__main__":
    path, counts = build(sys.argv[1] if len(sys.argv) > 1 else None)
    print(path)
    for k, v in counts.items():
        print(f"  {k}: {v}행")
