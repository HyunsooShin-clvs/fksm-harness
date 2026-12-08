#!/usr/bin/env python3
"""CLVS 사용자 교육자료 PPT 빌더.

docs/training/<deck>/outline.yaml 을 읽어 회사 템플릿(templates/training-template.pptx)으로
표지 → 목차 → (섹션 속지 → 본문 슬라이드)… → Thank you 순서의 .pptx 를 만든다.

  python build_deck.py docs/training/sales/outline.yaml [--out 파일.pptx] [--role 영업사원] [--strict]

- 캡쳐 이미지가 없으면 그 자리에 "캡쳐 필요" 자리표시를 넣고 끝에 목록을 출력한다 (--strict 면 실패 처리).
- 강조 박스·번호 마커는 이미지에 그리지 않고 PowerPoint 도형으로 올린다 (PPT에서 바로 고칠 수 있다).
- 의존성: python-pptx, PyYAML, Pillow
"""
import argparse
import copy
import datetime as dt
import io
import json
import re
import sys
from pathlib import Path

try:
    import yaml
    from PIL import Image
    from lxml import etree
    from pptx import Presentation
    from pptx.dml.color import RGBColor
    from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
    from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
    from pptx.oxml.ns import qn
    from pptx.util import Emu, Inches, Pt
except ImportError as e:  # pragma: no cover
    sys.exit(f"[user-training] 필요한 패키지가 없습니다: {e.name}\n"
             "  pip install python-pptx pyyaml pillow")

SKILL_DIR = Path(__file__).resolve().parent.parent
TEMPLATE = SKILL_DIR / "templates" / "training-template.pptx"
CLOVIS_LOGO = SKILL_DIR / "templates" / "clovis-logo.png"

L_CONTENTS, L_SECTION, L_THANKS, L_BODY = "CLVS_목차", "CLVS_속지", "CLVS_ThankYou", "CLVS_본문"

# 본문 슬라이드 영역 (inch) — 회사 교육자료 양식 기준
SHOT_AREA = (0.13, 0.94, 8.45, 6.07)      # 왼쪽 화면 캡쳐 영역 x, y, w, h
PANEL = (8.74, 0.94, 4.31, 6.07)          # 오른쪽 설명 상자
FULL = (0.22, 0.94, 12.83, 6.07)          # 캡쳐 없는 슬라이드 상자

RED = RGBColor(0xFF, 0x00, 0x00)
BLACK = RGBColor(0x00, 0x00, 0x00)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
GRAY = RGBColor(0x80, 0x80, 0x80)
LIGHT = RGBColor(0xF2, 0xF2, 0xF2)
BLUE = RGBColor(0x2F, 0xA8, 0xE1)
BLUE_DARK = RGBColor(0x1C, 0x8D, 0xCF)
BLUE_TINT = RGBColor(0xE8, 0xF5, 0xFC)

DEFAULT_TAGLINE = "성공적인 비즈니스를 위한 클라우드 솔루션 전문기업"


# ---------------------------------------------------------------- helpers
def layout(prs, name):
    for lo in prs.slide_layouts:
        if lo.name == name:
            return lo
    sys.exit(f"[user-training] 템플릿에 레이아웃 '{name}' 이 없습니다: {TEMPLATE}")


def placeholder(slide, idx):
    for ph in slide.placeholders:
        if ph.placeholder_format.idx == idx:
            return ph
    return None


def next_shape_id(slide):
    ids = [int(x) for x in slide.shapes._spTree.xpath(".//p:cNvPr/@id")]
    return max(ids + [1]) + 1


def add_slide_number(slide):
    """레이아웃의 슬라이드 번호 개체 틀을 슬라이드로 복사한다 (복사해야 번호가 표시된다)."""
    for sp in slide.slide_layout.placeholders:
        if sp.placeholder_format.type is not None and sp.placeholder_format.type == 13:  # SLIDE_NUMBER
            el = copy.deepcopy(sp._element)
            el.xpath("./p:nvSpPr/p:cNvPr")[0].set("id", str(next_shape_id(slide)))
            slide.shapes._spTree.append(el)
            return


