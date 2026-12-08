#!/usr/bin/env node
'use strict';
// PostToolUse(Write|Edit|MultiEdit) — Flow 저장 직후 CLVS Flow 표준(clvs-flow-standards) 위반을 Claude에게 되돌려준다 (0.11.0)
// Code Analyzer Flow Scanner(sf code-analyzer run --rule-selector flow)의 대체가 아니라 즉시 피드백용 점검이다.
//
// [수정 필요] decision=block
//  - DML(Create/Update/Delete Records)·Get Records·Action(Apex·이메일 등) 요소에 Fault Path 없음
//  - Loop 안에서 Get Records / Create / Update / Delete Records
//  - 하드코딩된 Record Id (Record Type·Queue·사용자 Id 등 → Get Records 또는 Custom Metadata)
//  - Process Builder(processType Workflow) 신규·수정 (2025-12-31 지원 종료)
// [확인 권장] hookSpecificOutput.additionalContext
//  - Fault Path 가 CLVS Core Common_AL_LogError(또는 FlowLogAction)로 이어지지 않음
//  - Record-Triggered Flow 에 Entry Condition 없음
//  - API Name 이 <Object>_<Type>_<Purpose> 가 아니거나 Type 코드(BS·AS·SCR·SCH·AL)가 Flow 종류와 다름
//  - Flow Description 없음, DML·Action 요소 Description 없음
//
// 바뀐 부분만 본다: Edit·MultiEdit 는 new_string 이 들어간 요소, Write 는 파일 전체 (Org에서 retrieve 한 기존 Flow 를 매번 지적하지 않기 위해).
// Flow 전체 항목(Description·명명·Entry Condition·Process Builder)은 Write 일 때만 본다.
//
// .claude/clvs.json
//  - hooks.flowCheck=false    : 이 hook 전체를 끈다
//  - hooks.flowWarnings=false : [확인 권장] 항목만 끈다

const fs = require('fs');
const path = require('path');
const c = require('./lib/common');

const ID_PREFIXES = ['001', '003', '005', '006', '00Q', '00G', '00D', '00E', '00e', '012', '500', '701', '800', '801', '802', '00T', '00U', '01t', '01s', '0Q0', '00B', '02i', '0PS'];
const FAULT_TYPES = ['recordCreates', 'recordUpdates', 'recordDeletes', 'recordLookups', 'actionCalls', 'apexPluginCalls'];
const DATA_TYPES = ['recordCreates', 'recordUpdates', 'recordDeletes', 'recordLookups'];
const TYPE_LABEL = {
  recordCreates: 'Create Records',
  recordUpdates: 'Update Records',
  recordDeletes: 'Delete Records',
  recordLookups: 'Get Records',
  actionCalls: 'Action',
  apexPluginCalls: 'Apex Plugin',
  subflows: 'Subflow',
  loops: 'Loop',
};
const CORE_SUBFLOW = 'Common_AL_LogError';
const CORE_ACTION = 'FlowLogAction';

const TAG_RE = /<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<(\/?)([A-Za-z_][\w.:-]*)([^>]*?)(\/?)>/g;

/** depth 0 자식 요소 목록 { tag, start, end, inner, innerStart } (start/end 는 base 기준 절대 위치) */
function directChildren(xml, base = 0) {
  const out = [];
  const re = new RegExp(TAG_RE.source, 'g');
  let depth = 0;
  let open = null;
  let m;
  while ((m = re.exec(xml)) !== null) {
    if (!m[2]) continue; // 주석·선언
    const closing = m[1] === '/';
    const selfClosing = m[4] === '/';
    if (!closing) {
      if (depth === 0) open = { tag: m[2], start: m.index, innerStart: m.index + m[0].length };
      if (selfClosing) {
        if (depth === 0) {
          out.push({ tag: m[2], start: base + open.start, end: base + m.index + m[0].length, inner: '', innerStart: base + open.innerStart });
          open = null;
        }
      } else depth++;
    } else {
      depth--;
      if (depth === 0 && open) {
        out.push({
          tag: open.tag,
          start: base + open.start,
          end: base + m.index + m[0].length,
          inner: xml.slice(open.innerStart, m.index),
          innerStart: base + open.innerStart,
        });
        open = null;
      }
    }
  }
  return out;
}

