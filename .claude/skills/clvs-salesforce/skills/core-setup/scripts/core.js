#!/usr/bin/env node
'use strict';
// CLVS Core 점검·설치 스크립트 (core-setup skill 이 실행한다). 외부 의존성 없이 Node.js 20+ 표준 모듈만 쓴다.
//
// 사용 (SFDX 프로젝트 루트에서):
//   node .claude/skills/clvs-salesforce/skills/core-setup/scripts/core.js status   [--json]
//   node .../core.js install <구성요소...|all> [--force] [--dry-run]
//   node .../core.js names   [구성요소...|all] [--target-org <alias>]   # Org 이름 충돌 확인용 sf 조회 명령
//   node .../core.js deploy  [구성요소...|all] [--target-org <alias>]   # 배포·테스트 명령
// 공통 옵션: --project <SFDX 프로젝트 루트> (기본: 현재 폴더), --target <소스 폴더> (기본: force-app/main/default)
//
// 원칙
//   - 파일은 이 스크립트로만 복사한다 (Claude 가 코드를 다시 타이핑하지 않는다).
//   - 프로젝트에 이미 있는 다른 내용의 파일은 --force 없이는 덮어쓰지 않는다. projectOwned 파일(TestDataFactory 등)은 --force 여도 덮어쓰지 않는다.
//   - 비교는 공백·줄바꿈을 무시한다 (Prettier 포맷, Windows CRLF 차이는 "같음").
//   - Custom Label 은 프로젝트 CustomLabels.labels-meta.xml 에 없는 항목만 추가한다.
//   - 설치 결과를 .claude/clvs.json 의 core 항목({ version, components })에 기록한다.

const fs = require('fs');
const path = require('path');

const SKILL_DIR = path.resolve(__dirname, '..');
const ASSETS = path.join(SKILL_DIR, 'assets');

function loadManifest(assetsDir = ASSETS) {
  const manifest = JSON.parse(fs.readFileSync(path.join(assetsDir, 'manifest.json'), 'utf8'));
  manifest.assetsDir = assetsDir;
  manifest.assetRoot = path.join(assetsDir, ...manifest.sourceRoot.split('/'));
  return manifest;
}

/** 구성요소 id 목록 → requires 를 포함해 manifest 순서로 정렬. 'all' 또는 빈 목록은 전체. */
function resolveComponents(manifest, ids) {
  const byId = new Map(manifest.components.map((c) => [c.id, c]));
  const wanted = !ids || !ids.length || ids.includes('all') ? manifest.components.map((c) => c.id) : ids;
  const unknown = wanted.filter((id) => !byId.has(id));
  if (unknown.length) {
    throw new Error(`알 수 없는 구성요소: ${unknown.join(', ')} (가능: ${manifest.components.map((c) => c.id).join(', ')}, all)`);
  }
  const picked = new Set();
  const visit = (id) => {
    if (picked.has(id)) return;
    picked.add(id);
    for (const dep of byId.get(id).requires || []) visit(dep);
  };
  wanted.forEach(visit);
  return manifest.components.filter((c) => picked.has(c.id));
}

/** 자산 파일 → 프로젝트 파일 상대 경로 (.template 접미사를 뗀다) */
function destOf(manifest, file) {
  const suffix = manifest.templateSuffix || '.template';
  return file.endsWith(suffix) ? file.slice(0, -suffix.length) : file;
}

function readText(file) {
  return fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
}

/** 공백·줄바꿈을 모두 지운 비교용 문자열 */
function squash(text) {
  return text.replace(/\s+/g, '');
}

/** @returns {'missing'|'same'|'different'} */
function compareFile(assetFile, projectFile) {
  if (!fs.existsSync(projectFile)) return 'missing';
  return squash(readText(assetFile)) === squash(readText(projectFile)) ? 'same' : 'different';
}

/** CustomLabels XML 의 <labels> 블록을 fullName 으로 */
function labelBlocks(xml) {
  const out = new Map();
  const re = /[ \t]*<labels>[\s\S]*?<\/labels>\s*?\n?/g;
  let m;
  while ((m = re.exec(xml)) !== null) {
    const name = /<fullName>\s*([^<\s]+)\s*<\/fullName>/.exec(m[0]);
    if (name) out.set(name[1], m[0].replace(/\s+$/, ''));
  }
  return out;
}

