"""기능 설계서(md) → PL 협의용 HTML 검토본 생성 (하네스 시범, FKSM).

md 설계서가 원장이고 이 HTML 은 읽기용이다. 각 REQ 브랜치의 설계서를 `git show <branch>:<path>` 로 읽어
한 페이지로 묶고, REQ 마다 처리 흐름도(inline SVG)를 넣는다. Mermaid 블록은 artifact 에서 렌더되지 않으므로 빼고
흐름도로 대신한다.

    python scripts/design/build_review_html.py [--repo <git 저장소>] [--out <html>]
"""

import argparse
import html
import re
import subprocess
from datetime import date
from pathlib import Path

# ---------------------------------------------------------------- 대상 설계서
DOCS = [
    ("REQ-INT-001", "feature/REQ-INT-001-listprice-usecust", "docs/design/REQ-INT-001_ListPriceUseCust.md"),
    ("REQ-SAL-002", "feature/REQ-SAL-002-std-cost", "docs/design/REQ-SAL-002_StdCostDisplay.md"),
    ("REQ-SAL-003", "feature/REQ-SAL-003-reflevel-disable", "docs/design/REQ-SAL-003_RefLevelDisable.md"),
    ("REQ-SAL-004", "feature/REQ-SAL-004-asno-case-link", "docs/design/REQ-SAL-004_AsNoCaseLink.md"),
    ("REQ-SAL-007", "feature/REQ-SAL-007-item-refresh", "docs/design/REQ-SAL-007_ItemEditRefresh.md"),
    ("REQ-SAL-008", "feature/REQ-SAL-008-account-code-search", "docs/design/REQ-SAL-008_AccountCodeSearch.md"),
    ("REQ-SVC-001", "feature/REQ-SVC-001-approval-comment", "docs/design/REQ-SVC-001_ApprovalComment.md"),
    ("REQ-SVC-002", "feature/REQ-SVC-002-seallist-bom", "docs/design/REQ-SVC-002_SealListBom.md"),
]

# 첫 화면 공유 구성요소 지도: (REQ, 견적제품관리 LWC, Ctr_CreateQuote, Ctr_GetListPrice, ERP 연동, 그 밖의 변경, 기준 변경 요청 행)
MATRIX = [
    ("REQ-INT-001", 1, 0, 1, "IF-ERP-001 요청에 UseCustCd", "-", 0),
    ("REQ-SAL-002", 1, 1, 0, "IF-ERP-001 응답 3키", "QuoteLineItem 필드 3 · Ctr_DuplicateRecord", 0),
    ("REQ-SAL-003", 1, 1, 0, "-", "-", 6),
    ("REQ-SAL-004", 1, 0, 0, "IF-ERP-002 (현행 그대로)", "Ctr_RepairSearch", 6),
    ("REQ-SAL-007", 0, 0, 0, "-", "quickActionItemSearch", 3),
    ("REQ-SAL-008", 0, 0, 0, "-", "거래처 picker 12개 (LWC 4개)", 0),
    ("REQ-SVC-001", 0, 0, 0, "IF-ERP-005 (현행 그대로)", "Case_ApprovalProcess4 · TriggerHandler_Case · Case 필드 1", 1),
    ("REQ-SVC-002", 0, 0, 0, "-", "Asset.F_Account_BoM__c · createCase", 0),
]