const childValue = (el, tag) => {
  const ch = directChildren(el.inner).find((x) => x.tag === tag);
  return ch ? ch.inner.trim() : undefined;
};
const childEl = (el, tag) => directChildren(el.inner, el.innerStart).find((x) => x.tag === tag);
const lineOf = (content, idx) => content.slice(0, idx).split('\n').length;

/** Flow 파일을 요소 목록으로 */
function parseFlow(content) {
  const root = directChildren(content).find((x) => x.tag === 'Flow');
  if (!root) return null;
  const top = directChildren(root.inner, root.innerStart);
  const elements = [];
  const byName = new Map();
  for (const el of top) {
    const name = childValue(el, 'name');
    const targets = [];
    const re = /<targetReference>\s*([^<\s]+)\s*<\/targetReference>/g;
    let m;
    while ((m = re.exec(el.inner)) !== null) targets.push(m[1]);
    const item = { ...el, name, targets };
    elements.push(item);
    if (name && el.tag !== 'variables' && el.tag !== 'formulas' && el.tag !== 'constants' && el.tag !== 'textTemplates') byName.set(name, item);
  }
  const value = (tag) => {
    const el = top.find((x) => x.tag === tag);
    return el ? el.inner.trim() : undefined;
  };
  return { root, top, elements, byName, value };
}

/** Loop 의 nextValueConnector 에서 출발해 Loop 로 돌아오기 전까지 지나는 요소 */
function loopBody(flow, loop) {
  const next = childEl(loop, 'nextValueConnector');
  if (!next) return [];
  const startRef = /<targetReference>\s*([^<\s]+)\s*<\/targetReference>/.exec(next.inner);
  if (!startRef) return [];
  const seen = new Set();
  const body = [];
  const queue = [startRef[1]];
  while (queue.length) {
    const n = queue.shift();
    if (n === loop.name || seen.has(n)) continue;
    seen.add(n);
    const el = flow.byName.get(n);
    if (!el) continue;
    body.push(el);
    queue.push(...el.targets);
  }
  return body;
}

/** Fault Path 가 3단계 안에 Common_AL_LogError Subflow 또는 FlowLogAction 으로 이어지는가 */
function faultReachesCore(flow, startName) {
  const seen = new Set();
  let level = [startName];
  for (let depth = 0; depth < 4 && level.length; depth++) {
    const next = [];
    for (const n of level) {
      if (seen.has(n)) continue;
      seen.add(n);
      const el = flow.byName.get(n);
      if (!el) continue;
      if (el.tag === 'subflows' && childValue(el, 'flowName') === CORE_SUBFLOW) return true;
      if (el.tag === 'actionCalls' && childValue(el, 'actionName') === CORE_ACTION) return true;
      next.push(...el.targets);
    }
    level = next;
  }
  return false;
}

/** 파일 이름과 Flow 종류로 기대하는 Type 코드 */
function expectedTypeCode(flow) {
  const processType = flow.value('processType') || '';
  const start = flow.top.find((x) => x.tag === 'start');
  const triggerType = start ? childValue(start, 'triggerType') || '' : '';
  const hasSchedule = start ? !!childEl(start, 'schedule') : false;
  if (processType === 'Flow') return 'SCR';
  if (triggerType === 'RecordBeforeSave') return 'BS';
  if (triggerType === 'RecordAfterSave') return 'AS';
  if (triggerType === 'Scheduled' || hasSchedule) return 'SCH';
  if (triggerType === 'PlatformEvent' || triggerType) return null; // 명명 표에 없는 종류
  if (processType === 'AutoLaunchedFlow') return 'AL';
  return null;
}

/**
 * @param {string} filePath  *.flow-meta.xml
 * @param {string} content
 * @param {Array<[number, number]>} ranges  바뀐 범위 (check-metadata-edit 의 changedRanges)
 * @param {{ mode?: 'write'|'edit' }} [opts]
 * @returns {{ errors: string[], warnings: string[] }}
 */