function paths(manifest, projectDir, targetDir) {
  const target = path.resolve(projectDir, targetDir || manifest.sourceRoot);
  return {
    target,
    assetLabels: path.join(manifest.assetRoot, ...manifest.labelsFile.split('/')),
    projectLabels: path.join(target, ...manifest.labelsFile.split('/')),
    clvsJson: path.join(projectDir, '.claude', 'clvs.json'),
  };
}

/** 구성요소별 파일·Label 상태 */
function inspect(manifest, projectDir, targetDir, ids) {
  const p = paths(manifest, projectDir, targetDir);
  const assetLabels = labelBlocks(readText(p.assetLabels));
  const projectLabels = fs.existsSync(p.projectLabels) ? labelBlocks(readText(p.projectLabels)) : new Map();
  return resolveComponents(manifest, ids).map((component) => {
    const owned = new Set(component.projectOwned || []);
    const files = component.files.map((file) => {
      const asset = path.join(manifest.assetRoot, ...file.split('/'));
      const dest = destOf(manifest, file);
      const project = path.join(p.target, ...dest.split('/'));
      return { file: dest, asset, project, owned: owned.has(file), state: compareFile(asset, project) };
    });
    const labels = (component.labels || []).map((name) => {
      const mine = assetLabels.get(name);
      if (!mine) throw new Error(`manifest 의 Label ${name} 이 ${manifest.labelsFile} 에 없습니다.`);
      const theirs = projectLabels.get(name);
      const state = !theirs ? 'missing' : squash(theirs) === squash(mine) ? 'same' : 'different';
      return { name, state };
    });
    const all = files.map((f) => f.state).concat(labels.map((l) => l.state));
    const conflicts = files.filter((f) => f.state === 'different' && !f.owned).length + labels.filter((l) => l.state === 'different').length;
    let state;
    if (all.every((s) => s === 'missing')) state = '미설치';
    else if (conflicts) state = '다름';
    else if (all.some((s) => s === 'missing')) state = '일부';
    else state = '설치됨';
    return { id: component.id, title: component.title, summary: component.summary, requires: component.requires || [], state, files, labels };
  });
}

function readClvsJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    return null;
  }
}

/** JSON 직렬화 — 템플릿 clvs.json 과 같은 서식(들여쓰기 2, 스칼라 배열은 한 줄) */
function toJson(value, indent = '') {
  const next = `${indent}  `;
  if (Array.isArray(value)) {
    if (value.every((v) => v === null || typeof v !== 'object')) return `[${value.map((v) => JSON.stringify(v)).join(', ')}]`;
    return `[\n${value.map((v) => `${next}${toJson(v, next)}`).join(',\n')}\n${indent}]`;
  }
  if (value && typeof value === 'object') {
    const keys = Object.keys(value);
    if (!keys.length) return '{}';
    return `{\n${keys.map((k) => `${next}${JSON.stringify(k)}: ${toJson(value[k], next)}`).join(',\n')}\n${indent}}`;
  }
  return JSON.stringify(value);
}

function rel(projectDir, file) {
  return path.relative(projectDir, file).split(path.sep).join('/');
}

// ---------------------------------------------------------------------------- status

function status(manifest, projectDir, opts) {
  const result = inspect(manifest, projectDir, opts.target, []);
  const cfg = readClvsJson(paths(manifest, projectDir, opts.target).clvsJson);
  const recorded = (cfg && cfg.core) || {};
  if (opts.json) {
    return JSON.stringify(
      {
        core: { name: manifest.name, version: manifest.version },
        recorded,
        components: result.map((c) => ({
          ...c,
          files: c.files.map((f) => ({ file: f.file, state: f.state, owned: f.owned, asset: rel(projectDir, f.asset), project: rel(projectDir, f.project) })),
        })),
      },
      null,
      2
    );
  }
  const lines = [];
  lines.push(`${manifest.name} ${manifest.version} — 프로젝트 기록(.claude/clvs.json core): ${recorded.version ? `${recorded.version} [${(recorded.components || []).join(', ')}]` : '없음'}`);
  lines.push('');
  for (const c of result) {
    const count = (s) => c.files.filter((f) => f.state === s).length + c.labels.filter((l) => l.state === s).length;
    const total = c.files.length + c.labels.length;
    lines.push(`- ${c.id.padEnd(15)} ${c.state.padEnd(4)}  같음 ${count('same')}/${total}, 없음 ${count('missing')}, 다름 ${count('different')}${c.requires.length ? `  (필요: ${c.requires.join(', ')})` : ''}`);
    for (const f of c.files.filter((x) => x.state === 'different')) {
      lines.push(`    다름${f.owned ? '(프로젝트 소유)' : ''}: ${f.file}  ← git diff --no-index --ignore-all-space "${rel(projectDir, f.asset)}" "${rel(projectDir, f.project)}"`);
    }
    for (const l of c.labels.filter((x) => x.state === 'different')) {
      lines.push(`    다름: Custom Label ${l.name} (${manifest.labelsFile})`);
    }
  }
  if (recorded.version && recorded.version !== manifest.version) {
    lines.push('');
    lines.push(`플러그인의 Core(${manifest.version})가 프로젝트 기록(${recorded.version})과 다릅니다. "다름" 파일은 diff 를 보고 갱신 여부를 정하세요 (core-setup 갱신 절차).`);
  }
  return lines.join('\n');
}