def set_lines(text_frame, lines, size=None, bold=None, color=None, align=None, no_bullet=False):
    """text_frame 의 기존 문단 서식을 유지하면서 줄 단위로 텍스트를 넣는다."""
    paras = text_frame.paragraphs
    first = paras[0]
    for p in paras[1:]:
        p._p.getparent().remove(p._p)
    for r in list(first.runs):
        r._r.getparent().remove(r._r)
    for i, line in enumerate(lines):
        p = first if i == 0 else text_frame.add_paragraph()
        if i > 0:
            ppr = first._p.find(qn("a:pPr"))
            if ppr is not None:
                p._p.insert(0, copy.deepcopy(ppr))
        if align is not None:
            p.alignment = align
        if no_bullet:  # 속지 레이아웃 본문은 글머리표가 기본값이라 끈다 (양식 원본과 같게)
            ppr = p._p.get_or_add_pPr()
            ppr.set("marL", "0")
            ppr.set("indent", "0")
            if ppr.find(qn("a:buNone")) is None:
                ppr.insert(0, etree.Element(qn("a:buNone")))
        add_runs(p, line, size=size, bold=bold, color=color)


INLINE = re.compile(r"(\*\*.+?\*\*)")


def add_runs(paragraph, text, size=None, bold=None, color=None):
    """'**굵게**' 표기를 굵은 글씨로 바꿔 run 으로 넣는다."""
    for part in INLINE.split(str(text)):
        if not part:
            continue
        is_bold = part.startswith("**") and part.endswith("**")
        run = paragraph.add_run()
        run.text = part[2:-2] if is_bold else part
        f = run.font
        if size:
            f.size = Pt(size)
        if bold or is_bold:
            f.bold = True
        elif bold is False:
            f.bold = False
        if color is not None:
            f.color.rgb = color


def textbox(slide, x, y, w, h, name, wrap=True, margin=None, anchor=MSO_ANCHOR.TOP):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tb.name = name
    tf = tb.text_frame
    tf.word_wrap = wrap
    tf.vertical_anchor = anchor
    if margin is not None:
        tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = Inches(margin)
    return tb


def no_autofit(tf):
    body = tf._txBody.find(qn("a:bodyPr"))
    for tag in ("a:spAutoFit", "a:normAutofit", "a:noAutofit"):
        for el in body.findall(qn(tag)):
            body.remove(el)
    etree.SubElement(body, qn("a:normAutofit"))  # PowerPoint 가 넘치면 글자를 줄인다


def para_format(p, indent_in=0.0, hanging_in=0.0, space_before=0, space_after=0, line=1.0):
    ppr = p._p.get_or_add_pPr()
    ppr.set("marL", str(int(Inches(indent_in))))
    ppr.set("indent", str(-int(Inches(hanging_in))))
    for tag in ("a:lnSpc", "a:spcBef", "a:spcAft", "a:buNone"):
        for el in ppr.findall(qn(tag)):
            ppr.remove(el)
    ln = etree.SubElement(ppr, qn("a:lnSpc"))
    etree.SubElement(ln, qn("a:spcPct"), val=str(int(line * 100000)))
    sb = etree.SubElement(ppr, qn("a:spcBef"))
    etree.SubElement(sb, qn("a:spcPts"), val=str(int(space_before * 100)))
    sa = etree.SubElement(ppr, qn("a:spcAft"))
    etree.SubElement(sa, qn("a:spcPts"), val=str(int(space_after * 100)))
    etree.SubElement(ppr, qn("a:buNone"))


def outline_rect(slide, x, y, w, h, name, color=BLACK, width_pt=1.0, fill=None, dash=False):
    shp = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    shp.name = name
    shp.shadow.inherit = False
    if fill is None:
        shp.fill.background()
    else:
        shp.fill.solid()
        shp.fill.fore_color.rgb = fill
    shp.line.color.rgb = color
    shp.line.width = Pt(width_pt)
    if dash:
        ln = shp.line._get_or_add_ln()
        etree.SubElement(ln, qn("a:prstDash"), val="dash")
    return shp


def number_marker(slide, cx, cy, n):
    d = 0.28
    shp = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(cx - d / 2), Inches(cy - d / 2), Inches(d), Inches(d))
    shp.name = f"Marker {n}"
    shp.fill.solid()
    shp.fill.fore_color.rgb = RED
    shp.line.fill.background()
    tf = shp.text_frame
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    add_runs(p, str(n), size=12, bold=True, color=WHITE)
    return shp


