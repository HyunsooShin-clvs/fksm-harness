#!/usr/bin/env python3
"""CLVS 사용자 교육자료 화면 캡쳐 (Playwright, Sandbox 전용).

  # 1) 역할별 교육용 사용자로 한 번 로그인 (개발자가 직접 실행 — 브라우저 창에서 ID·비밀번호·MFA 입력)
  python capture_shots.py --login 영업사원

  # 2) outline.yaml 의 capture 블록대로 캡쳐
  python capture_shots.py docs/training/sales/outline.yaml [--only 02-01,02-03] [--role 영업사원] [--headed]

설정: .claude/clvs.json 의 training 항목
  { "training": { "org": "acme-uat", "baseUrl": "https://acme--uat.sandbox.lightning.force.com",
                  "viewport": [1600, 900] } }

안전 장치
- org 가 orgs.nonProduction 에 있어야 하고 orgs.production 에 있으면 중단한다 (alias 는 대소문자를 가리지 않는다 — guard hook 과 같은 기준, 0.15.0).
- baseUrl 은 Sandbox·Scratch·Developer Edition 도메인(*.sandbox.* / *.scratch.* / *.develop.*)만 허용하고,
  orgs.productionDomains 에 있는 도메인이면 중단한다 (0.15.0).
- 로그인 세션은 reports/training-auth/<역할>.json 에만 저장한다 (reports/ 는 커밋하지 않는다).
  이 스크립트는 비밀번호·토큰을 읽거나 출력하지 않는다.
- 데이터를 바꾸는 동작(저장 버튼 클릭 등)은 하지 않도록 outline 을 작성한다. 저장·삭제 계열 이름의 버튼 클릭은 거부한다.
  키 입력은 Ctrl/Cmd+S·Ctrl/Cmd+Enter 를 거부하고, Enter 는 모달 창이 열려 있거나 레코드 생성·편집 화면이면 거부한다
  (폼 제출로 레코드가 저장될 수 있다, 0.15.0).
의존성: pip install playwright pyyaml && python -m playwright install chromium
"""
import argparse
import json
import re
import sys
import time
from pathlib import Path
from urllib.parse import urlparse

try:
    import yaml
    from playwright.sync_api import TimeoutError as PwTimeout
    from playwright.sync_api import sync_playwright
except ImportError as e:  # pragma: no cover
    sys.exit(f"[user-training] 필요한 패키지가 없습니다: {e.name}\n"
             "  pip install playwright pyyaml && python -m playwright install chromium")

ALLOWED_HOST = re.compile(r"\.(sandbox|scratch|develop)\.(lightning\.force|my\.salesforce|my\.site)\.com$", re.I)
BLOCKED_CLICK = re.compile(r"^(저장|저장 및 새로 만들기|삭제|제출|승인|거부|보내기|발송|전송|save|save & new|delete|submit|approve|reject|send)$", re.I)
BLOCKED_PRESS = re.compile(r"^(control|ctrl|meta|cmd|command|controlormeta)\+(s|enter)$", re.I)
ENTER_KEYS = {"enter", "numpadenter"}
EDIT_URL = re.compile(r"/lightning/(o/[^/]+/new|r/[^/]+/[^/]+/(edit|clone))\b", re.I)
MODAL = "section[role='dialog'], .slds-modal.slds-fade-in-open, .modal-container"
AUTH_DIR = Path("reports") / "training-auth"


def find_project_root(start: Path) -> Path:
    for p in [start, *start.parents]:
        if (p / "sfdx-project.json").exists() or (p / ".claude" / "clvs.json").exists():
            return p
    return Path.cwd()


def _host(value: str) -> str:
    v = str(value or "").strip().lower()
    if "://" not in v:
        v = "https://" + v
    return (urlparse(v).hostname or "").lower()