// ---------------------------------------------------------------------------- install

/** 프로젝트 CustomLabels 에 없는 Label 블록을 추가한 XML (없으면 자산 Label 만으로 새 파일) */
function mergeLabels(projectXml, blocks) {
  if (!blocks.length) return projectXml;
  if (projectXml === null) {
    return `<?xml version="1.0" encoding="UTF-8"?>\n<CustomLabels xmlns="http://soap.sforce.com/2006/04/metadata">\n${blocks.join('\n')}\n</CustomLabels>\n`;
  }
  const eol = /\r\n/.test(projectXml) ? '\r\n' : '\n'; // Windows(CRLF)로 저장된 파일은 CRLF 를 유지한다
  const idx = projectXml.lastIndexOf('</CustomLabels>');
  if (idx < 0) throw new Error('프로젝트 CustomLabels 파일에서 </CustomLabels> 를 찾지 못했습니다.');
  const head = projectXml.slice(0, idx).replace(/\s*$/, eol);
  const added = blocks.join('\n').replace(/\r?\n/g, eol);
  return `${head}${added}${eol}${projectXml.slice(idx)}`;
}

function replaceLabel(projectXml, name, block) {
  const re = new RegExp(`[ \\t]*<labels>(?:(?!</labels>)[\\s\\S])*?<fullName>\\s*${name}\\s*</fullName>[\\s\\S]*?</labels>`);
  return projectXml.replace(re, block);
}