# ---------------------------------------------------------------- 흐름도 데이터
# node: (id, lane, row, label, sub, hi, kind)   edge: (from, to, label, dashed)
FLOWS = {
    "REQ-INT-001": dict(
        lanes=["영업 담당자 · 화면(LWC)", "Apex", "ERP"],
        nodes=[
            ("load", 1, 0, "화면 로드 조회", "사용처 거래처코드 확보", 0, ""),
            ("click", 0, 0, "행 '조회' 클릭", "견적제품관리", 0, ""),
            ("lwc", 0, 1, "searchPrice", "apiParams + useCustCd", 1, ""),
            ("apex", 1, 2, "Ctr_GetListPrice", "UseCustCd 키 추가 (null→\"\")", 1, ""),
            ("erp", 2, 3, "POST /api/listprice", "IF-ERP-001", 0, ""),
            ("ret", 1, 4, "응답 Map 반환", "변경 없음", 0, ""),
            ("show", 0, 5, "행에 단가 표시", "변경 없음", 0, ""),
        ],
        edges=[
            ("click", "lwc", "", 0),
            ("load", "lwc", "useCustCustCd", 0),
            ("lwc", "apex", "호출", 0),
            ("apex", "erp", "요청 본문", 0),
            ("erp", "ret", "단가 응답", 0),
            ("ret", "show", "", 0),
        ],
        caption="'조회' 한 번에 사용처 코드가 ERP 요청 본문까지 실려 가는 길. 사용처가 없거나 코드가 비면 빈 문자열을 보낸다.",
    ),
    "REQ-SAL-002": dict(
        lanes=["화면(LWC)", "Apex", "Salesforce DB", "ERP"],
        nodes=[
            ("click", 0, 0, "행 '조회' 클릭", "견적제품관리", 0, ""),
            ("glp", 1, 1, "Ctr_GetListPrice", "변경 없음 · 응답 그대로", 0, ""),
            ("erp", 3, 2, "/api/listprice 응답", "+ 표준원가 3키", 1, ""),
            ("show", 0, 3, "단가정보 영역 표시", "종전Level 오른쪽 3항목", 1, ""),
            ("save", 1, 4, "createQuoteLineItem", "FromData · 3키 → 필드", 1, ""),
            ("qli", 2, 5, "QuoteLineItem", "Std_* 필드 3개 (신규)", 1, ""),
            ("dup", 1, 6, "Ctr_DuplicateRecord", "복제 SOQL 에 3필드", 1, ""),
        ],
        edges=[
            ("click", "glp", "호출", 0),
            ("glp", "erp", "요청", 0),
            ("erp", "show", "응답 Map", 0),
            ("show", "save", "'저장'", 0),
            ("save", "qli", "insert / update", 0),
            ("qli", "dup", "견적 복제", 1),
        ],
        caption="ERP 응답의 표준원가 3개 값이 화면 표시 → 견적제품 저장 → 견적 복제까지 따라가는 길. 다시 열 때는 getExistingQuoteLineItems 가 저장값을 읽는다.",
    ),
    "REQ-SAL-003": dict(
        lanes=["화면(LWC)", "Apex (Ctr_CreateQuote)", "Salesforce DB"],
        nodes=[
            ("pick", 0, 0, "Price Type 선택", "Repair 기회는 New 불가", 1, ""),
            ("dis", 0, 1, "New → Level 비움", "선택 상자 비활성", 1, ""),
            ("save", 0, 2, "'저장'", "견적제품관리", 0, ""),
            ("rule", 1, 3, "applyRefLevelRule", "New 행만 고름", 1, ""),
            ("lock", 1, 4, "잠긴 견적인가?", "isRefLevelLocked", 1, "dec"),
            ("keep", 1, 5, "기존 행 저장값 유지", "신규 행만 null", 1, ""),
            ("clear", 2, 5, "Ref_Level__c = null", "New 행 모두", 1, ""),
            ("dml", 2, 6, "insert / update", "Tri_QuoteLineItem 변경 없음", 0, ""),
        ],
        edges=[
            ("pick", "dis", "New", 0),
            ("dis", "save", "", 0),
            ("save", "rule", "saveQuoteLineItems", 0),
            ("rule", "lock", "", 0),
            ("lock", "keep", "예", 0),
            ("lock", "clear", "아니오", 0),
            ("keep", "dml", "", 0),
            ("clear", "dml", "", 0),
        ],
        caption="화면이 막고 서버가 한 번 더 비운다. 승인 끝난 잠긴 견적은 기존 규칙대로 저장된 Level 을 건드리지 않는다.",
    ),
    "REQ-SAL-004": dict(
        lanes=["화면(LWC)", "Apex", "Salesforce DB", "ERP"],
        nodes=[
            ("ask", 0, 0, "AS No 입력 · 조회", "REPAIR NO 모달", 0, ""),
            ("srch", 1, 1, "searchCaseByRepairReqNo", "+ 법인코드 조건", 1, ""),
            ("case", 2, 2, "Case 1건", "요청서번호 + Co_Cd__c", 0, ""),
            ("card", 0, 3, "'Repair/AS 연결' 카드", "품목코드 · Equip · 수량", 1, ""),
            ("apply", 0, 4, "'적용'", "빈 값 빼고 덮어쓰기", 1, ""),
            ("clr", 0, 5, "품목코드 바뀌면", "단가 조회 결과 지움", 1, ""),
            ("calc", 0, 6, "recalcRow()", "금액 재계산", 1, ""),
            ("save", 1, 7, "saveQuoteLineItems", "변경 없음", 0, ""),
            ("qli", 2, 8, "QuoteLineItem", "Tri_QuoteLineItem", 0, ""),
            ("fc", 3, 9, "ERP Forecast", "IF-ERP-002 · 네고·수주검토", 0, ""),
        ],
        edges=[
            ("ask", "srch", "조회", 0),
            ("srch", "case", "USER_MODE", 0),
            ("case", "card", "품목 · 수량 · Seal List", 0),
            ("card", "apply", "", 0),
            ("apply", "clr", "", 0),
            ("clr", "calc", "", 0),
            ("calc", "save", "'저장'", 0),
            ("save", "qli", "DML", 0),
            ("qli", "fc", "Que_QuoteEstimateSync", 1),
        ],
        caption="AS No 로 찾은 Case 값이 견적제품 행에 들어가고 저장 뒤 기존 ERP Forecast 전송까지 이어진다. 주황 부분만 이번에 바뀐다.",
    ),
    "REQ-SAL-007": dict(
        lanes=["사용자", "화면(LWC)", "Apex", "레코드 화면(LDS)"],
        nodes=[
            ("qa", 0, 0, "'품목 수정'", "Case.editCaseItem", 0, ""),
            ("modal", 1, 1, "quickActionItemSearch", "품목 선택 모달", 0, ""),
            ("apex", 2, 2, "updateCaseItemFields", "Lwc_Case · 변경 없음", 0, ""),
            ("notify", 1, 3, "notifyRecordUpdate", "Available(recordId)", 1, ""),
            ("lds", 3, 4, "필드 · 하이라이트 패널", "새 값을 다시 읽음", 1, ""),
        ],
        edges=[
            ("qa", "modal", "열기", 0),
            ("modal", "apex", "'적용'", 0),
            ("apex", "notify", "저장 성공", 0),
            ("notify", "lds", "레코드 바뀜 알림", 0),
        ],
        caption="저장은 지금도 된다. 빠진 것은 마지막 알림 한 단계이고, 이를 더하면 새로고침 없이 화면이 바뀐다.",
    ),
    "REQ-SAL-008": dict(
        lanes=["사용자", "lightning-record-picker", "Account"],
        nodes=[
            ("type", 0, 0, "거래처명 또는 코드 입력", "생성 화면 4종", 0, ""),
            ("match", 1, 1, "matching-info", "Name + Cust_Cd__c", 1, ""),
            ("acc", 2, 2, "Account 검색", "사용자 권한으로", 0, ""),
            ("disp", 1, 3, "결과 목록 보조 줄", "display-info: Cust_Cd__c", 1, ""),
            ("sel", 0, 4, "거래처 선택", "입력란엔 거래처명", 0, ""),
        ],
        edges=[
            ("type", "match", "", 0),
            ("match", "acc", "검색", 0),
            ("acc", "disp", "결과", 0),
            ("disp", "sel", "", 0),
        ],
        caption="Apex 없이 Base Component 속성 두 개만 더한다. Case 생성·복제·주문 화면이 이미 이렇게 동작한다.",
    ),
    "REQ-SVC-001": dict(
        lanes=["상신자", "팀장", "부서장", "Case before update", "ERP"],
        nodes=[
            ("sub", 0, 0, "결재 상신", "Comment 필수", 1, ""),
            ("chk", 3, 1, "Submitted 감지", "상신 Comment 확인", 1, ""),
            ("lead", 1, 2, "팀장 승인 · 반려", "Comment 필수", 1, ""),
            ("mark", 3, 3, "마커 변경 감지", "Comment 없으면 거부", 1, ""),
            ("head", 2, 4, "부서장 승인 · 반려", "Comment 선택", 0, ""),
            ("fin", 3, 5, "최종 승인 감지", "영업팀장 의견 3필드", 1, ""),
            ("rej", 2, 6, "반려로 끝남", "의견 갱신 없음", 0, ""),
            ("erp", 4, 6, "IF-ERP-005", "Que_CaseErpSync · 현행", 0, ""),
        ],
        edges=[
            ("sub", "chk", "상태 → Submitted", 0),
            ("chk", "lead", "팀원 상신", 0),
            ("chk", "head", "상신자가 팀장", 1),
            ("lead", "mark", "필드 업데이트", 0),
            ("mark", "head", "승인", 0),
            ("head", "fin", "최종 승인", 0),
            ("head", "rej", "반려", 0),
            ("fin", "erp", "after update", 0),
        ],
        caption="승인 화면의 Comment 는 Flow·Validation Rule 로 읽을 수 없어, 승인 단계마다 필드 업데이트로 Case 저장을 일으키고 before update 에서 승인 이력을 읽는다. 회수(Recall)는 검증·갱신하지 않는다.",
    ),
    "REQ-SVC-002": dict(
        lanes=["사용자", "Case 생성 화면 picker", "Asset (Seal List)"],
        nodes=[
            ("type", 0, 0, "Item No 또는 BoM 입력", "Seal List Item No 란", 0, ""),
            ("match", 1, 1, "matching-info", "+ BoM__c", 1, ""),
            ("asset", 2, 2, "Asset 검색", "사용자 권한으로", 0, ""),
            ("f", 2, 3, "F_Account_BoM__c", "수식: 거래처 / BoM (신규)", 1, ""),
            ("disp", 1, 4, "결과 목록 보조 줄", "'거래처 / BoM'", 1, ""),
            ("sel", 0, 5, "Seal List 선택", "", 0, ""),
        ],
        edges=[
            ("type", "match", "", 0),
            ("match", "asset", "검색", 0),
            ("asset", "f", "", 0),
            ("f", "disp", "display-info", 0),
            ("disp", "sel", "", 0),
        ],
        caption="같은 Item No 가 여러 거래처에 있을 때 보조 줄의 '거래처 / BoM' 으로 고른다. 거래처는 Seal List 의 AccountId 기준.",
    ),
}

