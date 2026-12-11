"""user-training 캡쳐 스크립트를 설치된 Google Chrome 으로 실행한다.

플러그인 스크립트(.claude/skills/clvs-salesforce/skills/user-training/scripts/capture_shots.py)는
Playwright 내장 Chromium 을 띄운다. 이 래퍼는 브라우저만 설치된 Chrome(channel="chrome")으로 바꾸고,
나머지(대상 Org 검사, 저장·삭제 클릭 거부, 세션 저장 위치)는 원래 스크립트 그대로 쓴다.

사용법 (인자는 capture_shots.py 와 같다):
  python scripts/training/capture_chrome.py --login 현재계정
  python scripts/training/capture_chrome.py docs/training/sales/outline.yaml [--only 02-01]

- Chrome 의 새 임시 프로필로 열린다 (평소 Chrome 프로필·저장된 비밀번호·패스키는 쓰지 않는다).
- 플러그인이 갱신되면 이 래퍼 대신 플러그인 옵션을 쓴다 (개선 요청: docs/harness-pilot/log/2026-12-10-HS.md).
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / ".claude" / "skills" / "clvs-salesforce" / "skills" / "user-training" / "scripts"))

from playwright.sync_api._generated import BrowserType  # noqa: E402

_launch = BrowserType.launch


def _launch_chrome(self, *args, **kwargs):
    kwargs.setdefault("channel", "chrome")
    return _launch(self, *args, **kwargs)


BrowserType.launch = _launch_chrome

import capture_shots  # noqa: E402

if __name__ == "__main__":
    sys.exit(capture_shots.main())