function install(manifest, projectDir, ids, opts) {
  if (!ids.length) throw new Error('설치할 구성요소를 지정하세요 (예: install all, install logger error-handling).');
  const p = paths(manifest, projectDir, opts.target);
  const components = inspect(manifest, projectDir, opts.target, ids);
  const assetLabels = labelBlocks(readText(p.assetLabels));
  const report = { byComponent: {}, overwritten: [], ownedKept: [], blocked: {}, labelsAdded: [], labelsReplaced: [] };

  // 1) 충돌(프로젝트 파일·Label 이 Core 와 다름)이 있는 구성요소는 --force 가 없으면 통째로 건너뛴다.
  //    일부만 복사하면 고객사 기존 클래스와 Core 테스트가 섞여 배포가 깨지기 때문이다. 그 구성요소를 requires 하는 것도 건너뛴다.
  const blocked = new Map();
  for (const c of components) {
    const reasons = c.files.filter((f) => f.state === 'different' && !f.owned).map((f) => f.file)
      .concat(c.labels.filter((l) => l.state === 'different').map((l) => `Custom Label ${l.name}`));
    if (reasons.length && !opts.force) blocked.set(c.id, `프로젝트와 다름: ${reasons.join(', ')}`);
  }
  let changed = true;
  while (changed) {
    changed = false;
    for (const c of components) {
      const dep = !blocked.has(c.id) && c.requires.find((r) => blocked.has(r));
      if (dep) {
        blocked.set(c.id, `필요한 구성요소 ${dep} 를 설치하지 않음`);
        changed = true;
      }
    }
  }
  const targets = components.filter((c) => !blocked.has(c.id));
  for (const [id, reason] of blocked) report.blocked[id] = reason;

  // 2) 파일 복사
  for (const c of targets) {
    const counts = { copied: 0, skipped: 0 };
    report.byComponent[c.id] = counts;
    for (const f of c.files) {
      if (f.state === 'same') {
        counts.skipped++;
      } else if (f.state === 'missing') {
        counts.copied++;
        if (!opts.dryRun) {
          fs.mkdirSync(path.dirname(f.project), { recursive: true });
          fs.copyFileSync(f.asset, f.project);
        }
      } else if (f.owned) {
        report.ownedKept.push(f.file);
      } else {
        report.overwritten.push(f.file); // 여기까지 왔으면 --force
        if (!opts.dryRun) fs.copyFileSync(f.asset, f.project);
      }
    }
  }

  // 3) Custom Label — 여러 구성요소가 같은 Label 을 쓰므로 이름으로 한 번만 처리한다
  const labelStates = new Map();
  for (const c of targets) for (const l of c.labels) labelStates.set(l.name, l.state);
  const toAdd = [...labelStates].filter(([, st]) => st === 'missing').map(([n]) => n);
  const toReplace = [...labelStates].filter(([, st]) => st === 'different').map(([n]) => n);
  let labelsXml = fs.existsSync(p.projectLabels) ? fs.readFileSync(p.projectLabels, 'utf8') : null;
  const before = labelsXml;
  if (toAdd.length) {
    labelsXml = mergeLabels(labelsXml, toAdd.map((n) => assetLabels.get(n)));
    report.labelsAdded.push(...toAdd);
  }
  for (const n of toReplace) {
    labelsXml = replaceLabel(labelsXml, n, assetLabels.get(n)); // 여기까지 왔으면 --force
    report.labelsReplaced.push(n);
  }
  if (!opts.dryRun && labelsXml !== before) {
    fs.mkdirSync(path.dirname(p.projectLabels), { recursive: true });
    fs.writeFileSync(p.projectLabels, labelsXml);
  }

  // 4) .claude/clvs.json core 기록
  const installed = targets.map((c) => c.id);
  let recorded = null;
  const cfg = readClvsJson(p.clvsJson);
  if (cfg) {
    const prev = (cfg.core && cfg.core.components) || [];
    const order = manifest.components.map((c) => c.id);
    const merged = [...new Set(prev.concat(installed))].sort((a, b) => order.indexOf(a) - order.indexOf(b));
    cfg.core = { version: manifest.version, components: merged };
    recorded = cfg.core;
    if (!opts.dryRun && installed.length) fs.writeFileSync(p.clvsJson, `${toJson(cfg)}\n`);
  }
  return { components: components.map((c) => c.id), installed, recorded, clvsJsonFound: !!cfg, report };
}

function formatInstall(manifest, result, opts) {
  const r = result.report;
  const lines = [`${manifest.name} ${manifest.version} ${opts.dryRun ? '설치 계획 (--dry-run, 파일을 바꾸지 않음)' : '설치 결과'} — 대상: ${result.components.join(', ')}`];
  for (const id of result.installed) {
    const counts = r.byComponent[id];
    lines.push(`- ${id}: 복사 ${counts.copied}, 같아서 건너뜀 ${counts.skipped}`);
  }
  for (const [id, reason] of Object.entries(r.blocked)) {
    lines.push(`- ${id}: 건너뜀 — ${reason}`);
  }
  const list = (title, items) => {
    if (items.length) lines.push(`- ${title}: ${items.join(', ')}`);
  };
  list('덮어씀(--force)', r.overwritten);
  list('프로젝트 소유라 유지', r.ownedKept);
  list('Label 추가', r.labelsAdded);
  list('Label 교체(--force)', r.labelsReplaced);
  if (!result.clvsJsonFound) {
    lines.push('- 주의: .claude/clvs.json 이 없어 설치 기록을 남기지 못했습니다.');
  } else if (result.installed.length) {
    lines.push(`- .claude/clvs.json core: ${result.recorded.version} [${result.recorded.components.join(', ')}]${opts.dryRun ? ' (기록 예정)' : ''}`);
  }
  if (Object.keys(r.blocked).length) {
    lines.push('');
    lines.push('건너뛴 구성요소는 status 의 diff 명령으로 차이를 본다. 고객사 기존 구현을 쓰기로 하면 .claude/rules/client-conventions.md 에 적고, Core 로 바꾸기로 하면 install <구성요소> --force.');
  }
  return lines.join('\n');
}