LW, BW, BH, RH, TOP = 204, 184, 54, 86, 48


def text_w(s, size):
    return sum(size * (1.0 if ord(c) > 0x2E80 else 0.56) for c in s)


def svg_text(x, y, s, size, cls, maxw):
    fit = f' textLength="{maxw:.0f}" lengthAdjust="spacingAndGlyphs"' if text_w(s, size) > maxw else ""
    return f'<text x="{x:.0f}" y="{y:.0f}" class="{cls}" text-anchor="middle"{fit}>{html.escape(s)}</text>'


def render_flow(key, f):
    lanes, nodes, edges = f["lanes"], f["nodes"], f["edges"]
    rows = max(n[2] for n in nodes) + 1
    W, H = 10 + LW * len(lanes) + 10, TOP + rows * RH
    pos = {}
    out = []
    mid = f"ah-{key.lower()}"
    out.append(
        f'<svg viewBox="0 0 {W} {H}" role="img" aria-label="{html.escape(f["caption"])}" style="min-width:{min(W, 640)}px">'
        f'<defs><marker id="{mid}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">'
        f'<path d="M0,0 L10,5 L0,10 z" fill="currentColor"/></marker></defs>'
    )
    for i, name in enumerate(lanes):
        x = 10 + i * LW
        out.append(f'<rect x="{x + 2}" y="0" width="{LW - 4}" height="{H}" class="lane{i % 2}"/>')
        out.append(svg_text(x + LW / 2, 24, name, 12.5, "lh", LW - 16))
    for nid, lane, row, label, sub, hi, kind in nodes:
        x, y = 10 + lane * LW + (LW - BW) / 2, TOP + row * RH
        pos[nid] = (x, y, lane, row)
        cls = "nd hi" if hi else "nd"
        if kind == "dec":
            p = f"{x + 14},{y} {x + BW - 14},{y} {x + BW},{y + BH / 2} {x + BW - 14},{y + BH} {x + 14},{y + BH} {x},{y + BH / 2}"
            out.append(f'<polygon points="{p}" class="{cls}"/>')
        else:
            out.append(f'<rect x="{x}" y="{y}" width="{BW}" height="{BH}" rx="6" class="{cls}"/>')
        cx = x + BW / 2
        if sub:
            out.append(svg_text(cx, y + 22, label, 13, "nl", BW - 14))
            out.append(svg_text(cx, y + 40, sub, 11.5, "ns", BW - 14))
        else:
            out.append(svg_text(cx, y + 32, label, 13, "nl", BW - 14))
    for a, b, label, dashed in edges:
        ax, ay, al, ar = pos[a]
        bx, by, bl, br = pos[b]
        dash = ' stroke-dasharray="5 4"' if dashed else ""
        if al == bl:
            cx = ax + BW / 2
            d = f"M{cx:.0f},{ay + BH} V{by - 2}"
            lx, ly, anchor = cx + 8, (ay + BH + by) / 2 + 4, "start"
        else:
            sgn = 1 if bl > al else -1
            sx = ax + BW / 2 + sgn * 44
            tx = bx + BW / 2 - sgn * 44
            ym = ay + BH + 16
            d = f"M{sx:.0f},{ay + BH} V{ym:.0f} H{tx:.0f} V{by - 2}"
            lx, ly, anchor = (sx + tx) / 2, ym - 5, "middle"
        out.append(f'<path d="{d}" class="ed"{dash} marker-end="url(#{mid})"/>')
        if label:
            out.append(f'<text x="{lx:.0f}" y="{ly:.0f}" class="el" text-anchor="{anchor}">{html.escape(label)}</text>')
    out.append("</svg>")
    return (
        f'<figure class="flow"><div class="scroll">{"".join(out)}</div>'
        f'<figcaption><b>처리 흐름.</b> {html.escape(f["caption"])} <span class="key">주황 = 이 REQ 에서 바꾸는 곳, 점선 = 조건부</span></figcaption></figure>'
    )


