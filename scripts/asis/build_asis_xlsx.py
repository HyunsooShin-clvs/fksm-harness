"""AS-IS 산출물 md(docs/as-is/, docs/design/interfaces/IF-ERP-*.md)를 고객 제출용 xlsx 로 만든다.

md 가 원본이다. xlsx 는 md 에서 다시 만든다 — xlsx 를 직접 고치지 않는다.
시트는 md 의 `## ` 절 단위로 나눈다 (연동개발명세서는 인터페이스 하나가 시트 하나).
절 안의 제목·문단·목록·코드 블록·표를 위에서 아래로 그대로 옮긴다.

사용: python scripts/asis/build_asis_xlsx.py [버전]   (기본 v0.1)
출력: docs/as-is/deliverables/FKSM_<산출물>_AS-IS_<버전>.xlsx
"""

import re
import sys
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter

ROOT = Path(__file__).resolve().parents[2]
ASIS = ROOT / "docs" / "as-is"
IFDIR = ROOT / "docs" / "design" / "interfaces"
OUTDIR = ASIS / "deliverables"

FONT = "Arial"
HEAD_FILL = PatternFill("solid", fgColor="1F3864")
TITLE_FILL = PatternFill("solid", fgColor="D9E1F2")
SUB_FILL = PatternFill("solid", fgColor="EDF1F9")
CODE_FILL = PatternFill("solid", fgColor="F2F2F2")
THIN = Side(style="thin", color="BFBFBF")
BORDER = Border(left=THIN, right=THIN, top=THIN, bottom=THIN)
MAX_WIDTH = 60


def clean(text):
    s = text.strip().replace("\\|", "|")
    s = re.sub(r"`([^`]*)`", r"\1", s)
    s = re.sub(r"\*\*([^*]*)\*\*", r"\1", s)
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    s = s.replace("<br>", "\n")
    return s


def split_row(line):
    body = line.strip()
    body = body[1:] if body.startswith("|") else body
    body = body[:-1] if body.endswith("|") else body
    return [clean(c) for c in re.split(r"(?<!\\)\|", body)]


def to_value(s):
    if re.fullmatch(r"-?\d+", s) and len(s) < 12 and not (len(s) > 1 and s.startswith("0")):
        return int(s)
    return s


def blocks(lines):
    """md 줄을 (종류, 내용) 블록으로 나눈다: heading/table/code/text."""
    out = []
    i = 0
    while i < len(lines):
        ln = lines[i]
        if ln.startswith("```"):
            j = i + 1
            buf = []
            while j < len(lines) and not lines[j].startswith("```"):
                buf.append(lines[j])
                j += 1
            out.append(("code", (ln[3:].strip(), buf)))
            i = j + 1
            continue
        m = re.match(r"^(#{1,6})\s+(.*)$", ln)
        if m:
            out.append(("heading", (len(m.group(1)), clean(m.group(2)))))
            i += 1
            continue
        if ln.startswith("|") and i + 1 < len(lines) and re.match(r"^\|\s*:?-{3,}", lines[i + 1]):
            header = split_row(ln)
            rows = []
            j = i + 2
            while j < len(lines) and lines[j].startswith("|"):
                cells = split_row(lines[j])
                rows.append((cells + [""] * len(header))[: len(header)])
                j += 1
            out.append(("table", (header, rows)))
            i = j
            continue
        if ln.strip() and not ln.startswith("<!--"):
            out.append(("text", clean(re.sub(r"^>\s?", "", ln))))
        i += 1
    return out


def sections(path):
    """파일을 `## ` 절로 나눈다. 첫 `## ` 앞부분은 머리말."""
    lines = path.read_text(encoding="utf-8").splitlines()
    title = ""
    pre, secs, cur = [], [], None
    for ln in lines:
        if ln.startswith("# ") and not title:
            title = clean(ln[2:])
            continue
        if ln.startswith("## "):
            cur = [clean(ln[3:]), []]
            secs.append(cur)
            continue
        (cur[1] if cur else pre).append(ln)
    return title, pre, secs


class SheetWriter:
    def __init__(self, ws):
        self.ws = ws
        self.r = 1
        self.widths = {}
        self.max_cols = 1

    def _w(self, col, text):
        longest = max((len(x) for x in str(text).split("\n")), default=0)
        self.widths[col] = max(self.widths.get(col, 8), min(MAX_WIDTH, longest + 2))

    def title(self, text, level=1):
        c = self.ws.cell(row=self.r, column=1, value=text)
        c.font = Font(name=FONT, size=14 if level == 1 else (12 if level == 2 else 11), bold=True)
        if level <= 2:
            c.fill = TITLE_FILL
        elif level == 3:
            c.fill = SUB_FILL
        self.r += 1

    def text(self, text, mono=False):
        c = self.ws.cell(row=self.r, column=1, value=text)
        c.font = Font(name="Consolas" if mono else FONT, size=10)
        c.alignment = Alignment(wrap_text=False, vertical="top")
        if mono:
            c.fill = CODE_FILL
        self.r += 1

    def table(self, header, rows):
        for ci, h in enumerate(header, 1):
            c = self.ws.cell(row=self.r, column=ci, value=h)
            c.font = Font(name=FONT, size=10, bold=True, color="FFFFFF")
            c.fill = HEAD_FILL
            c.alignment = Alignment(wrap_text=True, vertical="center", horizontal="center")
            c.border = BORDER
            self._w(ci, h)
        self.r += 1
        for row in rows:
            for ci, v in enumerate(row, 1):
                c = self.ws.cell(row=self.r, column=ci, value=to_value(v))
                c.font = Font(name=FONT, size=10)
                c.alignment = Alignment(wrap_text=True, vertical="top")
                c.border = BORDER
                self._w(ci, v)
            self.r += 1
        self.max_cols = max(self.max_cols, len(header))
        self.r += 1

    def render(self, md_lines):
        for kind, val in blocks(md_lines):
            if kind == "heading":
                self.title(val[1], val[0])
            elif kind == "text":
                self.text(val)
            elif kind == "code":
                lang, buf = val
                if lang:
                    self.text(f"[{lang}]", mono=True)
                for ln in buf:
                    self.text(ln, mono=True)
                self.r += 1
            elif kind == "table":
                self.table(*val)

    def finish(self):
        # 첫 열은 제목·문단이 길어 넓히지 않는다 (표 기준 폭)
        for col, w in self.widths.items():
            self.ws.column_dimensions[get_column_letter(col)].width = w
        self.ws.sheet_view.showGridLines = False