def fmt_date(v):
    if isinstance(v, (dt.date, dt.datetime)):
        return v.strftime("%Y.%m.%d")
    return str(v) if v else dt.date.today().strftime("%Y.%m.%d")


# ---------------------------------------------------------------- client logo
def apply_client_logo(prs, logo_path, warnings):
    """레이아웃의 고객사 로고 자리(ClientLogo)를 고객사 로고로 바꾸거나, 없으면 지운다."""
    targets = []
    for lo in prs.slide_layouts:
        for sh in list(lo.shapes):
            if sh.shape_type == 13 and sh.name == "ClientLogo":
                targets.append((lo, sh))
    if not logo_path:
        for _, sh in targets:
            sh._element.getparent().remove(sh._element)
        warnings.append("deck.logo 가 없어 고객사 로고 자리를 비웠습니다.")
        return
    img = Image.open(logo_path)
    img.load()
    buf = io.BytesIO()
    img.convert("RGBA").save(buf, format="PNG")
    blob = buf.getvalue()
    iw, ih = img.size
    done = set()
    for lo, sh in targets:
        part = lo.part.related_part(sh._element.blipFill.blip.rEmbed)
        if id(part) not in done:
            part._blob = blob
            done.add(id(part))
        # 원래 자리(오른쪽 위 상자) 안에 비율을 지켜 오른쪽 정렬로 맞춘다
        bx, by, bw, bh = sh.left, sh.top, sh.width, sh.height
        scale = min(bw / iw, bh / ih)
        w, h = int(iw * scale), int(ih * scale)
        sh.left, sh.top, sh.width, sh.height = bx + bw - w, by + (bh - h) // 2, w, h


# ---------------------------------------------------------------- slides
def build_cover(prs, deck):
    s = prs.slides.add_slide(layout(prs, L_SECTION))
    ph = placeholder(s, 10)
    ph.left, ph.top, ph.width, ph.height = Inches(0.67), Inches(2.6), Inches(4.82), Inches(1.32)
    lines = [deck.get("client", ""), deck.get("project", "")]
    set_lines(ph.text_frame, [x for x in lines if x], bold=True, no_bullet=True)
    tf = ph.text_frame._txBody.find(qn("a:bodyPr"))
    tf.set("anchor", "b")

    tb = textbox(s, 1.39, 4.01, 4.0, 0.42, "DeckTitle")
    p = tb.text_frame.paragraphs[0]
    p.alignment = PP_ALIGN.RIGHT
    add_runs(p, deck.get("title", "사용자 교육자료"), size=20, color=BLUE)

    meta = " | ".join(x for x in [deck.get("version"), fmt_date(deck.get("date"))] if x)
    tb = textbox(s, 1.39, 4.43, 4.0, 0.3, "DeckMeta")
    p = tb.text_frame.paragraphs[0]
    p.alignment = PP_ALIGN.RIGHT
    add_runs(p, meta, size=11, color=GRAY)

    s.shapes.add_picture(str(CLOVIS_LOGO), Inches(0.32), Inches(0.2), Inches(2.16), Inches(0.43)).name = "ClovisLogo"
    tb = textbox(s, 0.19, 7.05, 6.0, 0.3, "Tagline", margin=0)
    add_runs(tb.text_frame.paragraphs[0], deck.get("tagline", DEFAULT_TAGLINE), size=12, color=BLUE_DARK)
    return s


def build_contents(prs, sections):
    s = prs.slides.add_slide(layout(prs, L_CONTENTS))
    ph = placeholder(s, 10)
    set_lines(ph.text_frame, [f"{sec['no']}│{sec['title']}" for sec in sections])
    return s


def build_section(prs, sec):
    s = prs.slides.add_slide(layout(prs, L_SECTION))
    set_lines(placeholder(s, 10).text_frame, [f"{sec['no']}│{sec['title']}"], no_bullet=True)
    return s


def body_slide(prs, title, notes, reqs):
    s = prs.slides.add_slide(layout(prs, L_BODY))
    ph = placeholder(s, 16)
    if ph is not None:
        set_lines(ph.text_frame, [title])
    add_slide_number(s)
    note_lines = []
    if notes:
        note_lines.append(str(notes).strip())
    if reqs:
        note_lines.append("근거 요구사항: " + ", ".join(reqs))
    if note_lines:
        s.notes_slide.notes_text_frame.text = "\n\n".join(note_lines)
    return s