# ---------------------------------------------------------------- md → html
def inline(t):
    parts = re.split(r"(`[^`]*`)", t)
    out = []
    for p in parts:
        if p.startswith("`") and p.endswith("`") and len(p) >= 2:
            out.append(f"<code>{html.escape(p[1:-1])}</code>")
            continue
        s = html.escape(p, quote=False)
        s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)
        s = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", lambda m: f'<span class="ref" title="{m.group(2)}">{m.group(1)}</span>', s)
        s = s.replace("&lt;br/&gt;", "<br>").replace("&lt;br&gt;", "<br>")
        out.append(s)
    return "".join(out)


def split_row(line):
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|"):
        s = s[:-1]
    cells, cur, in_code = [], "", False
    i = 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s) and s[i + 1] == "|":
            cur += "|"
            i += 2
            continue
        if c == "`":
            in_code = not in_code
        if c == "|" and not in_code:
            cells.append(cur.strip())
            cur = ""
        else:
            cur += c
        i += 1
    cells.append(cur.strip())
    return cells


def table_html(lines):
    head = split_row(lines[0])
    body = [split_row(l) for l in lines[2:]]
    th = "".join(f"<th>{inline(c)}</th>" for c in head)
    trs = []
    for r in body:
        tds = "".join(f'<td data-l="{html.escape(re.sub(r"[`*]", "", head[i]) if i < len(head) else "")}">{inline(c)}</td>' for i, c in enumerate(r))
        trs.append(f"<tr>{tds}</tr>")
    return f'<div class="scroll"><table class="stack"><thead><tr>{th}</tr></thead><tbody>{"".join(trs)}</tbody></table></div>'