// ---------------------------------------------------------------------------- names / deploy

/** 구성요소 파일 → 메타데이터 이름 목록 { ApexClass: [...], ... } */
function metadataNames(manifest, components) {
  const names = {};
  const add = (type, name) => {
    names[type] = names[type] || [];
    if (!names[type].includes(name)) names[type].push(name);
  };
  for (const c of components) {
    for (const file of c.files) {
      const parts = destOf(manifest, file).split('/');
      const base = parts[parts.length - 1];
      if (parts[0] === 'classes' && base.endsWith('.cls')) add('ApexClass', base.slice(0, -4));
      else if (parts[0] === 'triggers' && base.endsWith('.trigger')) add('ApexTrigger', base.slice(0, -8));
      else if (parts[0] === 'objects' && parts.length === 3) add('CustomObject', parts[1]);
      else if (parts[0] === 'objects' && parts[2] === 'fields') add('CustomField', `${parts[1]}.${base.replace('.field-meta.xml', '')}`);
      else if (parts[0] === 'objects' && parts[2] === 'listViews') add('ListView', `${parts[1]}.${base.replace('.listView-meta.xml', '')}`);
      else if (parts[0] === 'customPermissions') add('CustomPermission', base.replace('.customPermission-meta.xml', ''));
      else if (parts[0] === 'permissionsets') add('PermissionSet', base.replace('.permissionset-meta.xml', ''));
      else if (parts[0] === 'flows') add('Flow', base.replace('.flow-meta.xml', ''));
      else if (parts[0] === 'lwc' && !parts.includes('__tests__')) add('LightningComponentBundle', parts[1]);
    }
    for (const label of c.labels || []) add('CustomLabel', label);
  }
  return names;
}

const inList = (values) => values.map((v) => `'${v}'`).join(', ');

function namesCommands(manifest, ids, targetOrg) {
  const n = metadataNames(manifest, resolveComponents(manifest, ids));
  const org = targetOrg || '<alias>';
  const q = (soql, tooling) => `sf data query -q "${soql}"${tooling ? ' --use-tooling-api' : ''} --target-org ${org} --json`;
  const lines = ['# 1) 같은 이름이 Org 에 있는지 (있으면 core-setup 판단 표를 따른다)'];
  if (n.ApexClass) lines.push(q(`SELECT Name FROM ApexClass WHERE NamespacePrefix = null AND Name IN (${inList(n.ApexClass)})`));
  if (n.ApexTrigger) lines.push(q(`SELECT Name FROM ApexTrigger WHERE NamespacePrefix = null AND Name IN (${inList(n.ApexTrigger)})`));
  if (n.CustomObject) lines.push(q(`SELECT QualifiedApiName FROM EntityDefinition WHERE QualifiedApiName IN (${inList(n.CustomObject)})`));
  if (n.CustomPermission) lines.push(q(`SELECT DeveloperName FROM CustomPermission WHERE NamespacePrefix = null AND DeveloperName IN (${inList(n.CustomPermission)})`));
  if (n.PermissionSet) lines.push(q(`SELECT Name FROM PermissionSet WHERE Name IN (${inList(n.PermissionSet)})`));
  if (n.Flow) lines.push(q(`SELECT ApiName FROM FlowDefinitionView WHERE ApiName IN (${inList(n.Flow)})`));
  if (n.LightningComponentBundle) lines.push(q(`SELECT DeveloperName FROM LightningComponentBundle WHERE NamespacePrefix = null AND DeveloperName IN (${inList(n.LightningComponentBundle)})`, true));
  if (n.CustomLabel) lines.push(q(`SELECT Name FROM ExternalString WHERE NamespacePrefix = null AND Name IN (${inList(n.CustomLabel)})`, true));
  lines.push('# 2) 고객사가 이미 쓰는 공통 프레임워크 (이름이 달라도 같은 역할이면 판단 대상)');
  lines.push(
    q(
      "SELECT Name FROM ApexClass WHERE NamespacePrefix = null AND (Name LIKE '%TriggerHandler%' OR Name LIKE '%Logger%' OR Name LIKE '%Log%Util%' OR Name LIKE '%TestDataFactory%' OR Name LIKE '%TestUtil%' OR Name LIKE 'fflib_%') ORDER BY Name"
    )
  );
  lines.push(`sf package installed list --target-org ${org} --json`);
  return lines.join('\n');
}

