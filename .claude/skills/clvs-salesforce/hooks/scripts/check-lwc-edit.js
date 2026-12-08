#!/usr/bin/env node
'use strict';
// PostToolUse(Write|Edit|MultiEdit) — LWC 저장 직후 CLVS LWC 표준(clvs-lwc-standards) 위반을 Claude에게 되돌려준다 (0.11.0, 0.21.0 CSS·SLDS 2)
// ESLint(npm run lint)·Jest·SLDS Linter 의 대체가 아니라 즉시 피드백용 점검이다.
//
// 대상: **/lwc/<component>/*.js · *.html · *.css · *.js-meta.xml (Jest 테스트 __tests__/ · *.test.js 와 CLVS Core c/ldsUtils 는 제외)
//
// [수정 필요] decision=block
//  - JS 문자열의 하드코딩 Record Id, Salesforce Org URL
//  - eval() · new Function()
// [확인 권장] hookSpecificOutput.additionalContext
//  - console.log/debug/info/trace (커밋 전 제거)
//  - 화면 문구 한글 하드코딩 (JS 문자열, HTML 텍스트·속성) → Custom Label (@salesforce/label/c.*)
//  - Apex 를 imperative 로 호출하는데 catch 가 없음
//  - 오류 메시지를 직접 꺼냄(error.body.message) · ShowToastEvent 직접 사용 → c/ldsUtils 의 reduceErrors / showErrorToast / showSuccessToast
//  - innerHTML · outerHTML · insertAdjacentHTML, lwc:dom="manual" (XSS·직접 DOM 조작)
//  - HTML 기본 입력 요소(<button>·<input>·<select>·<textarea>) → Lightning Base Components
//  - 접근성: lightning-input 류의 label 없음, lightning-icon·button-icon 의 alternative-text 없음
//  - js-meta.xml 에서 Experience Cloud 대상(lightningCommunity__*)으로 노출 → Guest 접근·Apex 권한 확인
//  - 0.21.0 SLDS 2 (표준 화면과 같은 모양·Org 테마·Dark mode 를 따르게 한다)
//    - CSS 고정 색상 (#hex·rgb()·hsl()·색 이름) → --slds-g-color-* styling hook
//    - CSS 고정 크기 (font-size·margin·padding·gap·border-radius·box-shadow 의 px·rem 값, font-family) → --slds-g-* hook / SLDS 유틸리티 클래스
//    - SLDS 1 design token(var(--lwc-*))만 쓰고 SLDS 2 hook 이 없음 → var(--slds-g-…, var(--lwc-…))
//    - .slds-* 클래스 덮어쓰기, !important
//    - HTML 인라인 style 의 고정 값, SLDS blueprint 마크업(class="slds-card" 등) → Lightning Base Component
//    (var(--slds-…, <fallback>) 의 fallback 값은 지적하지 않는다)
//
// 바뀐 부분만 본다: Edit·MultiEdit 는 new_string 이 들어간 줄, Write 는 파일 전체.
//
// .claude/clvs.json
//  - hooks.lwcCheck=false    : 이 hook 전체를 끈다
//  - hooks.lwcWarnings=false : [확인 권장] 항목만 끈다 (SLDS 항목 포함)

const fs = require('fs');
const path = require('path');
const c = require('./lib/common');