LIST_RE = re.compile(r"^(\s*)([-*]|\d+\.)\s+(.*)$")


def md_to_html(md, hshift=1):
    lines = md.split("\n")
    out, para, i = [], [], 0

    def flush():
        if para:
            out.append(f"<p>{inline(' '.join(para))}</p>")
            para.clear()

    while i < len(lines):
        ln = lines[i]
        if ln.startswith("```"):
            flush()
            lang = ln[3:].strip()
            buf = []
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                buf.append(lines[i])
                i += 1
            i += 1
            if lang != "mermaid":
                out.append(f'<pre><code>{html.escape(chr(10).join(buf))}</code></pre>')
            continue
        m = re.match(r"^(#{1,6})\s+(.*)$", ln)
        if m:
            flush()
            lvl = min(6, len(m.group(1)) + hshift)
            out.append(f"<h{lvl}>{inline(m.group(2))}</h{lvl}>")
            i += 1
            continue
        if ln.lstrip().startswith("|"):
            flush()
            buf = []
            while i < len(lines) and lines[i].lstrip().startswith("|"):
                buf.append(lines[i])
                i += 1
            out.append(table_html(buf))
            continue
        if ln.startswith(">"):
            flush()
            buf = []
            while i < len(lines) and lines[i].startswith(">"):
                buf.append(lines[i][1:].strip())
                i += 1
            out.append(f"<blockquote>{inline(' '.join(buf))}</blockquote>")
            continue
        if LIST_RE.match(ln):
            flush()
            stack = []  # (indent, tag)
            items_open = []
            while i < len(lines):
                cur = lines[i]
                lm = LIST_RE.match(cur)
                if lm:
                    ind = len(lm.group(1))
                    tag = "ol" if lm.group(2)[0].isdigit() else "ul"
                    while stack and ind < stack[-1][0]:
                        out.append(f"</li></{stack.pop()[1]}>")
                    if not stack or ind > stack[-1][0]:
                        out.append(f"<{tag}>")
                        stack.append((ind, tag))
                    else:
                        out.append("</li>")
                    out.append(f"<li>{inline(lm.group(3))}")
                    i += 1
                elif cur.strip() and cur.startswith(" ") and stack:
                    out.append(" " + inline(cur.strip()))
                    i += 1
                else:
                    break
            while stack:
                out.append(f"</li></{stack.pop()[1]}>")
            continue
        if not ln.strip():
            flush()
            i += 1
            continue
        para.append(ln.strip())
        i += 1
    flush()
    return "\n".join(out)