def write_items(tf, heading, items, note, size=11):
    """설명 상자 본문: 제목, 번호 단계(1) 2) …), 하위 글머리표, 빨간 주석."""
    tf.word_wrap = True
    paras = []
    p = tf.paragraphs[0]
    if heading:
        add_runs(p, heading, size=14, bold=True)
        para_format(p, space_after=6)
        paras.append(p)
    n = 0
    for item in items or []:
        if isinstance(item, str):
            item = {"text": item}
        text, subs, numbered = item.get("text", ""), item.get("sub", []), item.get("numbered", True)
        p = tf.add_paragraph() if paras else tf.paragraphs[0]
        if numbered:
            n += 1
            add_runs(p, f"{n}) ", size=size)
            para_format(p, indent_in=0.25, hanging_in=0.25, space_before=6, line=1.1)
        else:
            para_format(p, space_before=6, line=1.1)
        add_runs(p, text, size=size)
        paras.append(p)
        for sub in subs:
            q = tf.add_paragraph()
            add_runs(q, "• " + str(sub), size=size - 1)
            para_format(q, indent_in=0.45, hanging_in=0.15, space_before=2, line=1.1)
            paras.append(q)
    if note:
        q = tf.add_paragraph()
        add_runs(q, str(note), size=size - 1, color=RED)
        para_format(q, space_before=10, line=1.1)
    no_autofit(tf)


def shot_path(base, f):
    return (base / f) if f else None


def place_shots(slide, base, shots, area, missing):
    """화면 캡쳐를 영역에 배치하고 각 이미지의 실제 위치(inch)를 돌려준다."""
    ax, ay, aw, ah = area
    placed = []
    for i, shot in enumerate(shots or []):
        if isinstance(shot, str):
            shot = {"file": shot}
        path = shot_path(base, shot.get("file"))
        place = shot.get("place")
        if i == 0 and not place:
            box = (ax, ay, aw, ah)
        else:
            place = place or {"x": 0.45, "y": 0.45, "w": 0.55}
            box = (ax + aw * place["x"], ay + ah * place["y"], aw * place["w"], ah * (1 - place["y"]))
        bx, by, bw, bh = box
        if path and path.exists():
            with Image.open(path) as im:
                iw, ih = im.size
            scale = min(bw / iw, bh / ih)
            w, h = iw * scale, ih * scale
            x = bx + (bw - w) / 2 if i == 0 and not shot.get("place") else bx
            pic = slide.shapes.add_picture(str(path), Inches(x), Inches(by), Inches(w), Inches(h))
            pic.name = f"Shot {i + 1}"
            pic.line.color.rgb = BLACK if i == 0 else GRAY
            pic.line.width = Pt(0.75)
            placed.append((x, by, w, h))
        else:
            h = bh if i == 0 else min(bh, bw * 0.6)
            r = outline_rect(slide, bx, by, bw, h, f"Shot {i + 1} (캡쳐 필요)", color=GRAY, width_pt=1,
                             fill=LIGHT, dash=True)
            tf = r.text_frame
            tf.word_wrap = True
            tf.vertical_anchor = MSO_ANCHOR.MIDDLE
            p = tf.paragraphs[0]
            p.alignment = PP_ALIGN.CENTER
            add_runs(p, "캡쳐 필요", size=16, bold=True, color=GRAY)
            q = tf.add_paragraph()
            q.alignment = PP_ALIGN.CENTER
            add_runs(q, str(shot.get("file", "(파일 미지정)")), size=11, color=GRAY)
            if shot.get("desc"):
                q = tf.add_paragraph()
                q.alignment = PP_ALIGN.CENTER
                add_runs(q, str(shot["desc"]), size=11, color=GRAY)
            missing.append(str(shot.get("file", "(파일 미지정)")))
            placed.append(None)
    return placed


def load_sidecar_marks(base, shots):
    marks = []
    for i, shot in enumerate(shots or []):
        f = shot if isinstance(shot, str) else shot.get("file")
        if not f:
            continue
        side = (base / f).with_suffix(".marks.json")
        if side.exists():
            for m in json.loads(side.read_text(encoding="utf-8")):
                m.setdefault("shot", i)
                marks.append(m)
    return marks