const ID_PREFIXES = ['001', '003', '005', '006', '00Q', '00G', '00D', '00E', '00e', '012', '500', '701', '800', '801', '802', '00T', '00U', '01t', '01s', '0Q0', '00B', '02i', '0PS'];
const ORG_URL_RE = /https?:\/\/[^\s'"`]*?(\.my\.salesforce\.com|\.my\.salesforce-sites\.com|\.my\.site\.com|\.force\.com|\.visualforce\.com|\.lightning\.force\.com)|https?:\/\/(na|eu|ap|cs|um|gs)\d+\.salesforce\.com/i;
const HANGUL = /[가-힣ㄱ-ㆎ]/;
const CORE_COMPONENTS = ['ldsUtils'];

/** lwc 파일 종류. 대상이 아니면 null */
function kindOf(filePath) {
  const f = filePath.replace(/\\/g, '/');
  const m = /\/lwc\/([^/]+)\/(.+)$/.exec(f);
  if (!m) return null;
  const [, component, rest] = m;
  if (CORE_COMPONENTS.includes(component)) return null;
  if (/(^|\/)__tests__\//.test(rest) || /\.test\.js$/i.test(rest) || /(^|\/)__mocks__\//.test(rest)) return null;
  if (/\.js-meta\.xml$/i.test(rest)) return { kind: 'meta', component };
  if (/\.js$/i.test(rest)) return { kind: 'js', component };
  if (/\.html$/i.test(rest)) return { kind: 'html', component };
  if (/\.css$/i.test(rest)) return { kind: 'css', component };
  return null;
}

/** JS 주석을 같은 길이의 공백으로 (문자열·템플릿 리터럴은 남긴다). 줄 번호 보존 */
function stripJsComments(src) {
  let out = '';
  let i = 0;
  let quote = null;
  while (i < src.length) {
    const ch = src[i];
    const next = src[i + 1];
    if (quote) {
      out += ch;
      if (ch === '\\') {
        out += src[i + 1] || '';
        i += 2;
        continue;
      }
      if (ch === quote) quote = null;
      i++;
      continue;
    }
    if (ch === '/' && next === '/') {
      while (i < src.length && src[i] !== '\n') {
        out += ' ';
        i++;
      }
      continue;
    }
    if (ch === '/' && next === '*') {
      while (i < src.length && !(src[i] === '*' && src[i + 1] === '/')) {
        out += src[i] === '\n' ? '\n' : ' ';
        i++;
      }
      out += '  ';
      i += 2;
      continue;
    }
    if (ch === "'" || ch === '"' || ch === '`') quote = ch;
    out += ch;
    i++;
  }
  return out;
}

/** 문자열 리터럴 목록 { value, index } */
function stringLiterals(code) {
  const out = [];
  const re = /'((?:\\.|[^'\\\n])*)'|"((?:\\.|[^"\\\n])*)"|`((?:\\.|[^`\\])*)`/g;
  let m;
  while ((m = re.exec(code)) !== null) out.push({ value: m[1] !== undefined ? m[1] : m[2] !== undefined ? m[2] : m[3], index: m.index });
  return out;
}

const lineOf = (text, idx) => text.slice(0, idx).split('\n').length;
const lines = (arr) => {
  const uniq = [...new Set(arr)].sort((a, b) => a - b);
  return uniq.slice(0, 6).join(', ') + (uniq.length > 6 ? ` 외 ${uniq.length - 6}곳` : '');
};