def check_training_target(cfg: dict) -> dict:
    """clvs.json 내용으로 캡쳐 대상(training.org·baseUrl)을 검사한다. 문제가 있으면 SystemExit."""
    t = cfg.get("training") or {}
    org, base = t.get("org"), (t.get("baseUrl") or "").rstrip("/")
    orgs = cfg.get("orgs") or {}
    if not org or not base:
        sys.exit("[user-training] .claude/clvs.json 의 training.org / training.baseUrl 을 채우세요.")
    key = str(org).lower()
    production = {str(a).lower() for a in (orgs.get("production") or [])}
    non_production = {str(a).lower() for a in (orgs.get("nonProduction") or [])}
    if key in production:
        sys.exit(f"[user-training] '{org}' 는 운영 Org로 분류되어 있습니다. 교육자료 캡쳐는 Sandbox에서만 합니다.")
    if key not in non_production:
        sys.exit(f"[user-training] '{org}' 가 orgs.nonProduction 에 없습니다. 비운영 Org로 등록한 뒤 실행하세요.")
    parsed = urlparse(base)
    host = (parsed.hostname or "").lower()
    if parsed.scheme != "https" or not ALLOWED_HOST.search(host):
        sys.exit(f"[user-training] baseUrl '{base}' 는 Sandbox 도메인이 아닙니다 "
                 "(<mydomain>--<sandbox>.sandbox.lightning.force.com 형식만 허용).")
    prod_hosts = {_host(d) for d in (orgs.get("productionDomains") or []) if d}
    if host in prod_hosts:
        sys.exit(f"[user-training] baseUrl '{base}' 가 orgs.productionDomains 에 있는 운영 도메인입니다.")
    vp = t.get("viewport") or [1600, 900]
    return {"org": org, "baseUrl": base, "viewport": {"width": int(vp[0]), "height": int(vp[1])}}


def load_config(root: Path, clvs_path=None):
    path = Path(clvs_path) if clvs_path else root / ".claude" / "clvs.json"
    if not path.exists():
        sys.exit(f"[user-training] {path} 가 없습니다. training 설정을 먼저 넣으세요.")
    cfg = json.loads(path.read_text(encoding="utf-8"))
    return check_training_target(cfg)


def auth_file(root: Path, role: str) -> Path:
    safe = re.sub(r"[^\w가-힣-]", "_", role)
    return root / AUTH_DIR / f"{safe}.json"


# ---------------------------------------------------------------- login
def do_login(root, cfg, role, timeout_min=5):
    out = auth_file(root, role)
    out.parent.mkdir(parents=True, exist_ok=True)
    print(f"[user-training] 브라우저가 열리면 '{role}' 교육용 사용자로 로그인하세요 (MFA 포함).")
    print(f"  대상: {cfg['baseUrl']} — Lightning 홈 화면이 뜨면 자동으로 저장하고 닫습니다. 제한 {timeout_min}분.")
    with sync_playwright() as pw:
        browser = pw.chromium.launch(headless=False)
        ctx = browser.new_context(viewport=cfg["viewport"], locale="ko-KR")
        page = ctx.new_page()
        page.goto(cfg["baseUrl"] + "/lightning/page/home")
        deadline = time.time() + timeout_min * 60
        while time.time() < deadline:
            host = urlparse(page.url).hostname or ""
            if "/lightning/" in page.url and ALLOWED_HOST.search(host):
                page.wait_for_timeout(3000)
                ctx.storage_state(path=str(out))
                browser.close()
                print(f"[user-training] 로그인 세션 저장: {out.relative_to(root)} (커밋 금지 — reports/ 아래)")
                return 0
            page.wait_for_timeout(1000)
        browser.close()
    print("[user-training] 시간 안에 로그인이 끝나지 않았습니다. 다시 실행하세요.")
    return 1


# ---------------------------------------------------------------- capture
def locate(page, target):
    if isinstance(target, str):
        return page.get_by_text(target, exact=True).first
    if "selector" in target:
        return page.locator(target["selector"]).first
    if "role" in target:
        return page.get_by_role(target["role"], name=target.get("name"), exact=target.get("exact", True)).first
    if "label" in target:
        return page.get_by_label(target["label"], exact=target.get("exact", True)).first
    if "text" in target:
        return page.get_by_text(target["text"], exact=target.get("exact", True)).first
    raise ValueError(f"알 수 없는 대상 형식: {target}")


def target_name(target):
    if isinstance(target, str):
        return target
    return str(target.get("name") or target.get("text") or target.get("label") or "")


def settle(page, extra_ms=1500):
    try:
        page.wait_for_load_state("networkidle", timeout=20000)
    except PwTimeout:
        pass
    try:
        page.locator(".slds-spinner_container, lightning-spinner").first.wait_for(state="hidden", timeout=15000)
    except PwTimeout:
        pass
    page.wait_for_timeout(extra_ms)