function deployCommands(manifest, ids, targetOrg) {
  const n = metadataNames(manifest, resolveComponents(manifest, ids));
  const org = targetOrg || '<비운영 alias>';
  const order = ['CustomObject', 'CustomField', 'ListView', 'CustomLabel', 'CustomPermission', 'ApexClass', 'ApexTrigger', 'Flow', 'LightningComponentBundle', 'PermissionSet'];
  const metadata = order.filter((t) => n[t]).flatMap((t) => n[t].map((name) => `--metadata ${t}:${name}`));
  const tests = (n.ApexClass || []).filter((c) => c.endsWith('Test'));
  const lines = ['# 배포 (비운영 Org)', `sf project deploy start ${metadata.join(' ')} --target-org ${org}`];
  if (tests.length) {
    // 0.15.0: Claude 세션 셸 명령 시간 제한 때문에 비동기로 시작해 Test Run Id 로 결과를 조회한다
    lines.push('# Core 테스트 (비동기 시작 → 출력된 Test Run Id 로 결과 조회)');
    lines.push(`sf apex run test ${tests.map((t) => `--class-names ${t}`).join(' ')} --code-coverage --result-format human --async --target-org ${org}`);
    lines.push(`sf apex get test --test-run-id <Test Run Id> --code-coverage --result-format human --target-org ${org}`);
  }
  if (n.LightningComponentBundle) {
    lines.push('# LWC Jest');
    lines.push(`npm run test:unit -- ${n.LightningComponentBundle.join(' ')}`);
  }
  return lines.join('\n');
}

// ---------------------------------------------------------------------------- CLI

function parseArgs(argv) {
  const opts = { args: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--json') opts.json = true;
    else if (a === '--force') opts.force = true;
    else if (a === '--dry-run') opts.dryRun = true;
    else if (a === '--project') opts.project = argv[++i];
    else if (a === '--target') opts.target = argv[++i];
    else if (a === '--target-org' || a === '-o') opts.targetOrg = argv[++i];
    else opts.args.push(a);
  }
  return opts;
}

function main(argv) {
  const opts = parseArgs(argv);
  const [command, ...ids] = opts.args;
  const projectDir = path.resolve(opts.project || process.cwd());
  const manifest = loadManifest();
  if (!command || command === 'help' || command === '--help') {
    process.stdout.write(fs.readFileSync(__filename, 'utf8').split('\n').slice(2, 16).map((l) => l.replace(/^\/\/ ?/, '')).join('\n') + '\n');
    return 0;
  }
  if ((command === 'status' || command === 'install') && !fs.existsSync(path.join(projectDir, 'sfdx-project.json'))) {
    throw new Error(`${projectDir} 에 sfdx-project.json 이 없습니다. SFDX 프로젝트 루트에서 실행하세요.`);
  }
  if (command === 'status') {
    process.stdout.write(`${status(manifest, projectDir, opts)}\n`);
    return 0;
  }
  if (command === 'install') {
    const result = install(manifest, projectDir, ids, opts);
    process.stdout.write(`${formatInstall(manifest, result, opts)}\n`);
    if (!opts.dryRun && result.installed.length) process.stdout.write(`\n다음 단계:\n${deployCommands(manifest, result.installed, opts.targetOrg)}\n`);
    return Object.keys(result.report.blocked).length ? 2 : 0;
  }
  if (command === 'names') {
    process.stdout.write(`${namesCommands(manifest, ids, opts.targetOrg)}\n`);
    return 0;
  }
  if (command === 'deploy') {
    process.stdout.write(`${deployCommands(manifest, ids, opts.targetOrg)}\n`);
    return 0;
  }
  throw new Error(`알 수 없는 명령: ${command} (status | install | names | deploy)`);
}

if (require.main === module) {
  // head 등으로 출력을 잘라 읽어도 오류를 내지 않는다
  process.stdout.on('error', (e) => {
    if (e.code === 'EPIPE') process.exit(process.exitCode || 0);
  });
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (e) {
    process.stderr.write(`[CLVS core] ${e.message}\n`);
    process.exitCode = 1;
  }
}

module.exports = { loadManifest, resolveComponents, inspect, install, status, metadataNames, namesCommands, deployCommands, labelBlocks, mergeLabels, destOf, main };