def draw_marks(slide, marks, placed):
    for m in marks or []:
        i = m.get("shot", 0)
        if i >= len(placed) or placed[i] is None:
            continue
        x, y, w, h = placed[i]
        n = m.get("n")
        if "box" in m:
            fx, fy, fw, fh = m["box"]
            rx, ry, rw, rh = x + fx * w, y + fy * h, fw * w, fh * h
            outline_rect(slide, rx, ry, rw, rh, f"Highlight {n or ''}".strip(), color=RED, width_pt=1.5)
            if n is not None:
                number_marker(slide, rx, max(0.95, ry - 0.12), n)
            if m.get("label"):
                tb = textbox(slide, rx + rw - 3.0, max(0.95, ry - 0.32), 3.0, 0.3, "Highlight label", margin=0)
                p = tb.text_frame.paragraphs[0]
                p.alignment = PP_ALIGN.RIGHT
                add_runs(p, m["label"], size=12, bold=True, color=RED)
        elif "at" in m and n is not None:
            fx, fy = m["at"]
            number_marker(slide, x + fx * w, y + fy * h, n)


def build_step(prs, base, sd, missing):
    s = body_slide(prs, sd.get("title", ""), sd.get("notes"), sd.get("req"))
    placed = place_shots(s, base, sd.get("shots"), SHOT_AREA, missing)
    marks = sd.get("marks") or load_sidecar_marks(base, sd.get("shots"))
    draw_marks(s, marks, placed)
    panel = sd.get("panel", {})
    outline_rect(s, *PANEL, "Panel")
    px, py, pw, ph = PANEL
    tb = textbox(s, px + 0.05, py + 0.08, pw - 0.15, ph - 0.2, "Panel text")
    write_items(tb.text_frame, panel.get("heading"), panel.get("steps"), panel.get("note"))
    return s


def build_text(prs, sd):
    s = body_slide(prs, sd.get("title", ""), sd.get("notes"), sd.get("req"))
    outline_rect(s, *FULL, "Box")
    x, y, w, h = FULL
    tb = textbox(s, x + 0.15, y + 0.12, w - 0.3, h - 0.25, "Box text")
    panel = sd.get("panel", {})
    write_items(tb.text_frame, panel.get("heading"), panel.get("steps"), panel.get("note"), size=14)
    return s


def build_overview(prs, base, sd, missing):
    s = body_slide(prs, sd.get("title", ""), sd.get("notes"), sd.get("req"))
    x0, y0, w0, h0 = FULL
    if sd.get("description"):
        tb = textbox(s, x0, y0, w0, 0.5, "Description", margin=0)
        add_runs(tb.text_frame.paragraphs[0], sd["description"], size=13)
        y0, h0 = y0 + 0.6, h0 - 0.6
    if sd.get("image"):
        place_shots(s, base, [{"file": sd["image"]}], (x0, y0, w0, h0), missing)
        return s
    steps = sd.get("flow") or []
    if not steps:
        return s
    per_row = min(5, len(steps))
    rows = (len(steps) + per_row - 1) // per_row
    gap = 0.45
    bw = (w0 - gap * (per_row - 1)) / per_row
    bh = 1.25
    row_h = bh + 0.85
    top = y0 + max(0.1, (h0 - rows * row_h) / 2)
    for i, st in enumerate(steps):
        if isinstance(st, str):
            st = {"name": st}
        r, c = divmod(i, per_row)
        bx, by = x0 + c * (bw + gap), top + r * row_h + 0.35
        if st.get("role"):
            tag = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(bx), Inches(by - 0.36),
                                     Inches(min(bw, 1.6)), Inches(0.28))
            tag.name = f"Role {i + 1}"
            tag.fill.solid(); tag.fill.fore_color.rgb = LIGHT
            tag.line.fill.background()
            tf = tag.text_frame
            tf.margin_top = tf.margin_bottom = 0
            p = tf.paragraphs[0]; p.alignment = PP_ALIGN.CENTER
            add_runs(p, st["role"], size=10, color=GRAY)
        box = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(bx), Inches(by), Inches(bw), Inches(bh))
        box.name = f"Step {i + 1}"
        box.fill.solid(); box.fill.fore_color.rgb = BLUE_TINT
        box.line.color.rgb = BLUE; box.line.width = Pt(1.25)
        tf = box.text_frame
        tf.word_wrap = True
        tf.vertical_anchor = MSO_ANCHOR.MIDDLE
        p = tf.paragraphs[0]; p.alignment = PP_ALIGN.CENTER
        add_runs(p, st.get("name", ""), size=13, bold=True, color=BLACK)
        if st.get("desc"):
            q = tf.add_paragraph(); q.alignment = PP_ALIGN.CENTER
            add_runs(q, st["desc"], size=10, color=GRAY)
        number_marker(s, bx + 0.05, by + 0.05, i + 1)
        if c < per_row - 1 and i < len(steps) - 1:
            line = s.shapes.add_connector(MSO_CONNECTOR.STRAIGHT, Inches(bx + bw + 0.05), Inches(by + bh / 2),
                                          Inches(bx + bw + gap - 0.05), Inches(by + bh / 2))
            line.name = f"Arrow {i + 1}"
            line.line.color.rgb = GRAY
            line.line.width = Pt(1.5)
            ln = line.line._get_or_add_ln()
            etree.SubElement(ln, qn("a:tailEnd"), type="triangle")
    return s