function analyzeJs(src) {
  const errors = [];
  const warnings = [];
  const code = stripJsComments(src);
  const lits = stringLiterals(code);

  const idLines = [];
  const urlLines = [];
  const hangulLines = [];
  for (const l of lits) {
    const ln = lineOf(code, l.index);
    for (const m of l.value.matchAll(/\b([a-zA-Z0-9]{15}|[a-zA-Z0-9]{18})\b/g)) {
      if (ID_PREFIXES.includes(m[1].slice(0, 3)) && /\d/.test(m[1].slice(3))) idLines.push(ln);
    }
    if (ORG_URL_RE.test(l.value)) urlLines.push(ln);
    if (HANGUL.test(l.value)) hangulLines.push(ln);
  }
  if (idLines.length) errors.push({ lines: idLines, text: `하드코딩된 Record Id — Org마다 Id가 다릅니다. @api recordId, getRecord, Apex 조회(DeveloperName) 또는 Custom Metadata 를 쓰세요.` });
  if (urlLines.length) errors.push({ lines: urlLines, text: `Salesforce Org URL 하드코딩 — Sandbox·My Domain 변경 시 깨집니다. NavigationMixin(standard__recordPage 등)을 쓰세요.` });

  const evalLines = [...code.matchAll(/\beval\s*\(|\bnew\s+Function\s*\(/g)].map((m) => lineOf(code, m.index));
  if (evalLines.length) errors.push({ lines: evalLines, text: 'eval() / new Function() — 문자열을 코드로 실행하면 Lightning Locker·LWS 에서 막히고 XSS 위험이 있습니다. 제거하세요.' });

  const consoleLines = [...code.matchAll(/\bconsole\.(log|debug|info|trace)\s*\(/g)].map((m) => lineOf(code, m.index));
  if (consoleLines.length) warnings.push({ lines: consoleLines, text: 'console.log — 커밋 전에 제거합니다. 오류는 showErrorToast 로 보여주고, 서버 쪽 기록은 Apex Logger 가 남깁니다.' });

  if (hangulLines.length) {
    warnings.push({ lines: hangulLines, text: "화면 문구 한글 하드코딩 — Custom Label 로 만들고 import LABEL from '@salesforce/label/c.<Name>' 로 쓰세요." });
  }

  // Apex imperative 호출 + catch 없음
  const apexImports = [...code.matchAll(/import\s+(\w+)\s+from\s+['"]@salesforce\/apex\/[^'"]+['"]/g)].map((m) => m[1]);
  const imperative = apexImports.filter((name) => {
    const calls = (code.match(new RegExp(`\\b${name}\\s*\\(`, 'g')) || []).length;
    const wires = (code.match(new RegExp(`@wire\\s*\\(\\s*${name}\\b`, 'g')) || []).length;
    return calls > wires;
  });
  if (imperative.length && !/\bcatch\b/.test(code)) {
    const idx = code.search(new RegExp(`\\b${imperative[0]}\\s*\\(`));
    warnings.push({ lines: [lineOf(code, Math.max(0, idx))], text: `Apex 호출(${imperative.join(', ')})에 오류 처리가 없습니다 — try/catch 또는 .catch() 에서 showErrorToast(this, error) 로 보여주세요.` });
  }

  // 오류 메시지 직접 추출 · ShowToastEvent 직접 사용
  const bodyMsg = [...code.matchAll(/\.body\s*\.\s*message\b|\.body\s*\.\s*pageErrors\b|\.body\s*\.\s*fieldErrors\b/g)].map((m) => lineOf(code, m.index));
  const toast = [...code.matchAll(/new\s+ShowToastEvent\s*\(/g)].map((m) => lineOf(code, m.index));
  if (bodyMsg.length || toast.length) {
    warnings.push({
      lines: bodyMsg.concat(toast),
      text: "오류 메시지를 직접 꺼내거나 ShowToastEvent 를 직접 만듭니다 — CLVS Core c/ldsUtils 의 reduceErrors / showErrorToast / showSuccessToast 를 쓰세요 (import { showErrorToast } from 'c/ldsUtils'). 없으면 PL에게 core-setup 설치 lwc-utils 를 요청합니다.",
    });
  }

  const domLines = [...code.matchAll(/\.(innerHTML|outerHTML)\s*=(?!=)|\.insertAdjacentHTML\s*\(/g)].map((m) => lineOf(code, m.index));
  if (domLines.length) warnings.push({ lines: domLines, text: 'innerHTML / insertAdjacentHTML — 사용자 입력이 섞이면 XSS 가 됩니다. 템플릿 바인딩이나 lightning-formatted-rich-text 를 쓰세요.' });

  return { errors, warnings };
}

// ---------------------------------------------------------------------------
// 0.21.0 — SLDS 2 (CSS · 인라인 style · blueprint 마크업)

const COLOR_RE = /#[0-9a-fA-F]{3,8}\b|\b(?:rgba?|hsla?)\s*\(/;
const NAMED_COLOR_RE = /(^|[\s,(])(white|black|red|green|blue|gray|grey|silver|orange|yellow|purple|navy|maroon|teal|olive|lime|aqua|fuchsia|pink|brown)(?=$|[\s,);!])/i;
const LENGTH_RE = /(^|[\s(,/-])(\d*\.?\d+)(px|rem|em|pt)\b/g;
const SPACING_PROPS = /^(margin|padding)(-(top|right|bottom|left|block|inline|block-start|block-end|inline-start|inline-end))?$|^(gap|row-gap|column-gap)$/;
const RADIUS_PROPS = /^border(-(top|bottom)-(left|right))?-radius$|^border-(start|end)-(start|end)-radius$/;

// blueprint 클래스 → Base Component (클래스 이름이 정확히 같을 때만. 유틸리티 클래스 slds-m-*, slds-grid 등은 해당 없음)
const BLUEPRINTS = {
  'slds-card': 'lightning-card',
  'slds-button': 'lightning-button',
  'slds-button_icon': 'lightning-button-icon',
  'slds-input': 'lightning-input',
  'slds-select': 'lightning-combobox',
  'slds-textarea': 'lightning-textarea',
  'slds-checkbox': 'lightning-input type="checkbox"',
  'slds-radio': 'lightning-radio-group',
  'slds-table': 'lightning-datatable',
  'slds-modal': 'LightningModal (lightning/modal)',
  'slds-tabs_default': 'lightning-tabset',
  'slds-tabs_scoped': 'lightning-tabset variant="scoped"',
  'slds-spinner': 'lightning-spinner',
  'slds-badge': 'lightning-badge',
  'slds-pill': 'lightning-pill',
  'slds-accordion': 'lightning-accordion',
  'slds-path': 'lightning-progress-indicator type="path"',
  'slds-progress': 'lightning-progress-indicator',
  'slds-popover_tooltip': 'lightning-helptext',
  'slds-dueling-list': 'lightning-dual-listbox',
  'slds-file-selector': 'lightning-file-upload',
  'slds-notify_toast': '토스트 (c/ldsUtils showSuccessToast·showErrorToast)',
};

/** var(--slds-…) 를 fallback 까지 통째로 지운다 (권장 형태: var(--slds-g-…, var(--lwc-…)) · var(--slds-g-…, #fff)) */
function removeSldsVars(value) {
  let out = '';
  let i = 0;
  while (i < value.length) {
    const m = /^var\(\s*--slds-/i.exec(value.slice(i));
    if (m) {
      let depth = 0;
      let j = i;
      for (; j < value.length; j++) {
        if (value[j] === '(') depth++;
        else if (value[j] === ')') {
          depth--;
          if (depth === 0) {
            j++;
            break;
          }
        }
      }
      out += ' ';
      i = j;
      continue;
    }
    out += value[i];
    i++;
  }
  return out;
}

const hasNonZeroLength = (v) => [...v.matchAll(LENGTH_RE)].some((m) => parseFloat(m[2]) !== 0);

/**
 * CSS 선언 하나를 본다.
 * @returns {{ color: boolean, size: string|null, lwcToken: boolean, important: boolean }}
 */
function checkDeclaration(prop, rawValue) {
  const p = prop.trim().toLowerCase();
  const important = /!\s*important/i.test(rawValue);
  const value = rawValue.replace(/!\s*important/i, '');
  const v = removeSldsVars(value);
  const lwcToken = /--lwc-[\w-]+/.test(v);
  const color = COLOR_RE.test(v) || (/(color|background|border|outline|fill|stroke|shadow)/.test(p) && NAMED_COLOR_RE.test(v));
  let size = null;
  if (p === 'font-size' && hasNonZeroLength(v)) size = '글꼴 크기(--slds-g-font-scale-*)';
  else if (p === 'font-family' && !/^\s*(inherit|initial|unset)\s*$/i.test(v) && v.trim()) size = '글꼴(--slds-g-font-family-*)';
  else if (SPACING_PROPS.test(p) && hasNonZeroLength(v)) size = '간격(--slds-g-spacing-* 또는 slds-m-*·slds-p-* 클래스)';
  else if (RADIUS_PROPS.test(p) && hasNonZeroLength(v)) size = '모서리(--slds-g-radius-border-*)';
  else if (p === 'box-shadow' && !/^\s*none\s*$/i.test(v) && hasNonZeroLength(v)) size = '그림자(--slds-g-shadow-*)';
  return { color, size, lwcToken, important };
}

/** CSS 주석을 같은 길이의 공백으로 (줄 번호 보존) */
function stripCssComments(src) {
  return src.replace(/\/\*[\s\S]*?\*\//g, (s) => s.replace(/[^\n]/g, ' '));
}

function analyzeCss(src) {
  const warnings = [];
  const css = stripCssComments(src);
  const colorLines = [];
  const sizeLines = [];
  const sizeKinds = new Set();
  const lwcLines = [];
  const importantLines = [];
  const overrideLines = [];

  // 선택자 { 선언; 선언 } 를 문자 단위로 읽는다 (@media 등 중첩 포함)
  const stack = [];
  let buf = '';
  let bufStart = 0;
  const flushDecl = () => {
    const text = buf;
    const start = bufStart;
    buf = '';
    if (!stack.length || !text.trim()) return;
    const colon = text.indexOf(':');
    if (colon < 0) return;
    const lead = text.length - text.trimStart().length;
    const ln = lineOf(css, start + lead);
    const r = checkDeclaration(text.slice(0, colon), text.slice(colon + 1));
    if (r.color) colorLines.push(ln);
    if (r.size) {
      sizeLines.push(ln);
      sizeKinds.add(r.size);
    }
    if (r.lwcToken) lwcLines.push(ln);
    if (r.important) importantLines.push(ln);
  };
  for (let i = 0; i < css.length; i++) {
    const ch = css[i];
    if (!buf) bufStart = i;
    if (ch === '{') {
      const selector = buf.trim();
      const lead = buf.length - buf.trimStart().length;
      if (!selector.startsWith('@') && /\.slds-[\w-]+/.test(selector)) overrideLines.push(lineOf(css, bufStart + lead));
      stack.push(selector);
      buf = '';
      continue;
    }
    if (ch === ';') {
      flushDecl();
      continue;
    }
    if (ch === '}') {
      flushDecl();
      stack.pop();
      continue;
    }
    buf += ch;
  }

  if (colorLines.length) {
    warnings.push({
      lines: colorLines,
      text: 'CSS 고정 색상 — 표준 화면·Org 테마(Cosmos·고객사 브랜딩)·Dark mode 와 달라집니다. SLDS 2 색상 hook 을 쓰세요 (예: var(--slds-g-color-surface-container-1), var(--slds-g-color-on-surface-1), var(--slds-g-color-border-1), var(--slds-g-color-error-1)). 색 자체가 필요 없으면 Base Component 의 variant 를 쓰세요.',
    });
  }
  if (sizeLines.length) {
    warnings.push({
      lines: sizeLines,
      text: `CSS 고정 크기 값 — ${[...sizeKinds].join(', ')}. SLDS 2 hook 이나 유틸리티 클래스를 쓰면 표준 화면과 같은 간격·크기·밀도(Comfy/Compact)를 따라갑니다.`,
    });
  }
  if (lwcLines.length) {
    warnings.push({ lines: lwcLines, text: 'SLDS 1 design token(--lwc-*)만 씁니다 — SLDS 2 에서 deprecated. var(--slds-g-<hook>, var(--lwc-<token>)) 처럼 SLDS 2 hook 을 앞에 두세요 (SLDS Linter 가 대체 hook 을 제안).' });
  }
  if (overrideLines.length) {
    warnings.push({ lines: overrideLines, text: '.slds-* 클래스를 덮어씁니다 — SLDS 내부 구조는 릴리스마다 바뀔 수 있어 깨지기 쉽습니다. 컴포넌트 styling hook(--slds-c-*) 이나 자기 클래스로 바꾸세요.' });
  }
  if (importantLines.length) {
    warnings.push({ lines: importantLines, text: '!important — SLDS·테마 스타일과 충돌하고 덮어쓰기가 어려워집니다. 선택자를 좁히거나 styling hook 을 쓰세요.' });
  }
  return { errors: [], warnings };
}

function analyzeHtml(src) {
  const errors = [];
  const warnings = [];
  // 주석 제거 (줄 번호 보존)
  const html = src.replace(/<!--[\s\S]*?-->/g, (s) => s.replace(/[^\n]/g, ' '));

  const hangulLines = [];
  // 텍스트 노드
  for (const m of html.matchAll(/>([^<]+)</g)) {
    if (HANGUL.test(m[1])) hangulLines.push(lineOf(html, m.index + 1));
  }
  // 속성 값 (label, title, placeholder 등)
  for (const m of html.matchAll(/\s([\w:-]+)\s*=\s*"([^"]*)"/g)) {
    if (HANGUL.test(m[2])) hangulLines.push(lineOf(html, m.index));
  }
  if (hangulLines.length) {
    warnings.push({ lines: hangulLines, text: '화면 문구 한글 하드코딩 — Custom Label 을 JS 에서 import 해 {label.xxx} 로 바인딩하세요.' });
  }

  const manual = [...html.matchAll(/lwc:dom\s*=\s*"manual"/g)].map((m) => lineOf(html, m.index));
  if (manual.length) warnings.push({ lines: manual, text: 'lwc:dom="manual" — 직접 DOM 조작은 XSS·렌더링 문제가 생기기 쉽습니다. 꼭 필요한지(서드파티 라이브러리 등) 확인하세요.' });

  const raw = [...html.matchAll(/<(button|input|select|textarea)\b/gi)].map((m) => lineOf(html, m.index));
  if (raw.length) warnings.push({ lines: raw, text: 'HTML 기본 입력 요소 — lightning-button / lightning-input / lightning-combobox / lightning-textarea 를 먼저 쓰세요 (SLDS·접근성·검증 기본 제공).' });

  const noLabel = [];
  for (const m of html.matchAll(/<(lightning-(?:input|combobox|textarea|dual-listbox|radio-group|checkbox-group|slider|input-rich-text|input-address|input-name|input-location))\b([^>]*)>/g)) {
    if (!/\blabel\s*=/.test(m[2])) noLabel.push(lineOf(html, m.index));
  }
  const noAlt = [];
  for (const m of html.matchAll(/<(lightning-(?:icon|button-icon|button-icon-stateful|avatar))\b([^>]*)>/g)) {
    if (!/\balternative-text\s*=/.test(m[2])) noAlt.push(lineOf(html, m.index));
  }
  if (noLabel.length) warnings.push({ lines: noLabel, text: '입력 요소에 label 이 없습니다 — 화면에서 숨기려면 label 을 두고 variant="label-hidden" 을 쓰세요 (스크린 리더).' });
  if (noAlt.length) warnings.push({ lines: noAlt, text: '아이콘에 alternative-text 가 없습니다 (스크린 리더).' });

  // 0.21.0 — 인라인 style 고정 값
  const styleLines = [];
  for (const m of html.matchAll(/\sstyle\s*=\s*"([^"]*)"/g)) {
    const decls = m[1].split(';').filter((d) => d.includes(':'));
    if (decls.some((d) => {
      const r = checkDeclaration(d.slice(0, d.indexOf(':')), d.slice(d.indexOf(':') + 1));
      return r.color || r.size || r.important;
    })) styleLines.push(lineOf(html, m.index));
  }
  if (styleLines.length) warnings.push({ lines: styleLines, text: '인라인 style 의 고정 색상·크기 — CSS 파일로 옮기고 SLDS 2 hook(--slds-g-*)이나 유틸리티 클래스를 쓰세요.' });

  // 0.21.0 — SLDS blueprint 마크업
  const bpLines = [];
  const bpFound = new Set();
  for (const m of html.matchAll(/\sclass\s*=\s*"([^"]*)"/g)) {
    const hit = m[1].split(/\s+/).filter((cls) => Object.prototype.hasOwnProperty.call(BLUEPRINTS, cls));
    if (hit.length) {
      bpLines.push(lineOf(html, m.index));
      hit.forEach((h) => bpFound.add(h));
    }
  }
  if (bpLines.length) {
    warnings.push({
      lines: bpLines,
      text: `SLDS blueprint 마크업 — Lightning Base Component 를 쓰면 Org 테마·SLDS 2·접근성을 컴포넌트가 따라갑니다: ${[...bpFound].map((b) => `${b} → ${BLUEPRINTS[b]}`).join(', ')}.`,
    });
  }

  return { errors, warnings };
}

function analyzeMeta(src) {
  const warnings = [];
  const exposed = /<isExposed>\s*true\s*<\/isExposed>/i.test(src);
  const community = [...src.matchAll(/<target>\s*(lightningCommunity__\w+)\s*<\/target>/g)];
  if (exposed && community.length) {
    warnings.push({
      lines: community.map((m) => lineOf(src, m.index)),
      text: 'Experience Cloud 대상으로 노출됩니다 — Guest 사용자 접근 여부, 호출하는 Apex Controller 의 with sharing·WITH USER_MODE·입력 검증, Guest Profile 의 Apex 클래스 접근 권한을 확인하세요 (clvs-security-standards).',
    });
  }
  return { errors: [], warnings };
}

/** 바뀐 줄 번호 집합. Write 면 null(전체) */
function changedLines(content, toolName, ti = {}) {
  if (toolName === 'Write' || ti.content !== undefined) return null;
  const set = new Set();
  const edits = Array.isArray(ti.edits) ? ti.edits : [ti];
  for (const e of edits) {
    const s = e && e.new_string;
    if (!s) continue;
    let idx = content.indexOf(s);
    while (idx >= 0) {
      const a = lineOf(content, idx);
      const b = lineOf(content, idx + s.length);
      for (let l = a; l <= b; l++) set.add(l);
      if (!e.replace_all) break;
      idx = content.indexOf(s, idx + s.length);
    }
  }
  return set;
}

const ANALYZERS = { js: analyzeJs, html: analyzeHtml, css: analyzeCss, meta: analyzeMeta };

/**
 * @param {string} filePath
 * @param {string} content
 * @param {Set<number>|null} [onlyLines]  바뀐 줄만 볼 때
 * @returns {{ errors: string[], warnings: string[], kind: string|null }}
 */
function analyzeLwc(filePath, content, onlyLines = null) {
  const k = kindOf(filePath);
  if (!k) return { errors: [], warnings: [], kind: null };
  const raw = ANALYZERS[k.kind](content);
  const pick = (items) =>
    items
      .map((it) => ({ ...it, lines: onlyLines ? it.lines.filter((l) => onlyLines.has(l)) : it.lines }))
      .filter((it) => it.lines.length)
      .map((it) => `${lines(it.lines)}행: ${it.text}`);
  return { errors: pick(raw.errors), warnings: pick(raw.warnings), kind: k.kind };
}

function buildOutput(fileName, result, { warningsEnabled = true } = {}) {
  const warnings = warningsEnabled ? result.warnings : [];
  if (!result.errors.length && !warnings.length) return null;
  const out = {};
  if (result.errors.length) {
    out.decision = 'block';
    out.reason =
      `[CLVS] ${fileName} LWC 표준 점검 결과 수정 필요 ${result.errors.length}건 — 수정 후 계속 진행하세요 (clvs-lwc-standards 참고).\n` +
      result.errors.map((s) => `- ${s}`).join('\n');
  }
  if (warnings.length) {
    out.hookSpecificOutput = {
      hookEventName: 'PostToolUse',
      additionalContext:
        `[CLVS] ${fileName} LWC 확인 권장 ${warnings.length}건 (작업은 계속할 수 있다. 이번 변경과 관련된 것만 반영하고, 기존 코드는 사용자에게 알린다):\n` +
        warnings.map((s) => `- ${s}`).join('\n'),
    };
  }
  return out;
}

function main() {
  const input = c.readHookInput();
  const ti = input.tool_input || {};
  const filePath = ti.file_path || ti.path;
  if (!filePath || !kindOf(filePath) || !fs.existsSync(filePath)) return;
  const dir = c.projectDir(input);
  const cfg = c.loadProjectConfig(dir);
  if (cfg.hooks.lwcCheck === false) return;
  const content = fs.readFileSync(filePath, 'utf8');
  const result = analyzeLwc(filePath, content, changedLines(content, input.tool_name, ti));
  const out = buildOutput(path.basename(filePath), result, { warningsEnabled: cfg.hooks.lwcWarnings !== false });
  if (out) process.stdout.write(JSON.stringify(out));
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    process.stderr.write(`[CLVS check-lwc-edit] ${e && e.stack ? e.stack : e}\n`);
    process.exit(1);
  }
}

module.exports = { analyzeLwc, kindOf, changedLines, buildOutput, checkDeclaration };