def press_refusal(key: str, url: str, modal_open: bool):
    """거부 사유(str) 또는 None. 저장 단축키와, 폼이 열린 상태의 Enter 를 막는다."""
    k = str(key or "").strip()
    if BLOCKED_PRESS.match(k):
        return f"저장·제출 단축키는 누르지 않습니다: {k}"
    if k.lower() in ENTER_KEYS:
        if modal_open:
            return "모달 창이 열린 상태에서 Enter 는 누르지 않습니다 (저장될 수 있다)"
        if EDIT_URL.search(url or ""):
            return "레코드 생성·편집 화면에서 Enter 는 누르지 않습니다 (저장될 수 있다)"
    return None


def _modal_open(page) -> bool:
    try:
        return page.locator(MODAL).first.is_visible()
    except Exception:  # 찾지 못하면 열려 있지 않은 것으로 본다
        return False


def run_steps(page, steps):
    for st in steps or []:
        if "click" in st:
            if BLOCKED_CLICK.match(target_name(st["click"]).strip()):
                raise RuntimeError(f"데이터를 바꾸는 버튼은 클릭하지 않습니다: {target_name(st['click'])}")
            locate(page, st["click"]).click()
            settle(page, st.get("wait", 1200))
        elif "fill" in st:
            f = st["fill"]
            locate(page, {k: v for k, v in f.items() if k != "value"}).fill(str(f["value"]))
        elif "press" in st:
            reason = press_refusal(st["press"], page.url, _modal_open(page))
            if reason:
                raise RuntimeError(reason)
            page.keyboard.press(st["press"])
            page.wait_for_timeout(500)
        elif "hover" in st:
            locate(page, st["hover"]).hover()
            page.wait_for_timeout(500)
        elif "scroll" in st:
            locate(page, st["scroll"]).scroll_into_view_if_needed()
            page.wait_for_timeout(500)
        elif "wait" in st:
            page.wait_for_timeout(int(st["wait"]))
        else:
            raise ValueError(f"알 수 없는 동작: {st}")


def clip_region(page, clip):
    """캡쳐 영역(px)과, 요소 캡쳐면 그 locator 를 돌려준다."""
    vp = page.viewport_size
    if not clip or clip == "page":
        return None, {"x": 0, "y": 0, "width": vp["width"], "height": vp["height"]}
    if clip == "modal":
        loc = page.locator("section[role='dialog'] .slds-modal__container, .modal-container").first
    elif isinstance(clip, dict) and "selector" in clip:
        loc = page.locator(clip["selector"]).first
    else:
        loc = locate(page, clip)
    box = loc.bounding_box()
    if not box:
        raise RuntimeError(f"캡쳐 영역을 찾지 못했습니다: {clip}")
    return loc, box


def capture_one(page, base_url, shot, out_path):
    cap = shot["capture"]
    page.goto(base_url + cap.get("path", "/lightning/page/home"))
    settle(page, cap.get("wait", 2000))
    run_steps(page, cap.get("steps"))
    loc, region = clip_region(page, cap.get("clip"))
    marks = []
    for h in cap.get("highlight") or []:
        b = locate(page, h["target"]).bounding_box()
        if not b:
            print(f"   주의: 강조 대상을 찾지 못함 — {h['target']}")
            continue
        pad = h.get("pad", 4)
        x = (b["x"] - pad - region["x"]) / region["width"]
        y = (b["y"] - pad - region["y"]) / region["height"]
        w = (b["width"] + pad * 2) / region["width"]
        hh = (b["height"] + pad * 2) / region["height"]
        m = {"box": [round(max(0, x), 4), round(max(0, y), 4), round(min(1, w), 4), round(min(1, hh), 4)]}
        if "n" in h:
            m["n"] = h["n"]
        if h.get("label"):
            m["label"] = h["label"]
        marks.append(m)
    masks = [locate(page, m) for m in cap.get("mask") or []]
    out_path.parent.mkdir(parents=True, exist_ok=True)
    if loc is not None:
        loc.screenshot(path=str(out_path), mask=masks)
    else:
        page.screenshot(path=str(out_path), mask=masks)
    side = out_path.with_suffix(".marks.json")
    if marks:
        side.write_text(json.dumps(marks, ensure_ascii=False, indent=2), encoding="utf-8")
    elif side.exists():
        side.unlink()
    return len(marks)


