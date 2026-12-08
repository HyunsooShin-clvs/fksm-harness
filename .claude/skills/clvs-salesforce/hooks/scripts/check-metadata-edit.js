#!/usr/bin/env node
'use strict';
// PostToolUse(Write|Edit|MultiEdit) — 권한·공유 메타데이터 저장 직후 CLVS 보안 표준 위반을 Claude에게 되돌려준다.
// 바뀐 부분만 본다: Edit/MultiEdit 는 new_string 이 들어간 위치와 겹치는 XML 블록, Write 는 파일 전체.
// (Org에서 retrieve 한 기존 Profile 의 권한까지 매번 지적하지 않기 위해서다.)
//
// [수정 필요] decision=block
//  - Profile 에 객체 권한(objectPermissions allow*=true) / 필드 권한(fieldPermissions readable·editable=true) 추가
//    → Permission Set 으로 옮긴다 (CLAUDE.md 플랫폼 기준, clvs-security-standards)
//  - Permission Set 에 고위험 시스템 권한(ModifyAllData, ViewAllData, AuthorApex 등) 부여
//    → .claude/clvs.json security.privilegedPermissionSets 에 등록된 PS만 허용
// [확인 권장] hookSpecificOutput.additionalContext
//  - Profile 의 userPermissions 추가 (라이선스상 Profile 에 둬야 하는 권한인지 확인)
//  - Permission Set 의 viewAllRecords / modifyAllRecords, 주의 권한(ApiEnabled, ViewSetup, ExportReport 등)
//  - 객체 OWD(sharingModel / externalSharingModel) 변경, 신규 객체의 Public Read/Write
//  - Sharing Rule 의 전체 내부 사용자·Guest·포털 대상 공유
//
// .claude/clvs.json
//  - hooks.metadataCheck=false    : 이 hook 전체를 끈다
//  - hooks.metadataWarnings=false : [확인 권장] 항목만 끈다
//  - security.privilegedPermissionSets: ["PS_SystemAdmin"] — 고위험 시스템 권한을 허용할 PS API Name
//  - security.allowProfilePermissions=true : Profile 객체·필드 권한을 [확인 권장]으로 낮춘다 (레거시 Profile 중심 Org, ADR 필요)

const fs = require('fs');
const path = require('path');
const c = require('./lib/common');

// Permission Set 에서 기본 차단하는 시스템 권한 (Org 전체 데이터·설정·사용자를 바꿀 수 있는 권한)
const PRIVILEGED_USER_PERMS = [
  'ModifyAllData',
  'ViewAllData',
  'ManageUsers',
  'ManageInternalUsers',
  'ManageProfilesPermissionsets',
  'AssignPermissionSets',
  'ManageRoles',
  'ManageSharing',
  'AuthorApex',
  'CustomizeApplication',
  'ModifyMetadata',
  'ResetPasswords',
  'PasswordNeverExpires',
  'ManageEncryptionKeys',
];
// 업무상 쓸 수 있지만 근거를 확인할 권한
const CAUTION_USER_PERMS = ['ApiEnabled', 'ViewSetup', 'ExportReport', 'ViewAllUsers', 'ViewEncryptedData', 'BulkApiHardDelete', 'ManageDataIntegrations', 'ViewAllProfiles'];
const PUBLIC_RW = ['ReadWrite', 'ReadWriteTransfer', 'FullAccess'];

/** 메타데이터 종류. 대상이 아니면 null */
function kindOf(filePath) {
  const f = filePath.replace(/\\/g, '/');
  if (/\.profile-meta\.xml$/i.test(f)) return 'profile';
  if (/\.permissionset-meta\.xml$/i.test(f)) return 'permissionset';
  if (/\.object-meta\.xml$/i.test(f)) return 'object';
  if (/\.sharingRules-meta\.xml$/i.test(f)) return 'sharingRules';
  return null;
}

function apiNameOf(filePath) {
  return path.basename(filePath).replace(/\.(profile|permissionset|object|sharingRules)-meta\.xml$/i, '');
}

/**
 * 이번 도구 호출로 바뀐 범위 [start, end) 목록.
 * Write → 파일 전체, Edit → new_string 위치(replace_all 이면 전부), MultiEdit → 각 new_string 위치.
 * 삭제만 한 경우(new_string 이 비었음)와 위치를 못 찾은 경우는 범위가 없다.
 */