def sheet_name(text, used):
    s = re.sub(r"[\[\]\*\?/\\:]", "", text)
    m = re.search(r"\(([A-Za-z0-9_]+)\)\s*$", s)  # '거래처 (Account)' → 'Account 거래처'
    if m:
        s = f"{m.group(1)} {s[: m.start()].strip()}"
    s = s.strip()[:31] or "Sheet"
    base, n = s, 2
    while s in used:
        suffix = f"~{n}"
        s = base[: 31 - len(suffix)] + suffix
        n += 1
    used.add(s)
    return s


def build_doc(md, out, cover_note):
    title, pre, secs = sections(md)
    wb = Workbook()
    used = set()
    ws = wb.active
    ws.title = sheet_name("표지", used)
    w = SheetWriter(ws)
    w.title(title)
    w.render(pre)
    w.text("")
    w.text(cover_note)
    w.text("")
    w.title("시트 목록", 3)
    w.table(["시트", "절"], [[sheet_name_preview(s[0]), s[0]] for s in secs])
    w.finish()
    for name, body in secs:
        ws = wb.create_sheet(sheet_name(name, used))
        sw = SheetWriter(ws)
        sw.title(name, 2)
        sw.render(body)
        sw.finish()
    wb.save(out)
    print(f"작성: {out.relative_to(ROOT).as_posix()} (시트 {len(wb.sheetnames)})")


def sheet_name_preview(text):
    return sheet_name(text, set())


def build_interfaces(out, cover_note):
    files = sorted(IFDIR.glob("IF-ERP-*.md"))
    wb = Workbook()
    used = set()
    ws = wb.active
    ws.title = sheet_name("표지", used)
    w = SheetWriter(ws)
    w.title("연동개발명세서 (AS-IS) — FKSM ERP")
    w.text("기준: 운영 Org 소스 retrieve (2026-12-08, 커밋 28db868). 원본: docs/design/interfaces/IF-ERP-*.md (하네스 인터페이스 정의서 양식)")
    w.text(cover_note)
    w.text("")
    # 인터페이스 목록: 03_자동화정의서.md §5 표
    auto = ASIS / "03_자동화정의서.md"
    listed = False
    if auto.exists():
        _, _, secs = sections(auto)
        for name, body in secs:
            if name.startswith("5."):
                w.title("인터페이스 목록 (자동화 정의서 §5)", 3)
                for kind, val in blocks(body):
                    if kind == "table":
                        w.table(*val)
                        listed = True
                break
    if not listed:
        rows = []
        for f in files:
            t = f.read_text(encoding="utf-8").splitlines()[0]
            rows.append([f.stem, clean(t.lstrip("# "))])
        w.table(["IF-ID", "이름"], rows)
    w.finish()
    for f in files:
        title, pre, secs = sections(f)
        ws = wb.create_sheet(sheet_name(f.stem, used))
        sw = SheetWriter(ws)
        sw.title(title)
        sw.render(pre)
        for name, body in secs:
            sw.title(name, 2)
            sw.render(body)
        sw.finish()
    wb.save(out)
    print(f"작성: {out.relative_to(ROOT).as_posix()} (시트 {len(wb.sheetnames)}, 인터페이스 {len(files)})")


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ver = sys.argv[1] if len(sys.argv) > 1 else "v0.1"
    OUTDIR.mkdir(parents=True, exist_ok=True)
    note = f"버전 {ver} — md 원본에서 scripts/asis/build_asis_xlsx.py 로 생성. 수정은 md 를 고친 뒤 다시 생성한다."
    docs = [
        ("01_객체정의서.md", "객체정의서"),
        ("02_필드정의서.md", "필드정의서"),
        ("03_자동화정의서.md", "자동화정의서"),
        ("04_권한공유정의서.md", "권한공유정의서"),
        ("05_프로그램목록.md", "프로그램목록"),
    ]
    for md, name in docs:
        p = ASIS / md
        if p.exists():
            build_doc(p, OUTDIR / f"FKSM_{name}_AS-IS_{ver}.xlsx", note)
        else:
            print(f"건너뜀: {md} 없음")
    if list(IFDIR.glob("IF-ERP-*.md")):
        build_interfaces(OUTDIR / f"FKSM_연동개발명세서_AS-IS_{ver}.xlsx", note)


if __name__ == "__main__":
    main()