function analyzeFlow(filePath, content, ranges, opts = {}) {
  const errors = [];
  const warnings = [];
  if (!ranges.length) return { errors, warnings };
  const flow = parseFlow(content);
  if (!flow) return { errors, warnings };
  const mode = opts.mode || 'edit';
  const apiName = path.basename(filePath).replace(/\.flow-meta\.xml$/i, '');
  const isCoreSubflow = apiName === CORE_SUBFLOW;
  const touched = (el) => ranges.some(([s, e]) => s < el.end && e > el.start);
  const label = (el) => `${TYPE_LABEL[el.tag] || el.tag} '${el.name}' (${lineOf(content, el.start)}행)`;

  // 1) Process Builder
  if (mode === 'write' && flow.value('processType') === 'Workflow') {
    errors.push('Process Builder(processType Workflow)는 2025-12-31 지원이 종료됐다. 새로 만들거나 고치지 말고 Record-Triggered Flow 로 옮기세요.');
  }

  // 2) Fault Path
  const missing = [];
  const notCore = [];
  for (const el of flow.elements.filter((x) => FAULT_TYPES.includes(x.tag) && touched(x))) {
    const fault = childEl(el, 'faultConnector');
    if (!fault) {
      missing.push(label(el));
      continue;
    }
    const ref = /<targetReference>\s*([^<\s]+)\s*<\/targetReference>/.exec(fault.inner);
    if (!isCoreSubflow && ref && !faultReachesCore(flow, ref[1])) notCore.push(label(el));
  }
  if (missing.length) {
    errors.push(
      `Fault Path 가 없는 요소: ${missing.join(', ')} — DML·Get Records·Action 요소에는 Fault Path 를 연결하고, CLVS Core Subflow '${CORE_SUBFLOW}' 를 호출하세요 (sourceName=Flow API Name, errorMessage={!$Flow.FaultMessage}). 프로젝트에 없으면 PL에게 core-setup 설치 flow-logging 을 요청하세요.`
    );
  }
  if (notCore.length) {
    warnings.push(`Fault Path 가 '${CORE_SUBFLOW}'(또는 ${CORE_ACTION})로 이어지지 않는 요소: ${notCore.join(', ')} — 오류가 시스템 로그에 남지 않습니다. 설계서에 다른 처리가 정해져 있는지 확인하세요.`);
  }

  // 3) Loop 안 Get/DML
  for (const loop of flow.elements.filter((x) => x.tag === 'loops')) {
    const body = loopBody(flow, loop);
    const bad = body.filter((el) => DATA_TYPES.includes(el.tag) && (touched(el) || touched(loop)));
    if (bad.length) {
      errors.push(
        `Loop '${loop.name}' 안에서 ${bad.map(label).join(', ')} 실행 — 반복마다 SOQL/DML 이 나가 Governor Limit 에 걸린다. 루프에서는 Assignment 로 컬렉션에 담고, 루프 밖에서 한 번에 Get/Create/Update/Delete 하세요.`
      );
    }
  }

  // 4) 하드코딩 Id (stringValue, 수식 안 문자열)
  const idHits = [];
  const idRe = /<stringValue>\s*([a-zA-Z0-9]{15}|[a-zA-Z0-9]{18})\s*<\/stringValue>|["']([a-zA-Z0-9]{15}|[a-zA-Z0-9]{18})["']/g;
  let m;
  while ((m = idRe.exec(content)) !== null) {
    const v = m[1] || m[2];
    if (!ID_PREFIXES.includes(v.slice(0, 3)) || !/\d/.test(v.slice(3))) continue;
    if (!ranges.some(([s, e]) => s <= m.index && e >= m.index)) continue;
    idHits.push(`'${v}' (${lineOf(content, m.index)}행)`);
  }
  if (idHits.length) {
    errors.push(`하드코딩된 Record Id ${idHits.slice(0, 5).join(', ')}${idHits.length > 5 ? ` 외 ${idHits.length - 5}건` : ''} — Org마다 Id가 다릅니다. Record Type·Queue·사용자는 Get Records(DeveloperName) 또는 Custom Metadata 로 조회하세요.`);
  }

  // 5) Flow 전체 항목 (Write)
  if (mode === 'write' && !isCoreSubflow) {
    if (!flow.value('description')) warnings.push('Flow Description 이 없습니다 — 목적과 버전별 변경 내용을 첫 줄에 남기세요.');

    const start = flow.top.find((x) => x.tag === 'start');
    const triggerType = start ? childValue(start, 'triggerType') || '' : '';
    if (/^Record(Before|After)Save$/.test(triggerType)) {
      const hasEntry = !!(childEl(start, 'filters') || childValue(start, 'filterFormula') || childValue(start, 'filterLogic'));
      if (!hasEntry) warnings.push('Record-Triggered Flow 에 Entry Condition 이 없습니다 — 모든 저장마다 실행된다. 조건으로 실행 범위를 좁히세요 ("Only when a record is updated to meet the condition" 기본).');
    }

    const nm = /^([A-Za-z][A-Za-z0-9]*)_(BS|AS|SCR|SCH|AL)_([A-Za-z0-9_]+)$/.exec(apiName);
    const expected = expectedTypeCode(flow);
    if (!nm) {
      warnings.push(`API Name '${apiName}' 이 명명 규칙 <Object>_<Type>_<Purpose> (Type: BS·AS·SCR·SCH·AL)와 다릅니다${expected ? ` — 예: <Object>_${expected}_<Purpose>` : ''}.`);
    } else if (expected && nm[2] !== expected) {
      warnings.push(`API Name 의 Type 코드 '${nm[2]}' 가 Flow 종류와 다릅니다 (이 Flow 는 ${expected}).`);
    }

    const noDesc = flow.elements.filter((x) => FAULT_TYPES.includes(x.tag) && !childValue(x, 'description')).map((x) => x.name);
    if (noDesc.length) {
      warnings.push(`Description 이 없는 DML·Action 요소: ${noDesc.slice(0, 5).join(', ')}${noDesc.length > 5 ? ` 외 ${noDesc.length - 5}건` : ''}.`);
    }
  }

  return { errors, warnings };
}

/** Edit·MultiEdit 는 new_string 위치, Write 는 파일 전체 */
function changedRanges(content, toolName, ti = {}) {
  if (toolName === 'Write' || ti.content !== undefined) return [[0, content.length]];
  const edits = Array.isArray(ti.edits) ? ti.edits : [ti];
  const ranges = [];
  for (const e of edits) {
    const s = e && e.new_string;
    if (!s) continue;
    let idx = content.indexOf(s);
    while (idx >= 0) {
      ranges.push([idx, idx + s.length]);
      if (!e.replace_all) break;
      idx = content.indexOf(s, idx + s.length);
    }
  }
  return ranges;
}

function buildOutput(fileName, result, { warningsEnabled = true } = {}) {
  const warnings = warningsEnabled ? result.warnings : [];
  if (!result.errors.length && !warnings.length) return null;
  const out = {};
  if (result.errors.length) {
    out.decision = 'block';
    out.reason =
      `[CLVS] ${fileName} Flow 표준 점검 결과 수정 필요 ${result.errors.length}건 — 수정 후 계속 진행하세요 (clvs-flow-standards 참고).\n` +
      result.errors.map((s) => `- ${s}`).join('\n');
  }
  if (warnings.length) {
    out.hookSpecificOutput = {
      hookEventName: 'PostToolUse',
      additionalContext:
        `[CLVS] ${fileName} Flow 확인 권장 ${warnings.length}건 (작업은 계속할 수 있다. 이번 변경과 관련된 것만 반영하고, 기존 Flow 는 사용자에게 알린다):\n` +
        warnings.map((s) => `- ${s}`).join('\n'),
    };
  }
  return out;
}

function main() {
  const input = c.readHookInput();
  const ti = input.tool_input || {};
  const filePath = ti.file_path || ti.path;
  if (!filePath || !/\.flow-meta\.xml$/i.test(filePath) || !fs.existsSync(filePath)) return;
  const dir = c.projectDir(input);
  const cfg = c.loadProjectConfig(dir);
  if (cfg.hooks.flowCheck === false) return;
  const content = fs.readFileSync(filePath, 'utf8');
  const mode = input.tool_name === 'Write' || ti.content !== undefined ? 'write' : 'edit';
  const result = analyzeFlow(filePath, content, changedRanges(content, input.tool_name, ti), { mode });
  const out = buildOutput(path.basename(filePath), result, { warningsEnabled: cfg.hooks.flowWarnings !== false });
  if (out) process.stdout.write(JSON.stringify(out));
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    process.stderr.write(`[CLVS check-flow-edit] ${e && e.stack ? e.stack : e}\n`);
    process.exit(1);
  }
}

module.exports = { analyzeFlow, parseFlow, loopBody, changedRanges, buildOutput };