function changedRanges(content, toolName, toolInput = {}) {
  if (toolName === 'Write' || toolInput.content !== undefined) return [[0, content.length]];
  const edits = Array.isArray(toolInput.edits) ? toolInput.edits : [toolInput];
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

/** <tag>...</tag> 블록 목록 */
function blocks(content, tag) {
  const out = [];
  const re = new RegExp(`<${tag}>([\\s\\S]*?)</${tag}>`, 'g');
  let m;
  while ((m = re.exec(content)) !== null) out.push({ start: m.index, end: m.index + m[0].length, body: m[1] });
  return out;
}

const overlaps = (b, ranges) => ranges.some(([s, e]) => s < b.end && e > b.start);
const val = (body, tag) => {
  const m = new RegExp(`<${tag}>\\s*([^<]*?)\\s*</${tag}>`).exec(body);
  return m ? m[1] : undefined;
};
const isTrue = (body, tag) => val(body, tag) === 'true';
const lineOf = (content, idx) => content.slice(0, idx).split('\n').length;

/**
 * @param {string} filePath
 * @param {string} content  저장된 파일 전체
 * @param {Array<[number, number]>} ranges  changedRanges() 결과
 * @param {{ mode?: 'write'|'edit', privileged?: string[], allowProfilePermissions?: boolean }} [opts]
 * @returns {{ errors: string[], warnings: string[], kind: string|null }}
 */
function analyzeMetadata(filePath, content, ranges, opts = {}) {
  const errors = [];
  const warnings = [];
  const kind = kindOf(filePath);
  if (!kind || !ranges.length) return { errors, warnings, kind };
  const name = apiNameOf(filePath);
  const mode = opts.mode || 'edit';
  const privileged = (opts.privileged || []).map((s) => String(s).toLowerCase());

  if (kind === 'profile') {
    const target = opts.allowProfilePermissions ? warnings : errors;
    const objs = blocks(content, 'objectPermissions')
      .filter((b) => overlaps(b, ranges))
      .filter((b) => ['allowRead', 'allowCreate', 'allowEdit', 'allowDelete', 'viewAllRecords', 'modifyAllRecords'].some((t) => isTrue(b.body, t)))
      .map((b) => val(b.body, 'object'));
    if (objs.length) {
      target.push(
        `Profile ${name}에 객체 권한이 추가되었습니다 (${objs.join(', ')}) — CLVS는 객체 권한을 Permission Set으로 준다. 기준 설계 security.md §3–4 의 Permission Set에 넣고 Profile 변경은 되돌리세요.` +
          (opts.allowProfilePermissions ? ' (clvs.json security.allowProfilePermissions=true — 고객사 예외, ADR 근거 확인)' : '')
      );
    }
    const fields = blocks(content, 'fieldPermissions')
      .filter((b) => overlaps(b, ranges))
      .filter((b) => isTrue(b.body, 'readable') || isTrue(b.body, 'editable'))
      .map((b) => val(b.body, 'field'));
    if (fields.length) {
      const shown = fields.slice(0, 5).join(', ') + (fields.length > 5 ? ` 외 ${fields.length - 5}건` : '');
      target.push(`Profile ${name}에 필드 권한이 추가되었습니다 (${shown}) — 필드 권한(FLS)은 Permission Set으로 준다. 기준 설계 security.md §5 를 확인하세요.`);
    }
    const perms = blocks(content, 'userPermissions')
      .filter((b) => overlaps(b, ranges) && isTrue(b.body, 'enabled'))
      .map((b) => val(b.body, 'name'));
    if (perms.length) {
      warnings.push(`Profile ${name}에 시스템 권한이 추가되었습니다 (${perms.join(', ')}) — 라이선스상 Profile에 둬야 하는 권한이 아니면 Permission Set으로 옮기세요.`);
    }
  }

  if (kind === 'permissionset') {
    const enabled = blocks(content, 'userPermissions')
      .filter((b) => overlaps(b, ranges) && isTrue(b.body, 'enabled'))
      .map((b) => val(b.body, 'name'));
    const danger = enabled.filter((p) => PRIVILEGED_USER_PERMS.includes(p));
    const caution = enabled.filter((p) => CAUTION_USER_PERMS.includes(p));
    if (danger.length) {
      if (privileged.includes(name.toLowerCase())) {
        warnings.push(`Permission Set ${name}: 고위험 시스템 권한 ${danger.join(', ')} — clvs.json 에 관리자용 PS로 등록되어 있어 허용한다. 할당 대상이 최소인지 확인하세요.`);
      } else {
        errors.push(
          `Permission Set ${name}에 고위험 시스템 권한(${danger.join(', ')})이 부여되었습니다 — Org 전체 데이터·설정·사용자를 바꿀 수 있는 권한이다. 업무 PS에서는 빼고, 꼭 필요하면 관리자용 PS로 분리해 .claude/clvs.json 의 security.privilegedPermissionSets 에 등록(PL)한 뒤 기준 설계 security.md §3 에 근거를 남기세요.`
        );
      }
    }
    if (caution.length) {
      warnings.push(`Permission Set ${name}: 주의 권한 ${caution.join(', ')} — 기준 설계 security.md §3 에 이 권한이 필요한 근거(대상 사용자, REQ)가 있는지 확인하세요.`);
    }
    const all = blocks(content, 'objectPermissions')
      .filter((b) => overlaps(b, ranges) && (isTrue(b.body, 'viewAllRecords') || isTrue(b.body, 'modifyAllRecords')))
      .map((b) => `${val(b.body, 'object')}(${isTrue(b.body, 'modifyAllRecords') ? 'Modify All' : 'View All'})`);
    if (all.length) {
      warnings.push(`Permission Set ${name}: ${all.join(', ')} — 공유 설정(OWD·Sharing Rule)을 무시하고 전체 레코드에 접근한다. 기준 설계 security.md §4 의 VA/MA 표기와 사유를 확인하세요.`);
    }
  }

  if (kind === 'object') {
    for (const tag of ['sharingModel', 'externalSharingModel']) {
      for (const b of blocks(content, tag).filter((x) => overlaps(x, ranges))) {
        const v = b.body.trim();
        const label = tag === 'sharingModel' ? 'OWD(내부)' : 'OWD(외부)';
        if (mode === 'edit') {
          warnings.push(`${name}: ${label} 를 ${v} 로 바꿨습니다 (${lineOf(content, b.start)}행) — OWD 변경은 공유 재계산이 일어나고 되돌리기 어렵다. 기준 설계 security.md §1 과 ADR 근거를 확인하세요.`);
        } else if (PUBLIC_RW.includes(v)) {
          warnings.push(`${name}: ${label} 가 ${v}(Public Read/Write) 입니다 — 기준 설계 security.md §1 의 값과 같은지 확인하세요. 기본은 필요한 만큼만 연다(Private / Public Read Only).`);
        }
      }
    }
  }

  if (kind === 'sharingRules') {
    const ruleTags = ['sharingCriteriaRules', 'sharingOwnerRules', 'sharingGuestRules'];
    for (const tag of ruleTags) {
      for (const b of blocks(content, tag).filter((x) => overlaps(x, ranges))) {
        const rule = val(b.body, 'fullName') || '(이름 없음)';
        const access = val(b.body, 'accessLevel');
        if (tag === 'sharingGuestRules' || /<guestUser>/.test(b.body)) {
          warnings.push(`Sharing Rule ${name}.${rule}: Guest 사용자 대상 공유 — 인증 없는 사용자에게 레코드가 열린다. 조건을 최소로 하고 Read Only인지 확인하세요 (Guest는 Read Only만 가능).`);
        } else if (/<allInternalUsers\s*\/>|<allInternalUsers>/.test(b.body)) {
          warnings.push(`Sharing Rule ${name}.${rule}: 전체 내부 사용자 대상 ${access || ''} 공유 — OWD를 사실상 여는 효과다. 기준 설계 security.md §6 의 대상(그룹·Role)과 같은지 확인하세요.`);
        } else if (/<allCustomerPortalUsers|<allPartnerUsers/.test(b.body)) {
          warnings.push(`Sharing Rule ${name}.${rule}: 전체 포털·파트너 사용자 대상 공유 — 외부 사용자 범위를 확인하세요.`);
        }
      }
    }
  }

  return { errors, warnings, kind };
}

function buildOutput(fileName, result, { warningsEnabled = true } = {}) {
  const warnings = warningsEnabled ? result.warnings : [];
  if (!result.errors.length && !warnings.length) return null;
  const out = {};
  if (result.errors.length) {
    out.decision = 'block';
    out.reason =
      `[CLVS] ${fileName} 보안 표준 점검 결과 수정 필요 ${result.errors.length}건 — 수정 후 계속 진행하세요 (clvs-security-standards 참고).\n` +
      result.errors.map((s) => `- ${s}`).join('\n');
  }
  if (warnings.length) {
    out.hookSpecificOutput = {
      hookEventName: 'PostToolUse',
      additionalContext:
        `[CLVS] ${fileName} 보안 확인 권장 ${warnings.length}건 (작업은 계속할 수 있다. 근거가 없으면 사용자에게 알린다):\n` + warnings.map((s) => `- ${s}`).join('\n'),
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
  const raw = c.readJson(path.join(dir, '.claude', 'clvs.json')) || {};
  const hooks = raw.hooks || {};
  const security = raw.security || {};
  if (hooks.metadataCheck === false) return;

  const content = fs.readFileSync(filePath, 'utf8');
  const mode = input.tool_name === 'Write' || ti.content !== undefined ? 'write' : 'edit';
  const ranges = changedRanges(content, input.tool_name, ti);
  const result = analyzeMetadata(filePath, content, ranges, {
    mode,
    privileged: security.privilegedPermissionSets || [],
    allowProfilePermissions: security.allowProfilePermissions === true,
  });
  const out = buildOutput(path.basename(filePath), result, { warningsEnabled: hooks.metadataWarnings !== false });
  if (out) process.stdout.write(JSON.stringify(out));
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    process.stderr.write(`[CLVS check-metadata-edit] ${e && e.stack ? e.stack : e}\n`);
    process.exit(1);
  }
}

module.exports = { analyzeMetadata, changedRanges, buildOutput, kindOf, PRIVILEGED_USER_PERMS, CAUTION_USER_PERMS };
