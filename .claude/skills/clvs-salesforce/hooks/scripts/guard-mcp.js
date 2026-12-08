#!/usr/bin/env node
'use strict';
// PreToolUse(mcp__.*) — MCP 도구 확인 (0.13.0)
//
// guard-sf-org 는 셸 명령(Bash·PowerShell)만 본다. 개발자가 개인 범위로 설치한 플러그인·MCP 서버(Salesforce MCP,
// 메일·메신저·문서 연동 등)는 고객사 프로젝트 세션에도 로드되고, 그 도구로 Org 레코드를 조회·수정하거나 고객 코드·데이터를
// 외부 서비스로 보내면 운영 Org 차단·개인정보 확인이 적용되지 않는다.
//
//  - .claude/clvs.json security.allowedMcpServers 에 없는 MCP 서버의 도구 → 사람 확인(ask)
//    (settings 에서 "항상 허용" 해 둔 도구도 이 프로젝트에서는 확인 창이 뜬다)
//  - 패턴: 서버 이름("context7") 또는 "서버__도구"("ide__getDiagnostics"), * 와일드카드, 대소문자 무시
//  - 기본 허용: Claude Code IDE 연동의 진단 조회(ide__getDiagnostics)
//  - 서버·도구 이름이 Salesforce 로 보이면(salesforce, sfdc, agentforce, soql …) 확인 문구에 Org 위험을 적는다
//  - hooks.mcpCheck: false 로 끈다 (clvs.json 변경은 guard-config-edit 가 사람 확인)
//  - 검사 중 오류 → 사람 확인. hook 이 실행되지 못하면 hooks.json 의 onFailure: "block" 으로 막힌다

const c = require('./lib/common');

const DEFAULT_ALLOWED = ['ide__getDiagnostics'];
const SALESFORCE_HINT = /salesforce|sfdc|agentforce|soql|sosl|sobject|force\.com|(^|[_-])sf([_-]|$)/i;

/** "mcp__<server>__<tool>" → { server, tool } */
function parseTool(name) {
  const m = /^mcp__(.+?)__(.+)$/.exec(String(name || ''));
  return m ? { server: m[1], tool: m[2] } : null;
}

function globToRe(pattern) {
  const body = String(pattern)
    .trim()
    .split('*')
    .map((s) => s.replace(/[.+?^${}()|[\]\\]/g, '\\$&'))
    .join('.*');
  return new RegExp(`^${body}$`, 'i');
}

function isAllowed(server, tool, patterns) {
  return patterns.some((p) => {
    if (!String(p).trim()) return false;
    const re = globToRe(p);
    return re.test(server) || re.test(`${server}__${tool}`);
  });
}

function preview(toolInput) {
  try {
    const s = JSON.stringify(toolInput === undefined ? {} : toolInput);
    return s.length > 300 ? `${s.slice(0, 300)} …` : s;
  } catch (e) {
    return '(입력을 표시할 수 없음)';
  }
}

/**
 * @param {{ tool_name?: string, tool_input?: object }} input
 * @param {object} cfg  lib/common loadProjectConfig() 결과
 * @returns {{ decision: 'ask', reason: string } | null}
 */
function decideMcp(input, cfg) {
  const t = parseTool(input && input.tool_name);
  if (!t) return null;
  if (cfg.hooks && cfg.hooks.mcpCheck === false) return null;
  if (isAllowed(t.server, t.tool, [...DEFAULT_ALLOWED, ...(cfg.allowedMcpServers || [])])) return null;
  const salesforce = SALESFORCE_HINT.test(t.server) || SALESFORCE_HINT.test(t.tool);
  const risk = salesforce
    ? 'Salesforce Org 에 접근하는 도구로 보입니다. MCP 도구는 guard-sf-org(운영 Org 쓰기 차단, --target-org 강제, 개인정보 조회 확인)를 거치지 않습니다. ' +
      '대상 Org 가 운영·Full Sandbox 가 아닌지, 레코드를 바꾸거나 개인정보를 가져오는 호출이 아닌지 확인한 뒤 승인하세요. Org 작업은 sf CLI 로 하는 것이 원칙입니다.'
    : '이 고객사 프로젝트에서 허용한 MCP 서버가 아닙니다. 고객 코드·데이터·요구사항이 외부 서비스로 나가지 않는지 확인한 뒤 승인하세요.';
  return {
    decision: 'ask',
    reason:
      `[CLVS] MCP 도구 '${t.server}' / '${t.tool}' 를 실행하려고 합니다. ${risk} ` +
      `계속 쓸 서버는 PL이 .claude/clvs.json 의 security.allowedMcpServers 에 등록합니다.\n입력: ${preview(input.tool_input)}`,
  };
}

/**
 * hook 입력 하나를 판단한다. 검사 중 오류가 나면 사람 확인으로 돌린다.
 * @param {object} input
 * @param {Function} [decideFn]  테스트용
 */
function evaluateMcp(input, decideFn = decideMcp) {
  const t = parseTool(input && input.tool_name);
  if (!t) return null;
  try {
    return decideFn(input, c.loadProjectConfig(c.projectDir(input)));
  } catch (e) {
    const msg = String((e && e.message) || e).split('\n')[0].slice(0, 200);
    return {
      decision: 'ask',
      reason: `[CLVS] guard-mcp 가 MCP 도구 '${t.server}' / '${t.tool}' 를 검사하다 오류가 났습니다 (${msg}). 호출 내용을 직접 확인한 뒤 승인하고, 이 메시지를 PL에게 알려 주세요.`,
    };
  }
}

function main() {
  const result = evaluateMcp(c.readHookInput());
  if (result) c.emitPermission(result.decision, result.reason);
}

if (require.main === module) {
  // 0.21.2: 출력 단계의 오류는 exit 2 로 호출을 막는다 (onFailure: "block" 과 이중 안전장치)
  c.runGuard('guard-mcp', main);
}

module.exports = { decideMcp, evaluateMcp, parseTool, isAllowed };