def iter_shots(outline):
    for si, sec in enumerate(outline.get("sections", []), 1):
        for pi, sd in enumerate(sec.get("slides", []), 1):
            sid = sd.get("id") or f"{si:02d}-{pi:02d}"
            for shot in sd.get("shots") or []:
                if isinstance(shot, dict):
                    yield sid, sd, shot


def do_capture(root, cfg, outline_path, only=None, role=None, headed=False):
    base = outline_path.parent
    outline = yaml.safe_load(outline_path.read_text(encoding="utf-8")) or {}
    jobs, manual = {}, []
    for sid, sd, shot in iter_shots(outline):
        if only and sid not in only:
            continue
        if "capture" not in shot or shot.get("manual"):
            manual.append((sid, shot.get("file")))
            continue
        r = shot["capture"].get("role") or (sd.get("roles") or [None])[0]
        if not r:
            print(f"[user-training] {sid} {shot.get('file')}: capture.role 이 없어 건너뜀")
            continue
        if role and r != role:
            continue
        jobs.setdefault(r, []).append((sid, shot))
    ok, failed = 0, []
    with sync_playwright() as pw:
        browser = pw.chromium.launch(headless=not headed)
        for r, items in jobs.items():
            state = auth_file(root, r)
            if not state.exists():
                print(f"[user-training] '{r}' 로그인 세션이 없습니다. 먼저: python capture_shots.py --login {r}")
                failed += [(sid, s.get("file"), "로그인 세션 없음") for sid, s in items]
                continue
            ctx = browser.new_context(storage_state=str(state), viewport=cfg["viewport"], locale="ko-KR")
            page = ctx.new_page()
            for sid, shot in items:
                try:
                    n = capture_one(page, cfg["baseUrl"], shot, base / shot["file"])
                    host = urlparse(page.url).hostname or ""
                    if not ALLOWED_HOST.search(host) or "/login" in page.url or "secur/frontdoor" in page.url:
                        raise RuntimeError("로그인 화면으로 이동했습니다 — 세션 만료. --login 을 다시 실행하세요")
                    ok += 1
                    print(f"  OK {sid} {shot['file']}" + (f" (강조 {n})" if n else ""))
                except Exception as e:  # 한 장 실패가 전체를 막지 않게
                    failed.append((sid, shot.get("file"), str(e).splitlines()[0][:200]))
                    print(f"  실패 {sid} {shot.get('file')}: {failed[-1][2]}")
            ctx.close()
        browser.close()
    print(f"[user-training] 캡쳐 {ok}건, 실패 {len(failed)}건, 수동 캡쳐 대상 {len(manual)}건")
    for sid, f in manual:
        print(f"  수동 {sid} {f}")
    if ok:
        print("[user-training] shots/ 는 커밋하기 전에 화면에 실제 고객·개인정보가 없는지 PL이 확인한다 (docs/training/README.md).")
    return 1 if failed else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description="CLVS 교육자료 화면 캡쳐 (Sandbox 전용)")
    ap.add_argument("outline", nargs="?")
    ap.add_argument("--login", metavar="역할")
    ap.add_argument("--only", help="슬라이드 id 목록 (쉼표)")
    ap.add_argument("--role")
    ap.add_argument("--headed", action="store_true", help="브라우저 창을 띄워 진행 상황을 본다")
    ap.add_argument("--clvs", help=".claude/clvs.json 경로 (기본: 프로젝트 루트)")
    args = ap.parse_args(argv)

    start = Path(args.outline).resolve().parent if args.outline else Path.cwd()
    root = find_project_root(start)
    cfg = load_config(root, args.clvs)
    if args.login:
        return do_login(root, cfg, args.login)
    if not args.outline:
        ap.error("outline.yaml 경로 또는 --login 이 필요합니다")
    only = set(x.strip() for x in args.only.split(",")) if args.only else None
    return do_capture(root, cfg, Path(args.outline).resolve(), only, args.role, args.headed)


if __name__ == "__main__":
    sys.exit(main())