def parse_doc(md):
    title = re.search(r"^#\s+(.*)$", md, re.M).group(1).strip()
    first = md.index("\n## ")
    head = md[:first]
    meta = {}
    for ln in head.split("\n"):
        if ln.startswith("|") and not re.match(r"^\|\s*-", ln):
            c = split_row(ln)
            if len(c) >= 2 and c[0] not in ("항목",):
                meta[c[0]] = c[1]
    secs = re.split(r"(?m)^(?=## )", md[first + 1:])
    return title, meta, [s for s in secs if s.strip()]


def section_num(sec):
    m = re.match(r"## (\d+)\.", sec)
    return int(m.group(1)) if m else 0


def git(repo, *args):
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, check=True).stdout.decode("utf-8")


def build(repo):
    parts, nav, stamp = [], [], []
    for req, branch, path in DOCS:
        md = git(repo, "show", f"{branch}:{path}").replace("\r\n", "\n")
        sha = git(repo, "rev-parse", "--short", branch).strip()
        stamp.append(f"{req} {sha}")
        title, meta, secs = parse_doc(md)
        name = title.replace(req, "").replace("설계서", "").strip()
        by = {section_num(s): s for s in secs}
        anchor = req.lower()
        nav.append(f'<a href="#{anchor}"><b>{req}</b> {html.escape(name)}</a>')
        chips = "".join(
            f"<span><i>{html.escape(k)}</i> {inline(meta[k])}</span>" for k in ("버전", "상태", "기준 설계") if k in meta
        )
        body = [md_to_html(by[1], 1), render_flow(req, FLOWS[req])]
        if 10 in by:
            body.append(f'<aside class="ask">{md_to_html(by[10], 1)}</aside>')
        for n in range(2, 10):
            if n in by:
                body.append(md_to_html(by[n], 1))
        parts.append(
            f'<section class="req band" id="{anchor}"><div class="wrap">'
            f'<p class="rid">{req} <span>· {html.escape(branch)} @ {sha}</span></p>'
            f"<h2>{html.escape(name)}</h2><p class=\"chips\">{chips}</p>{''.join(body)}</div></section>"
        )

    dot = lambda v: '<td class="on">●</td>' if v else '<td class="off">·</td>'
    rows = "".join(
        f'<tr><th scope="row"><a href="#{r[0].lower()}">{r[0]}</a></th>{dot(r[1])}{dot(r[2])}{dot(r[3])}'
        f'<td class="tx">{html.escape(r[4])}</td><td class="tx">{html.escape(r[5])}</td><td class="num">{r[6] or "·"}</td></tr>'
        for r in MATRIX
    )
    reqs_total = sum(r[6] for r in MATRIX)
    lwc_n = sum(r[1] for r in MATRIX)
    return TEMPLATE.format(
        matrix=rows,
        reqs_total=reqs_total,
        lwc_n=lwc_n,
        nav="".join(nav),
        sections="".join(parts),
        today=date.today().isoformat(),
        stamp=" · ".join(stamp),
    )