def build_thanks(prs):
    s = prs.slides.add_slide(layout(prs, L_THANKS))
    add_slide_number(s)
    return s


# ---------------------------------------------------------------- main
def wants(sd, role):
    if not role:
        return True
    roles = sd.get("roles") or []
    return not roles or role in roles


def main(argv=None):
    ap = argparse.ArgumentParser(description="CLVS 사용자 교육자료 PPT 빌더")
    ap.add_argument("outline")
    ap.add_argument("--out")
    ap.add_argument("--role", help="이 역할 슬라이드만 (roles 가 비어 있는 슬라이드는 포함)")
    ap.add_argument("--strict", action="store_true", help="캡쳐가 하나라도 없으면 실패")
    ap.add_argument("--template", default=str(TEMPLATE))
    args = ap.parse_args(argv)

    outline_path = Path(args.outline).resolve()
    base = outline_path.parent
    data = yaml.safe_load(outline_path.read_text(encoding="utf-8")) or {}
    deck = data.get("deck", {})
    warnings, missing = [], []

    sections = []
    for i, sec in enumerate(data.get("sections", []), 1):
        slides = [sd for sd in sec.get("slides", []) if wants(sd, args.role)]
        if slides:
            sections.append({"no": f"{i:02d}", "title": sec.get("title", ""), "slides": slides})
    for i, sec in enumerate(sections, 1):  # 역할 필터로 빠진 섹션이 있으면 번호를 다시 매긴다
        sec["no"] = f"{i:02d}"

    prs = Presentation(args.template)
    logo = deck.get("logo")
    logo_path = (base / logo) if logo and not Path(logo).is_absolute() else (Path(logo) if logo else None)
    if logo_path and not logo_path.exists():
        warnings.append(f"고객사 로고 파일이 없습니다: {logo}")
        logo_path = None
    apply_client_logo(prs, logo_path, warnings)

    build_cover(prs, deck)
    build_contents(prs, sections)
    count = 0
    for sec in sections:
        build_section(prs, sec)
        for sd in sec["slides"]:
            kind = sd.get("type", "step")
            if kind == "step":
                build_step(prs, base, sd, missing)
            elif kind == "overview":
                build_overview(prs, base, sd, missing)
            elif kind == "text":
                build_text(prs, sd)
            else:
                warnings.append(f"알 수 없는 type '{kind}' — '{sd.get('title')}' 건너뜀")
                continue
            count += 1
    build_thanks(prs)

    out = args.out or deck.get("output") or f"{deck.get('client', 'client')}_사용자교육자료_{deck.get('version', 'v0.1')}.pptx"
    if args.role and not args.out:
        out = re.sub(r"\.pptx$", f"_{args.role}.pptx", out)
    out_path = Path(out) if Path(out).is_absolute() else base / out
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cp = prs.core_properties
    cp.title = f"{deck.get('client', '')} {deck.get('title', '사용자 교육자료')}".strip()
    cp.author = "CLVS"
    cp.last_modified_by = "CLVS"
    prs.save(out_path)

    print(f"[user-training] 생성: {out_path}")
    print(f"  섹션 {len(sections)}개, 본문 슬라이드 {count}장" + (f" (역할: {args.role})" if args.role else ""))
    for w in warnings:
        print(f"  주의: {w}")
    if missing:
        print(f"  캡쳐 필요 {len(missing)}건:")
        for m in missing:
            print(f"   - {m}")
        if args.strict:
            return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