TEMPLATE = """<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8">
<title>FKSM 1차 기능 설계 검토</title>
<meta name="claude:search" content="Salesforce 구축 1차 범위 8개 요구사항의 기능 설계서를 한 페이지로 묶은 기술 검토 문서. 첫 화면에 결론과 요구사항별 공유 구성요소 지도가 있고, 요구사항마다 화면-Apex-DB-연동 lane 처리 흐름도, 확인 필요 사항, 데이터 모델·자동화·권한·테스트·배포 대상 표가 이어진다. 설계 리뷰 자료, 기능 명세서 검토본.">
<meta name="viewport" content="width=device-width,initial-scale=1">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans+KR:wght@400;600;700&display=swap" rel="stylesheet">
<style>
/* VOICE work: 설계 리뷰 문서. 결론 먼저, 표는 정확하게
   IDEA 연차 보고서 표지 — 흰 바탕, 검정 글자, 바뀌는 곳만 주황 한 색
   PICTURE 요구사항 × 공유 구성요소 지도(첫 화면), REQ 마다 lane 처리 흐름도
   COLOUR 흰/검정, vermilion #ff4a1c 하나. 밤에는 #120d0b 바탕
   TYPE IBM Plex Sans KR 700 + 400
   LAYOUT 제목·결론·수치 위, 지도 전폭 / REQ 바로가기 줄 / REQ 별 섹션. 600px 아래 한 열 */
:root{{color-scheme:light dark;--bg:light-dark(#ffffff,#120d0b);--ink:light-dark(#141210,#f3ede8);--mute:light-dark(#5d5853,#b3aaa2);--line:light-dark(#d9d4cf,#3a312c);--acc:#ff4a1c;--tint:light-dark(#ffe5dc,#3b1a10);--lane:light-dark(#f6f4f2,#1b1512);--card:light-dark(#fbfaf9,#1a1411)}}
:root[data-theme=light]{{color-scheme:light}}:root[data-theme=dark]{{color-scheme:dark}}
*{{box-sizing:border-box;min-width:0}}
html{{scroll-padding-top:72px}}
body{{margin:0;background:var(--bg);color:var(--ink);font:16px/1.6 "IBM Plex Sans KR","Apple SD Gothic Neo","Malgun Gothic",sans-serif;overflow-x:clip}}
.band{{padding-block:clamp(28px,4vw,56px);padding-left:max(5vw,16px);padding-right:max(5vw,16px)}}
.wrap{{max-width:1240px;margin:0 auto}}
h1{{font-size:clamp(32px,5vw,50px);line-height:1.08;letter-spacing:-.02em;margin:0 0 14px;text-wrap:balance}}
h2{{font-size:clamp(26px,3.4vw,36px);line-height:1.12;letter-spacing:-.02em;margin:4px 0 10px;text-wrap:balance}}
h3{{font-size:21px;margin:34px 0 10px;padding-top:14px;border-top:2px solid var(--ink)}}
h4{{font-size:17px;margin:24px 0 8px}}
h5{{font-size:16px;margin:18px 0 6px}}
p,li{{max-width:78ch}}
code{{font:14px/1.4 ui-monospace,Consolas,monospace;background:var(--lane);padding:1px 4px;border-radius:3px;overflow-wrap:anywhere}}
pre{{overflow-x:auto;background:var(--lane);padding:12px 14px;border-radius:6px}}pre code{{background:none;padding:0}}
.ref{{border-bottom:1px dotted var(--mute)}}
.scroll{{overflow-x:auto}}
table{{border-collapse:collapse;width:100%;font-size:14.5px;margin:10px 0 18px}}
th,td{{text-align:left;vertical-align:top;padding:7px 10px;border-bottom:1px solid var(--line)}}
thead th{{border-bottom:2px solid var(--ink);font-weight:700;white-space:nowrap}}
blockquote{{margin:12px 0;padding:8px 14px;border-left:3px solid var(--line);color:var(--mute)}}
.lead{{font-size:18px;max-width:72ch;margin:0 0 22px}}
.lead b{{background:var(--tint);padding:0 3px}}
.figs{{display:grid;grid-template-columns:repeat(auto-fit,minmax(10em,1fr));gap:4px 24px;margin:0 0 26px;padding:14px 0;border-block:2px solid var(--ink)}}
.figs div{{font-size:14px;color:var(--mute)}}.figs b{{display:block;font-size:clamp(30px,4vw,42px);line-height:1.1;color:var(--ink)}}.figs .a b{{color:var(--acc)}}
.map td.on{{color:var(--acc);font-size:20px;text-align:center;background:var(--tint)}}.map td.off{{color:var(--line);text-align:center}}
.map td.num{{text-align:right;font-variant-numeric:tabular-nums;font-weight:700}}.map th[scope=row] a{{color:inherit;white-space:nowrap}}
.map thead th{{white-space:normal;font-size:13px}}
.note{{font-size:14px;color:var(--mute)}}
nav.jump{{position:relative;z-index:5;background:var(--bg);border-bottom:1px solid var(--line);display:flex;gap:6px;overflow-x:auto;padding:10px max(5vw,16px)}}
nav.jump a{{flex:none;color:var(--ink);text-decoration:none;font-size:14px;padding:8px 12px;border:1px solid var(--line);border-radius:4px;min-height:40px;display:flex;align-items:center;gap:6px}}
nav.jump a:hover,nav.jump a:focus-visible{{border-color:var(--acc);outline:none}}
@media(min-width:900px){{nav.jump{{position:sticky;top:0}}}}
.req{{border-top:6px solid var(--ink)}}
.rid{{font-weight:700;color:var(--acc);margin:0}}.rid span{{color:var(--mute);font-weight:400;font-size:14px;overflow-wrap:anywhere}}
.chips{{display:flex;flex-wrap:wrap;gap:6px 18px;font-size:14px;margin:0 0 8px}}.chips i{{font-style:normal;color:var(--mute)}}
.flow{{margin:24px 0;padding:0}}
.flow svg{{display:block;width:100%;height:auto;color:var(--ink)}}
.flow figcaption{{font-size:14.5px;margin-top:8px;max-width:90ch}}.key{{color:var(--mute)}}
.lane0{{fill:var(--lane)}}.lane1{{fill:var(--card)}}
.lh{{font-size:12.5px;font-weight:700;fill:var(--mute)}}
.nd{{fill:var(--bg);stroke:var(--ink);stroke-width:1.2}}.nd.hi{{fill:var(--tint);stroke:var(--acc);stroke-width:2}}
.nl{{font-size:13px;font-weight:700;fill:var(--ink)}}.ns{{font-size:11.5px;fill:var(--mute)}}
.ed{{fill:none;stroke:currentColor;stroke-width:1.3}}
.el{{font-size:11.5px;fill:var(--ink);paint-order:stroke;stroke:var(--bg);stroke-width:4px}}
aside.ask{{background:var(--tint);border-left:6px solid var(--acc);padding:4px 18px 12px;margin:20px 0 8px}}
aside.ask h3{{border:0;padding-top:6px;margin-top:10px}}
aside.ask td,aside.ask th{{border-color:color-mix(in srgb,var(--acc) 30%,transparent)}}
footer{{border-top:1px solid var(--line);font-size:13.5px;color:var(--mute)}}
@media(max-width:600px){{table{{font-size:13px}}th,td{{padding:6px 4px}}.stack thead{{display:none}}.stack tr{{display:grid;padding-block:10px;border-bottom:1px solid var(--line)}}.stack td{{display:grid;grid-template-columns:7em minmax(0,1fr);gap:8px;border:0;padding:2px 0}}.stack td::before{{content:attr(data-l);color:var(--mute)}}.stack td:empty{{display:none}}.map td.on,.map td.off{{text-align:left}}}}
</style></head><body>
<header class="band"><div class="wrap">
<h1>FKSM 1차 기능 설계 검토</h1>
<p class="lead">1차 범위 8건의 기능 설계를 마쳤습니다. 개발 전에 <b>기준 설계 변경 요청 {reqs_total}행</b>을 PL 이 반영해야 하고, 견적제품관리 화면(<code>createQuoteLineItemV2</code>)을 <b>{lwc_n}건이 함께 고치므로</b> 머지 순서를 정해야 합니다. REQ-SAL-004 의 금액 재계산 정리(<code>recalcRow()</code>)를 먼저 머지하는 것을 권합니다.</p>
<div class="figs"><div><b>8</b>기능 설계서</div><div class="a"><b>{reqs_total}</b>기준 설계 변경 요청 행 (4건)</div><div class="a"><b>{lwc_n}</b>견적제품관리 LWC 를 고치는 REQ</div><div><b>2</b>Ctr_CreateQuote 를 고치는 REQ</div></div>
<h3 style="border:0;margin-top:0;padding:0">공유 구성요소 지도 — 같은 파일을 고치는 REQ 는 순서대로 머지</h3>
<div class="scroll"><table class="map stack"><thead><tr><th>REQ</th><th>견적제품관리 LWC</th><th>Ctr_CreateQuote</th><th>Ctr_GetListPrice</th><th>ERP 연동</th><th>그 밖의 변경</th><th>기준 변경 요청</th></tr></thead><tbody>{matrix}</tbody></table></div>
<p class="note">설계서 원장은 각 REQ 브랜치의 md 파일입니다. 이 페이지는 md 에서 만든 읽기용 검토본이고, 흐름도는 검토용으로 새로 그린 것입니다. 생성 {today}.</p>
<p class="note">상태 표기가 서로 다릅니다: 요구사항 목록은 8건 모두 <code>설계완료</code> 인데 각 설계서 머리표는 <code>작성중</code> 으로 남아 있습니다. PL 확인(G3) 때 함께 맞춥니다.</p>
</div></header>
<nav class="jump" aria-label="요구사항 바로가기">{nav}</nav>
{sections}
<footer class="band"><div class="wrap">원본: {stamp}. <code>scripts/design/build_review_html.py</code> 로 생성.</div></footer>
<script>{{new MutationObserver(()=>{{for(const c of document.querySelectorAll('.stack td:not([data-l])')){{let i=0,p=c;while(p=p.previousElementSibling)i+=p.colSpan||1;c.dataset.l=c.closest('table').rows[0].cells[i]?.textContent||''}}}}).observe(document,{{childList:true,subtree:true}});for(const c of document.querySelectorAll('.stack td:not([data-l])')){{let i=0,p=c;while(p=p.previousElementSibling)i+=p.colSpan||1;c.dataset.l=c.closest('table').rows[0].cells[i]?.textContent||''}}}}</script>
</body></html>
"""


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=".")
    ap.add_argument("--out", default="docs/design/deliverables/FKSM_기능설계_검토_1차.html")
    a = ap.parse_args()
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(build(Path(a.repo)), encoding="utf-8")
    print(out, out.stat().st_size, "bytes")
