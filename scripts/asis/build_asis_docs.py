"""운영 Org retrieve 소스(force-app/main/default)에서 AS-IS 산출물 md 를 만든다.

기존 구축분(하네스 도입 전)의 최종 산출물용이다. 양식은 하네스 기준 설계(design-doc baseline 템플릿)를 따르고
`출처 REQ` 는 "AS-IS", `상태` 는 "운영"(비활성 구성요소는 "비활성")으로 채운다.

만드는 파일 (docs/as-is/):
  01_객체정의서.md        객체 목록 · 관계(ERD)
  02_필드정의서.md        객체별 필드 · Record Type·화면 · Validation Rule · Picklist 값 집합
  04_권한공유정의서.md    OWD · Permission Set · 객체 권한 · 필드 권한 · Sharing Rule · system mode 범위
  05_프로그램목록.md      Apex · Trigger · Flow · LWC · Aura · Visualforce · 화면 구성 · 기타 설정

03_자동화정의서.md 와 연동 정의서(docs/design/interfaces/IF-ERP-*.md)는 코드를 읽고 사람이(Claude) 쓴다.

사용: python scripts/asis/build_asis_docs.py
"""

import json
import re
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "force-app" / "main" / "default"
OUT = ROOT / "docs" / "as-is"
NS = "{http://soap.sforce.com/2006/04/metadata}"

BASIS = "기준: 운영 Org 소스 retrieve (2026-12-08, 커밋 28db868). `scripts/asis/build_asis_docs.py` 로 생성 — 직접 고치지 말고 스크립트를 다시 실행한다."

# 표준 객체·필드의 Label·유형·길이. 소스 XML 에 없어서 비운영 Org describe 결과(fetch_std_fields.py)로 채운다.
STD_FIELDS_FILE = Path(__file__).resolve().parent / "std_fields.json"
STD = json.loads(STD_FIELDS_FILE.read_text(encoding="utf-8")) if STD_FIELDS_FILE.exists() else {"objects": {}}
STD_BASIS = f"표준 객체·필드 Label·유형·길이: {STD.get('org', '')} describe ({STD.get('date', '')}, `scripts/asis/std_fields.json`)" if STD["objects"] else ""
# describe 를 다른 객체로 대신한 것 (fetch_std_fields.py DESCRIBE_AS). 객체 Label 은 아래 값을 쓴다.
STD_OBJECT_LABEL_KEEP = {"Activity"}

DESCRIBE_TYPES = {
    "string": "Text",
    "textarea": "Text Area",
    "picklist": "Picklist",
    "multipicklist": "MultiselectPicklist",
    "combobox": "Picklist (Combobox)",
    "reference": "Lookup",
    "boolean": "Checkbox",
    "currency": "Currency",
    "double": "Number",
    "int": "Number",
    "long": "Number",
    "percent": "Percent",
    "date": "Date",
    "datetime": "DateTime",
    "time": "Time",
    "phone": "Phone",
    "email": "Email",
    "url": "Url",
    "address": "Address",
    "location": "Location",
    "id": "Id",
    "encryptedstring": "Text (Encrypted)",
    "base64": "Base64",
}


# Tooling FieldDefinition DataType(한국어 화면 표기) → 영문 유형
TOOLING_TYPES = {
    "텍스트": "Text",
    "텍스트 영역": "Text Area",
    "긴 텍스트 영역": "Long Text Area",
    "선택 목록": "Picklist",
    "선택 목록(다중 선택)": "MultiselectPicklist",
    "확인란": "Checkbox",
    "전화": "Phone",
    "이메일": "Email",
    "날짜": "Date",
    "날짜/시간": "DateTime",
    "통화": "Currency",
    "숫자": "Number",
    "백분율": "Percent",
    "주소": "Address",
    "URL": "Url",
    "조회": "Lookup",
}
# Lookup 대상 객체 Label → API Name (Tooling DataType 에는 Label 만 나온다)
TOOLING_REFERENCES = {
    "위치": "Location",
    "업무 시간": "BusinessHours",
    "캠페인": "Campaign",
    "IDE 작업 영역": "IDEWorkspace",
    "소셜 게시물": "SocialPost",
    "Chat 기록": "LiveChatTranscript",
    "이메일 메시지": "EmailMessage",
    "메시징 세션": "MessagingSession",
}


def std_field(obj, name):
    return STD["objects"].get(obj, {}).get("fields", {}).get(name)


def apply_std(obj, f):
    """표준 필드의 빈 Label·유형·길이를 describe 결과로 채운다. 소스에 값이 있으면 소스를 따른다."""
    s = std_field(obj, f["name"])
    if s is None:
        return
    if not f["label"]:
        f["label"] = s["label"]
    if "datatype" in s:
        # Tooling FieldDefinition 으로 받은 필드: DataType 이 조회 사용자 언어의 화면 표기("텍스트(40)")다.
        # 다른 행과 같게 영문 유형 + 길이 칸으로 나눈다.
        m = re.fullmatch(r"(.+?)(?:\((.*)\))?", s["datatype"])
        kind, arg = m.group(1).strip(), (m.group(2) or "").strip()
        ty = TOOLING_TYPES.get(kind, kind)
        if not f["type"]:
            f["type"] = ty
        if ty == "Lookup" and not f["reference_to"]:
            f["std_reference_to"] = ", ".join(TOOLING_REFERENCES.get(x.strip(), x.strip()) for x in arg.split(","))
        if ty != "Lookup" and arg and not (f["length"] or f["precision"]):
            if "," in arg:
                f["precision"], f["scale"] = (x.strip() for x in arg.split(",", 1))
            else:
                f["length"] = arg
        return
    if not f["type"]:
        ty = DESCRIBE_TYPES.get(s["type"], s["type"])
        if s["type"] == "textarea" and s["length"] > 255:
            ty = "Long Text Area"
        f["type"] = ty
    if s["type"] == "reference" and not f["reference_to"]:
        # 필드정의서 유형 칸에만 쓴다. 객체정의서 "주요 관계"는 소스에 대상이 적힌 관계만 둔다 (OwnerId·WhatId 같은 표준 관계 제외).
        f["std_reference_to"] = ", ".join(s["referenceTo"])
    if not (f["length"] or f["precision"]):
        if s["type"] in ("currency", "double", "percent") and s["precision"]:
            f["precision"], f["scale"] = str(s["precision"]), str(s["scale"])
        elif s["type"] in ("string", "textarea", "picklist", "multipicklist", "combobox", "phone", "email", "url", "encryptedstring") and s["length"]:
            f["length"] = str(s["length"])


# 표준 객체 Label. std_fields.json 이 있으면 Org describe 값을 쓰고, 없을 때만 아래 값(Salesforce 한국어 기본 Label)을 쓴다.
STD_OBJECT_LABELS = {
    "Account": "거래처",
    "Case": "Repair/AS",
    "Asset": "Seal List",
    "AccountContactRelation": "거래처 연락처 관계",
    "Activity": "활동",
    "Contact": "연락처",
    "Event": "이벤트",
    "Lead": "리드",
    "Opportunity": "기회",
    "OpportunityContactRole": "기회 연락처 역할",
    "OpportunityLineItem": "기회 제품",
    "Order": "주문",
    "Pricebook2": "가격 목록",
    "Product2": "제품",
    "Quote": "견적",
    "QuoteLineItem": "견적 품목",
    "Task": "작업",
    "User": "사용자",
}

# 머리말 주석(파일설명)이 없거나 다른 클래스에서 복사된 채 남은 클래스의 설명. 코드(메서드·조회 객체)를 보고 적었다.
CLASS_DESC_OVERRIDES = {
    "Batch_MigrateQuoteFiles": "견적(Quote) 첨부파일(ContentDocumentLink) 이관 Batch",
    "Batch_PerformanceDelete": "실적(Performance__c) 삭제 Batch",
    "Client_Case": "Repair/AS(Case) ERP 전송 공통 클래스 (IF-ERP-005)",
    "Client_Case_Remark": "Case Remark ERP 전송 공통 클래스 (IF-ERP-007)",
    "Ctr_ContactManagement": "연락처 생성 화면 Controller",
    "Ctr_CopyQuoteToOpportunity": "견적 → 기회 동기화(가격 목록 할당·동기화 견적 전환) Controller",
    "Ctr_CreateReport": "일일보고 대상 활동(Task)으로 보고서(Report__c) 내용 생성 (Flow Invocable)",
    "Ctr_DuplicateRecord": "기회·견적(견적제품·상세 포함) 복제 Controller",
    "Ctr_FileManager": "레코드 파일 관리(FileUpload__c·파일 메타데이터 조회, 업로드) Controller",
    "Ctr_QuoteLineDetail": "견적제품 상세(QuoteLineDetail__c) 조회 Controller",
    "Ctr_QuotePdfAttachment": "견적서 PDF(VF 렌더링) 생성·파일 저장 Controller",
    "Ctr_QuotePdfInfo": "견적서 PDF Visualforce Controller (출력 옵션 3종)",
    "Ctr_RegisterCompetitorSealV2": "기회 제품으로 경쟁사 Seal(Asset) 등록 Controller",
    "Ctr_ReportPdfInfo": "보고서(Report__c) PDF Visualforce Controller",
    "Ctr_SyncCaseErp": "Repair/AS ERP 전송 Invocable (Flow 호출, IF-ERP-005)",
    "Ctr_UpdateProjectQueueableV2": "Project 데이터를 외부 API로 전송하는 Queueable 클래스 (Update 전용, IF-ERP-014)",
    "Ctr_UpdateSeal": "Seal List(Asset) Upsert API (Inbound, IF-ERP-010)",
    "Lwc_Case": "Repair/AS(Case)·Case Remark 조회·생성·수정 LWC Controller",
    "Lwc_QuoteLineItemList": "견적제품 목록 LWC Controller (승인 화면에서 견적 찾기 포함)",
    "Lwc_RepCustActivityRelatedList": "대표거래처 활동 관련 목록 LWC Controller",
    "Lwc_RepCustRelatedList": "대표거래처 관련 레코드 목록 LWC Controller",
    "Que_CaseErpSync": "Repair/AS ERP 전송 Queueable (IF-ERP-005)",
    "Que_CaseRemarkErpSync": "Case Remark ERP 전송 Queueable Chain·재시도 (IF-ERP-007)",
    "Scheduler_AccessToken": "ERP Access Token 재발급 스케줄러 (IF-ERP-018)",
    "Server_CaseRemark": "Case Remark Upsert API (Inbound, IF-ERP-009)",
    "TriggerHandler": "Trigger Handler 기반 클래스 (loopCount·bypass, 고객사 프레임워크)",
    "TriggerHandler_Account": "거래처 Trigger 핸들러 — ERP 거래처 등록·수정 전송 (IF-ERP-011·012)",
    "TriggerHandler_CaseRemark": "Case Remark Trigger 핸들러",
    "TriggerHandler_Project": "프로젝트 Trigger 핸들러 — ERP 프로젝트 등록·수정 전송 (IF-ERP-013·014)",
    "TriggerHelper_Project": "프로젝트 Trigger 재진입 방지 플래그",
}

OWD_LABELS = {
    "Private": "Private",
    "Read": "Public Read Only",
    "ReadWrite": "Public Read/Write",
    "ReadWriteTransfer": "Public Read/Write/Transfer",
    "ControlledByParent": "Controlled by Parent",
    "ControlledByCampaign": "Controlled by Campaign",
    "FullAccess": "Public Full Access",
    "ReadSelect": "Read Select",
}


# ---------------------------------------------------------------- 공통


def load(path):
    try:
        return ET.parse(path).getroot()
    except ET.ParseError as e:  # 깨진 파일은 건너뛰고 알린다
        print(f"XML 파싱 실패: {path} ({e})", file=sys.stderr)
        return None


def t(el, name, default=""):
    if el is None:
        return default
    x = el.find(NS + name)
    return x.text.strip() if x is not None and x.text else default


def all_(el, name):
    return [] if el is None else el.findall(NS + name)


def cell(v):
    """md 표 셀로 쓸 수 있게 | 와 줄바꿈을 처리한다."""
    if v is None:
        return ""
    s = str(v).replace("\r", "")
    s = s.replace("|", "\\|")
    s = re.sub(r"\n\s*\n+", "\n", s.strip())
    return s.replace("\n", "<br>")


def short(v, n=400):
    s = (v or "").strip()
    return s if len(s) <= n else s[: n - 1] + "…"


def row(*cells):
    return "| " + " | ".join(cell(c) for c in cells) + " |"


def table(header, rows):
    out = [row(*header), "| " + " | ".join("---" for _ in header) + " |"]
    out += [row(*r) for r in rows]
    return out


def code(v):
    return f"`{v}`" if v else ""


def is_custom(name):
    return name.endswith("__c") or name.endswith("__mdt") or name.endswith("__e")


def write(name, lines):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / name).write_text("\n".join(lines).rstrip() + "\n", encoding="utf-8")
    print(f"작성: docs/as-is/{name} ({len(lines)}줄)")


# ---------------------------------------------------------------- 객체·필드 읽기


def read_objects():
    objs = {}
    for d in sorted((SRC / "objects").iterdir()):
        if not d.is_dir():
            continue
        name = d.name
        root = load(d / f"{name}.object-meta.xml") if (d / f"{name}.object-meta.xml").exists() else None
        std_label = "" if name in STD_OBJECT_LABEL_KEEP else STD["objects"].get(name, {}).get("label", "")
        label = t(root, "label") or std_label or STD_OBJECT_LABELS.get(name, "")
        o = {
            "name": name,
            "label": label,
            "custom": is_custom(name),
            "description": t(root, "description"),
            "sharing": t(root, "sharingModel"),
            "ext_sharing": t(root, "externalSharingModel"),
            "setting": t(root, "customSettingsType"),
            "name_field": (t(root.find(NS + "nameField"), "label"), t(root.find(NS + "nameField"), "type")) if root is not None and root.find(NS + "nameField") is not None else None,
            "history": t(root, "enableHistory"),
            "fields": [],
            "record_types": [],
            "validation_rules": [],
            "compact_layouts": [],
            "list_views": 0,
            "business_processes": [],
        }
        for f in sorted((d / "fields").glob("*.field-meta.xml")) if (d / "fields").exists() else []:
            r = load(f)
            if r is not None:
                fld = read_field(r)
                if not is_custom(fld["name"]):
                    apply_std(name, fld)
                o["fields"].append(fld)
        for f in sorted((d / "recordTypes").glob("*.recordType-meta.xml")) if (d / "recordTypes").exists() else []:
            r = load(f)
            if r is not None:
                o["record_types"].append(
                    {
                        "name": t(r, "fullName") or f.name.split(".")[0],
                        "label": t(r, "label"),
                        "active": t(r, "active"),
                        "description": t(r, "description"),
                        "business_process": t(r, "businessProcess"),
                        "picklists": [t(p, "picklist") for p in all_(r, "picklistValues")],
                    }
                )
        for f in sorted((d / "validationRules").glob("*.validationRule-meta.xml")) if (d / "validationRules").exists() else []:
            r = load(f)
            if r is not None:
                o["validation_rules"].append(
                    {
                        "name": t(r, "fullName") or f.name.split(".")[0],
                        "active": t(r, "active"),
                        "description": t(r, "description"),
                        "formula": t(r, "errorConditionFormula"),
                        "message": t(r, "errorMessage"),
                        "field": t(r, "errorDisplayField"),
                    }
                )
        if (d / "compactLayouts").exists():
            o["compact_layouts"] = [f.name.split(".")[0] for f in sorted((d / "compactLayouts").glob("*.xml"))]
        if (d / "listViews").exists():
            o["list_views"] = len(list((d / "listViews").glob("*.xml")))
        if (d / "businessProcesses").exists():
            o["business_processes"] = [f.name.split(".")[0] for f in sorted((d / "businessProcesses").glob("*.xml"))]
        objs[name] = o
    return objs


def read_field(r):
    vs = r.find(NS + "valueSet")
    values, gvs, restricted, controlling = [], "", "", ""
    if vs is not None:
        gvs = t(vs, "valueSetName")
        restricted = t(vs, "restricted")
        controlling = t(vs, "controllingField")
        vd = vs.find(NS + "valueSetDefinition")
        for i, v in enumerate(all_(vd, "value"), 1):
            values.append(
                {
                    "name": t(v, "fullName"),
                    "label": t(v, "label"),
                    "default": t(v, "default"),
                    "active": t(v, "isActive"),
                    "order": i,
                }
            )
    return {
        "name": t(r, "fullName"),
        "label": t(r, "label"),
        "type": t(r, "type"),
        "length": t(r, "length"),
        "precision": t(r, "precision"),
        "scale": t(r, "scale"),
        "visible_lines": t(r, "visibleLines"),
        "required": t(r, "required"),
        "default": t(r, "defaultValue"),
        "unique": t(r, "unique"),
        "case_sensitive": t(r, "caseSensitive"),
        "external_id": t(r, "externalId"),
        "description": t(r, "description"),
        "help": t(r, "inlineHelpText"),
        "formula": t(r, "formula"),
        "return_type": t(r, "formulaTreatBlanksAs"),
        "reference_to": t(r, "referenceTo"),
        "relationship": t(r, "relationshipName"),
        "relationship_label": t(r, "relationshipLabel"),
        "delete_constraint": t(r, "deleteConstraint"),
        "summary_op": t(r, "summaryOperation"),
        "summary_field": t(r, "summarizedField"),
        "summary_fk": t(r, "summaryForeignKey"),
        "display_format": t(r, "displayFormat"),
        "track_history": t(r, "trackHistory"),
        "gvs": gvs,
        "restricted": restricted,
        "controlling": controlling,
        "values": values,
    }


def field_type(f):
    ty = f["type"]
    if f["formula"]:
        return f"Formula ({ty})" if ty else "Formula"
    ref = f["reference_to"] or f.get("std_reference_to", "")
    if ty in ("Lookup", "MasterDetail", "Hierarchy") and ref:
        return f"{ty} ({ref})"
    if ty == "Hierarchy":
        return "Hierarchy (User)"
    if ty == "Summary":
        return "Roll-Up Summary"
    if ty in ("Picklist", "MultiselectPicklist") and f["gvs"]:
        return f"{ty} (GVS {f['gvs']})"
    return ty or "—"


def field_size(f):
    ty = f["type"]
    if f["precision"]:
        return f"({f['precision']},{f['scale'] or 0})"
    if f["length"]:
        return f"{f['length']}" + (f" / {f['visible_lines']}줄" if f["visible_lines"] else "")
    if ty == "AutoNumber" and f["display_format"]:
        return f["display_format"]
    return ""


def field_rule(f):
    parts = []
    if f["description"]:
        parts.append(f["description"])
    if f["formula"]:
        parts.append("수식: " + short(f["formula"], 500))
    if f["type"] == "Summary":
        parts.append(f"요약: {f['summary_op'] or ''} {f['summary_field'] or ''} (기준 {f['summary_fk']})".strip())
    if f["relationship"]:
        rel = f"관계명 {f['relationship']}"
        if f["delete_constraint"]:
            rel += f", 삭제 시 {f['delete_constraint']}"
        parts.append(rel)
    if f["controlling"]:
        parts.append(f"종속 Picklist (제어 필드 {f['controlling']})")
    if f["restricted"] == "true":
        parts.append("제한된 Picklist")
    if f["track_history"] == "true":
        parts.append("필드 이력 추적")
    return "\n".join(parts)


# ---------------------------------------------------------------- 01 객체정의서


def build_objects(objs):
    lines = [
        "# 객체 정의서 (AS-IS)",
        "",
        f"> {BASIS}",
        "> 양식: 하네스 기준 설계 `README.md` §1 객체 목록·ERD. 구분은 표준/커스텀, `출처 REQ` 는 AS-IS, `상태` 는 운영이다.",
        "> 소스에 있는 객체만 나온다 (retrieve 범위 밖의 표준 객체·패키지 객체 제외). "
        + (f"표준 객체 Label 은 Org 에 설정된 값이다 — {STD_BASIS}. `Activity` 는 describe 할 수 없어 기본 Label(활동)을 쓴다." if STD_BASIS else "표준 객체 Label 은 Org 에서 바꾼 것(거래처·Repair/AS·Seal List)을 빼면 Salesforce 기본 Label 이다."),
        "",
        "## 1. 객체 목록",
        "",
    ]
    rows = []
    for o in objs.values():
        if o["setting"]:
            kind = f"Custom Setting ({o['setting']})"
        elif o["name"].endswith("__mdt"):
            kind = "Custom Metadata Type"
        elif o["custom"]:
            kind = "커스텀"
        else:
            kind = "표준"
        rels = sorted(
            {
                f"{f['reference_to']} ({'Master-Detail' if f['type'] == 'MasterDetail' else f['type']}, {f['name']})"
                for f in o["fields"]
                if f["type"] in ("Lookup", "MasterDetail") and f["reference_to"]
            }
        )
        custom_cnt = sum(1 for f in o["fields"] if is_custom(f["name"]))
        rows.append(
            (
                o["label"] or "확인 필요",
                code(o["name"]),
                kind,
                o["description"],
                "\n".join(rels),
                f"{len(o['fields'])} (커스텀 {custom_cnt})",
                len(o["record_types"]),
                "—",
                "AS-IS",
                "운영",
            )
        )
    lines += table(
        ["객체", "API Name", "구분", "용도", "주요 관계 (참조 객체, 유형, 필드)", "필드 수 (소스)", "Record Type 수", "예상 건수", "출처 REQ", "상태"],
        rows,
    )
    lines += ["", "> 예상 건수는 레코드 조회를 하지 않았으므로 비워 두었다. 필요하면 비운영 Org 에서 `SELECT COUNT()` 로 채운다.", ""]

    # ERD: 소스 안의 객체끼리의 Master-Detail·Lookup (User 제외)
    lines += ["## 2. ERD (커스텀 객체 중심)", "", "소스 안의 객체끼리 연결된 Lookup·Master-Detail 만 그린다. `User`·`Group` 참조와 표준 객체끼리의 관계는 뺐다.", ""]
    lines += ["```mermaid", "erDiagram"]
    seen = set()
    for o in objs.values():
        for f in o["fields"]:
            ref = f["reference_to"]
            if f["type"] not in ("Lookup", "MasterDetail") or not ref or ref not in objs or ref == "User":
                continue
            if not (o["custom"] or objs[ref]["custom"]):
                continue
            key = (ref, o["name"], f["name"])
            if key in seen:
                continue
            seen.add(key)
            rel = "||--o{" if f["type"] == "MasterDetail" else "|o--o{"
            lines.append(f'  {ref} {rel} {o["name"]} : "{f["name"]}"')
    lines += ["```", ""]
    write("01_객체정의서.md", lines)


# ---------------------------------------------------------------- 02 필드정의서


def read_layouts():
    by_obj = defaultdict(list)
    d = SRC / "layouts"
    for f in sorted(d.glob("*.layout-meta.xml")) if d.exists() else []:
        base = f.name[: -len(".layout-meta.xml")]
        obj, _, lname = base.partition("-")
        by_obj[obj].append(lname.replace("%28", "(").replace("%29", ")"))
    return by_obj


def read_flexipages():
    pages = []
    d = SRC / "flexipages"
    for f in sorted(d.glob("*.flexipage-meta.xml")) if d.exists() else []:
        r = load(f)
        pages.append(
            {
                "name": f.name.split(".")[0],
                "label": t(r, "masterLabel"),
                "type": t(r, "type"),
                "object": t(r, "sobjectType"),
                "description": t(r, "description"),
            }
        )
    return pages


def read_value_sets(folder, value_tag):
    sets = {}
    d = SRC / folder
    for f in sorted(d.glob("*.xml")) if d.exists() else []:
        r = load(f)
        if r is None:
            continue
        vals = []
        for i, v in enumerate(all_(r, value_tag), 1):
            vals.append(
                {
                    "name": t(v, "fullName"),
                    "label": t(v, "label"),
                    "default": t(v, "default"),
                    "active": t(v, "isActive"),
                    "order": i,
                }
            )
        sets[f.name.split(".")[0]] = {"label": t(r, "masterLabel"), "values": vals, "description": t(r, "description")}
    return sets


def build_fields(objs, layouts, flexipages, gvs, svs):
    lines = [
        "# 필드 정의서 (AS-IS)",
        "",
        f"> {BASIS}",
        "> 양식: 하네스 기준 설계 `data-model.md` (Data Model Master). `구분` 은 표준/커스텀, `출처 REQ` 는 AS-IS, `상태` 는 운영(Validation Rule·Record Type 이 꺼져 있으면 비활성)이다.",
        f"> {STD_BASIS}." if STD_BASIS else "",
        "> 소스에 retrieve 된 필드만 나온다. 표준 필드의 Label·유형·길이는 소스에 없어 위 describe 로 채웠다. describe 조회 사용자에게 필드 권한이 없어 받지 못한 표준 필드는 `Label` 을 \"(표준 · 확인 필요)\" 로 두었다.",
        "> 필수: 필드 정의의 필수(Required) 또는 Master-Detail. Page Layout 에서만 필수인 필드는 포함하지 않는다.",
        "",
        "## 목차",
        "",
    ]
    for o in objs.values():
        lines.append(f"- {o['label'] or o['name']} (`{o['name']}`) — 필드 {len(o['fields'])}, Record Type {len(o['record_types'])}, Validation Rule {len(o['validation_rules'])}")
    lines.append("")

    page_by_obj = defaultdict(list)
    for p in flexipages:
        if p["object"]:
            page_by_obj[p["object"]].append(p)

    picklist_rows = []
    for o in objs.values():
        lines += [f"## {o['label'] or o['name']} (`{o['name']}`)", ""]
        if o["description"]:
            lines += [f"> {cell(o['description'])}", ""]
        lines += ["### 필드", ""]
        rows = []
        if o["name_field"]:
            rows.append((o["name_field"][0], code("Name"), o["name_field"][1], "", "Y", "", "", "레코드 이름", "", "표준", "AS-IS", "운영"))
        for f in o["fields"]:
            req = "Y" if f["required"] == "true" or f["type"] == "MasterDetail" else ""
            uq = []
            if f["unique"] == "true":
                uq.append("고유" + (" (대소문자 구분)" if f["case_sensitive"] == "true" else ""))
            if f["external_id"] == "true":
                uq.append("External ID")
            rows.append(
                (
                    f["label"] or "(표준 · 확인 필요)",
                    code(f["name"]),
                    field_type(f),
                    field_size(f),
                    req,
                    short(f["default"], 120),
                    ", ".join(uq),
                    field_rule(f),
                    f["help"],
                    "커스텀" if is_custom(f["name"]) else "표준",
                    "AS-IS",
                    "운영",
                )
            )
            if f["values"]:
                for v in f["values"]:
                    picklist_rows.append(
                        (
                            code(f"{o['name']}.{f['name']}"),
                            code(v["name"]),
                            v["label"],
                            v["order"],
                            "Y" if v["default"] == "true" else "",
                            "비활성" if v["active"] == "false" else "",
                            "AS-IS",
                            "운영",
                        )
                    )
        lines += table(
            ["Label", "API Name", "유형", "길이·정밀도", "필수", "기본값", "고유·External ID", "설명·규칙", "Help Text", "구분", "출처 REQ", "상태"],
            rows,
        )
        lines.append("")

        # Record Type · 화면
        lines += ["### Record Type · 화면", ""]
        if o["record_types"]:
            rt_rows = [
                (
                    code(r["name"]),
                    r["label"],
                    "\n".join(x for x in [r["description"], f"Business Process {r['business_process']}" if r["business_process"] else ""] if x),
                    "확인 필요 (Profile·Layout 할당은 소스에 없음)",
                    "확인 필요",
                    "AS-IS",
                    "운영" if r["active"] != "false" else "비활성",
                )
                for r in o["record_types"]
            ]
            lines += table(["Record Type (DeveloperName)", "Label", "용도", "Page Layout / Lightning Page", "할당 대상 (Permission Set·Profile)", "출처 REQ", "상태"], rt_rows)
        else:
            lines.append("Record Type 없음.")
        lines.append("")
        scr = []
        for lname in layouts.get(o["name"], []):
            scr.append(("Page Layout", lname, ""))
        for p in page_by_obj.get(o["name"], []):
            scr.append((f"Lightning Page ({p['type']})", f"{p['label']} ({p['name']})", p["description"]))
        for c in o["compact_layouts"]:
            scr.append(("Compact Layout", c, ""))
        if o["list_views"]:
            scr.append(("List View", f"{o['list_views']}개", ""))
        if scr:
            lines += table(["화면 유형", "이름", "설명"], scr)
            lines.append("")

        # Validation Rule
        lines += ["### Validation Rule", ""]
        if o["validation_rules"]:
            vr_rows = [
                (
                    code(v["name"]),
                    "\n".join(x for x in [v["description"], "조건: " + short(v["formula"], 600)] if x),
                    v["message"],
                    v["field"] or "페이지 위",
                    "AS-IS",
                    "운영" if v["active"] == "true" else "비활성",
                )
                for v in o["validation_rules"]
            ]
            lines += table(["이름", "조건 요약", "오류 메시지", "오류 위치", "출처 REQ", "상태"], vr_rows)
        else:
            lines.append("Validation Rule 없음.")
        lines.append("")

    # Picklist 값 집합
    lines += ["## Picklist 값 집합", "", "### 필드 정의 값 (객체 필드)", ""]
    lines += table(["객체.필드", "값 API Name", "Label", "순서", "기본", "Record Type 제한·비고", "출처 REQ", "상태"], picklist_rows)
    lines += ["", "### Global Value Set", ""]
    rows = []
    for name, s in gvs.items():
        for v in s["values"]:
            rows.append((code(name), code(v["name"]), v["label"], v["order"], "Y" if v["default"] == "true" else "", "비활성" if v["active"] == "false" else "", "AS-IS", "운영"))
    lines += table(["Global Value Set", "값 API Name", "Label", "순서", "기본", "Record Type 제한·비고", "출처 REQ", "상태"], rows)
    lines += ["", "### Standard Value Set (표준 Picklist)", ""]
    rows = []
    for name, s in svs.items():
        for v in s["values"]:
            rows.append((code(name), code(v["name"]), v["label"] or v["name"], v["order"], "Y" if v["default"] == "true" else "", "", "AS-IS", "운영"))
    lines += table(["Standard Value Set", "값 API Name", "Label", "순서", "기본", "Record Type 제한·비고", "출처 REQ", "상태"], rows)
    lines += ["", "> Record Type 별 Picklist 값 제한은 각 Record Type 메타데이터에 있다. 이 표에는 넣지 않았다 (Record Type 표의 대상 객체에서 확인)."]
    write("02_필드정의서.md", lines)


# ---------------------------------------------------------------- Apex 클래스 정보


def class_info():
    out = []
    d = SRC / "classes"
    for f in sorted(d.glob("*.cls")):
        body = f.read_text(encoding="utf-8", errors="replace")
        meta = load(f.with_name(f.name + "-meta.xml"))
        prefix = body[:8000]
        decl_pos = re.search(r"\bclass\s+\w+", prefix)
        comments = " \n".join(re.findall(r"/\*(.*?)\*/", prefix[: decl_pos.start()] if decl_pos else prefix, re.S))
        desc = ""
        m = re.search(r"파일\s*설명\s*[:：]\s*(.+)", comments)
        if m:
            desc = m.group(1).strip()
        else:
            txt = [re.sub(r"^\s*\*+\s?", "", ln).strip() for ln in comments.splitlines()]
            txt = [
                x
                for x in txt
                if x
                and re.search(r"[A-Za-z가-힣]", x)
                and not re.match(r"^(@|파일명|작성|생성|변경|수정|Copyright|무단|-{3,}|={3,}|\d{4}[-.])", x, re.I)
            ]
            desc = txt[0] if txt else ""
        desc = re.sub(r"[⠀-⣿]+", "", desc).strip()
        if f.stem in CLASS_DESC_OVERRIDES:
            desc = CLASS_DESC_OVERRIDES[f.stem] + " ※"
        decl = re.search(r"^\s*(?:@\w+(?:\([^)]*\))?\s*)*((?:global|public|private)?\s*(?:virtual|abstract|with sharing|without sharing|inherited sharing|\s)*class\s+\w+[^{]*)\{", body, re.M)
        decl_s = re.sub(r"\s+", " ", decl.group(1)) if decl else ""
        is_test = bool(re.search(r"@isTest", body[:3000], re.I))
        sharing = ""
        for s in ("without sharing", "with sharing", "inherited sharing"):
            if s in decl_s:
                sharing = s
                break
        kinds = []
        if is_test:
            kinds.append("Test")
        if "@RestResource" in body:
            kinds.append("REST (Inbound)")
        if re.search(r"implements[^{]*Database\.Batchable", decl_s):
            kinds.append("Batch")
        if re.search(r"implements[^{]*Schedulable", decl_s):
            kinds.append("Schedulable")
        if re.search(r"implements[^{]*Queueable", decl_s):
            kinds.append("Queueable")
        if re.search(r"extends\s+TriggerHandler\b", decl_s) or f.stem.startswith("TriggerHandler_") or f.stem.endswith("TriggerHandler"):
            kinds.append("Trigger Handler")
        if "@AuraEnabled" in body:
            kinds.append("LWC/Aura Controller")
        if "@InvocableMethod" in body:
            kinds.append("Invocable (Flow)")
        if "HttpRequest" in body and not is_test:
            kinds.append("Callout")
        if f.stem.startswith("zz_Clvs_RE_"):
            kinds.append("CLVS Remember")
        out.append(
            {
                "name": f.stem,
                "desc": desc,
                "sharing": sharing,
                "api": t(meta, "apiVersion"),
                "status": t(meta, "status"),
                "lines": body.count("\n") + 1,
                "kinds": kinds,
                "is_test": is_test,
                "decl": decl_s,
            }
        )
    return out


# ---------------------------------------------------------------- 04 권한공유정의서


def build_security(objs, classes):
    lines = [
        "# 권한 · 공유 정의서 (AS-IS)",
        "",
        f"> {BASIS}",
        "> 양식: 하네스 기준 설계 `security.md`. `출처 REQ` 는 AS-IS, `상태` 는 운영이다.",
        "> Profile·Role·Permission Set Group 은 retrieve 범위에 없어 소스로 정리하지 못했다. 현황 수치는 `docs/org/overview.md` (Profile 30, PSG 14, Role 18) 와 `docs/security/2026-12-08_fksm-harness-prod.md` 를 본다.",
        "",
        "## 1. OWD (조직 전체 기본값)",
        "",
    ]
    rows = []
    for o in objs.values():
        if o["setting"] or o["name"].endswith("__mdt"):
            continue
        rows.append(
            (
                code(o["name"]),
                OWD_LABELS.get(o["sharing"], o["sharing"]) or "확인 필요 (소스에 없음)",
                OWD_LABELS.get(o["ext_sharing"], o["ext_sharing"]) or "확인 필요",
                "—",
                "기존",
                "",
                "AS-IS",
                "운영",
            )
        )
    lines += table(["객체", "내부", "외부", "Grant Access Using Hierarchies", "변경 여부", "근거", "출처 REQ", "상태"], rows)
    lines += ["", "> 표준 객체 중 소스에 OWD 가 없는 것은 `docs/org/overview.md` \"공유 · 권한 모델\" 의 조사 값을 본다.", ""]

    lines += ["## 2. Role 계층", "", "소스에 없음 (Role 18개 — `docs/org/overview.md`). Role 계층도는 Setup 에서 확인해 덧붙인다.", ""]

    # Permission Set
    psets = []
    d = SRC / "permissionsets"
    for f in sorted(d.glob("*.permissionset-meta.xml")) if d.exists() else []:
        r = load(f)
        name = f.name.split(".")[0]
        psets.append(
            {
                "name": name,
                "label": t(r, "label"),
                "description": t(r, "description"),
                "license": t(r, "license"),
                "user_perms": [t(p, "name") for p in all_(r, "userPermissions") if t(p, "enabled") == "true"],
                "custom_perms": [t(p, "name") for p in all_(r, "customPermissions") if t(p, "enabled") == "true"],
                "objects": {
                    t(p, "object"): p for p in all_(r, "objectPermissions")
                },
                "fields": [(t(p, "field"), t(p, "readable"), t(p, "editable")) for p in all_(r, "fieldPermissions")],
                "classes": [t(p, "apexClass") for p in all_(r, "classAccesses") if t(p, "enabled") == "true"],
                "pages": [t(p, "apexPage") for p in all_(r, "pageAccesses") if t(p, "enabled") == "true"],
                "tabs": [f"{t(p, 'tab')}({t(p, 'visibility')})" for p in all_(r, "tabSettings")],
                "apps": [t(p, "application") for p in all_(r, "applicationVisibilities") if t(p, "visible") == "true"],
            }
        )
    lines += ["## 3. Permission Set · Permission Set Group", ""]
    rows = []
    for p in psets:
        sysp = ", ".join(p["user_perms"])
        cp = ", ".join(p["custom_perms"])
        rows.append(
            (
                code(p["name"]),
                p["label"],
                "\n".join(x for x in [p["description"], f"License {p['license']}" if p["license"] else ""] if x) or "확인 필요",
                "",
                "\n".join(x for x in [f"시스템 권한: {sysp}" if sysp else "", f"Custom Permission: {cp}" if cp else ""] if x),
                f"객체 {len(p['objects'])} · 필드 {len(p['fields'])} · Apex 클래스 {len(p['classes'])} · VF {len(p['pages'])} · 탭 {len(p['tabs'])} · 앱 {len(p['apps'])}",
                "AS-IS",
                "운영",
            )
        )
    lines += table(["API Name", "Label", "대상 사용자·용도", "포함 Permission Set (PSG만)", "시스템 권한·Custom Permission", "부여 범위 (소스)", "출처 REQ", "상태"], rows)
    lines.append("")

    # Custom Permission
    cps = []
    d = SRC / "customPermissions"
    for f in sorted(d.glob("*.xml")) if d.exists() else []:
        r = load(f)
        cps.append((code(f.name.split(".")[0]), t(r, "label"), t(r, "description"), "AS-IS", "운영"))
    if cps:
        lines += ["### Custom Permission", ""] + table(["API Name", "Label", "설명", "출처 REQ", "상태"], cps) + [""]

    # 객체 권한 매트릭스
    lines += ["## 4. 객체 권한 매트릭스", "", "표기: R 읽기 · C 생성 · E 편집 · D 삭제 · VA View All · MA Modify All · 빈칸 권한 없음. 객체 권한이 있는 Permission Set 만 열로 둔다.", ""]
    ps_obj = [p for p in psets if p["objects"]]
    all_objs = sorted({o for p in ps_obj for o in p["objects"]})

    def flags(el):
        m = [("allowRead", "R"), ("allowCreate", "C"), ("allowEdit", "E"), ("allowDelete", "D"), ("viewAllRecords", "VA"), ("modifyAllRecords", "MA")]
        s = [k for tag, k in m if t(el, tag) == "true"]
        return "".join(x for x in s if len(x) == 1) + (" " + " ".join(x for x in s if len(x) == 2) if any(len(x) == 2 for x in s) else "")

    biz = [o for o in all_objs if o in objs]
    rows = [[code(o)] + [flags(p["objects"].get(o)) if o in p["objects"] else "" for p in ps_obj] for o in biz]
    lines += table(["객체"] + [code(p["name"]) for p in ps_obj], rows)
    lines.append("")
    others = [o for o in all_objs if o not in objs]
    if others:
        lines += ["업무 객체(소스의 객체) 밖의 표준·시스템 객체 권한:", ""]
        for p in ps_obj:
            rest = [o for o in others if o in p["objects"]]
            if not rest:
                continue
            dist = defaultdict(int)
            for o in rest:
                dist[flags(p["objects"][o])] += 1
            lines.append(f"- `{p['name']}`: {len(rest)}개 객체 — " + ", ".join(f"{k or '없음'} {v}개" for k, v in sorted(dist.items(), key=lambda x: -x[1])))
        lines.append("")

    # 필드 권한 — 읽기 전용·권한 없음만
    lines += ["## 5. 필드 권한 (기본과 다른 필드만)", "", "객체 권한은 편집인데 필드는 읽기 전용이거나, 필드 권한이 없는 경우만 적는다. 같은 객체는 한 행에 모았다.", ""]
    rows = []
    for p in psets:
        by = defaultdict(lambda: {"ro": [], "none": []})
        for fld, rd, ed in p["fields"]:
            obj, _, fn = fld.partition(".")
            if rd == "true" and ed != "true":
                op = p["objects"].get(obj)
                if op is not None and t(op, "allowEdit") == "true":
                    by[obj]["ro"].append(fn)
            elif rd != "true":
                by[obj]["none"].append(fn)
        for obj in sorted(by):
            if by[obj]["ro"]:
                rows.append((code(obj), code(p["name"]) + " 읽기 전용", ", ".join(sorted(by[obj]["ro"])), "확인 필요", "AS-IS", "운영"))
            if by[obj]["none"]:
                rows.append((code(obj), code(p["name"]) + " 권한 없음", ", ".join(sorted(by[obj]["none"])), "확인 필요", "AS-IS", "운영"))
    if rows:
        lines += table(["객체", "Permission Set별 권한", "필드", "사유", "출처 REQ", "상태"], rows)
    else:
        lines.append("기본과 다른 필드 권한 없음.")
    lines.append("")

    # Apex 클래스 접근
    lines += ["### Apex 클래스 · Visualforce 접근 (Permission Set)", ""]
    rows = [(code(p["name"]), ", ".join(p["classes"]), ", ".join(p["pages"])) for p in psets if p["classes"] or p["pages"]]
    lines += table(["Permission Set", "Apex 클래스", "Visualforce"], rows) if rows else [
        "Permission Set 으로 준 Apex 클래스·Visualforce 접근이 없다. Inbound Apex REST(`Ctr_UpdateCase` 등)와 화면 Controller 클래스 접근은 Profile 로 준 것으로 보인다 — Profile 은 retrieve 범위 밖이라 확인 필요."
    ]
    lines.append("")

    # Sharing Rule
    lines += ["## 6. Sharing Rule · Team · 수동 공유", ""]
    rows = []
    d = SRC / "sharingRules"
    for f in sorted(d.glob("*.sharingRules-meta.xml")) if d.exists() else []:
        r = load(f)
        obj = f.name.split(".")[0]
        for kind, label in (("sharingCriteriaRules", "Criteria-based"), ("sharingOwnerRules", "Owner-based"), ("sharingGuestRules", "Guest")):
            for s in all_(r, kind):
                shared_to = s.find(NS + "sharedTo")
                to = ", ".join(f"{c.tag.replace(NS, '')}: {c.text}" for c in shared_to) if shared_to is not None else ""
                cond = ""
                if kind == "sharingCriteriaRules":
                    items = [f"{t(c, 'field')} {t(c, 'operation')} {t(c, 'value')}" for c in all_(s, "criteriaItems")]
                    cond = " AND ".join(items) or t(s, "booleanFilter")
                else:
                    sf = s.find(NS + "sharedFrom")
                    cond = "소유자: " + ", ".join(f"{c.tag.replace(NS, '')}: {c.text}" for c in sf) if sf is not None else ""
                rows.append((code(obj), f"{t(s, 'label')} ({t(s, 'fullName')})", label, cond, to, t(s, "accessLevel"), "AS-IS", "운영"))
    lines += table(["객체", "이름 (API)", "유형", "조건", "공유 대상", "권한", "출처 REQ", "상태"], rows) if rows else ["Sharing Rule 없음."]
    lines += ["", "> Account·Opportunity Team, Apex Managed Sharing 사용 여부는 소스로 확인하지 않았다 (확인 필요).", ""]

    # System mode 범위
    lines += [
        "## 7. System mode 사용 범위",
        "",
        "테스트 클래스를 뺀 Apex 클래스의 공유 선언이다. `without sharing` 과 선언 없음(호출한 쪽 공유를 따르고, 진입점이면 system 공유)이 사용자 공유를 넘을 수 있는 범위다.",
        "모든 클래스가 API 67.0 미만이라 SOQL·DML 은 기본 system mode(CRUD·FLS 미적용)로 실행된다 (`docs/org/overview.md` 플랫폼 점검).",
        "",
    ]
    nt = [c for c in classes if not c["is_test"]]
    counts = defaultdict(int)
    for c in nt:
        counts[c["sharing"] or "선언 없음"] += 1
    lines += table(["공유 선언", "클래스 수"], sorted(counts.items(), key=lambda x: -x[1]))
    lines.append("")
    rows = [(code(c["name"]), c["sharing"] or "선언 없음", ", ".join(c["kinds"]), c["desc"], "확인 필요", "AS-IS", "운영") for c in nt if c["sharing"] in ("without sharing", "")]
    lines += table(["클래스·처리", "방식", "유형", "설명", "사유", "출처 REQ", "상태"], rows)
    write("04_권한공유정의서.md", lines)


# ---------------------------------------------------------------- 05 프로그램목록


def build_programs(objs, classes, flexipages):
    lines = [
        "# 프로그램 목록 (AS-IS)",
        "",
        f"> {BASIS}",
        "> 하네스에 프로그램 목록 양식은 없다. 기준 설계 표 형식(이름·유형·설명·출처 REQ·상태)에 맞춰 만들었다. 설명은 클래스 머리말 주석(`파일설명`)에서 가져왔다. 머리말이 없거나 다른 클래스에서 복사된 채 남은 클래스는 코드를 보고 보정했고 끝에 ※ 를 붙였다. CLVS Remember(`zz_Clvs_RE_*`)·테스트 클래스는 보정하지 않았다.",
        "",
        "## 요약",
        "",
    ]
    nt = [c for c in classes if not c["is_test"]]
    summary = []

    # Trigger
    trig = []
    d = SRC / "triggers"
    for f in sorted(d.glob("*.trigger")):
        body = f.read_text(encoding="utf-8", errors="replace")
        m = re.search(r"trigger\s+(\w+)\s+on\s+(\w+)\s*\(([^)]*)\)", body)
        meta = load(f.with_name(f.name + "-meta.xml"))
        handlers = sorted(set(re.findall(r"new\s+(\w*Handler\w*)\s*\(", body)) | set(re.findall(r"\b(\w+Handler\w*)\.\w+\(", body)))
        trig.append(
            (
                code(f.stem),
                code(m.group(2)) if m else "",
                re.sub(r"\s+", " ", m.group(3)).strip() if m else "",
                ", ".join(handlers),
                t(meta, "apiVersion"),
                "AS-IS",
                "운영" if t(meta, "status") == "Active" else (t(meta, "status") or "확인 필요"),
            )
        )

    # Flow
    flows = []
    d = SRC / "flows"
    for f in sorted(d.glob("*.flow-meta.xml")):
        r = load(f)
        start = r.find(NS + "start") if r is not None else None
        body = f.read_text(encoding="utf-8", errors="replace")
        trigger_type = t(start, "triggerType")
        rtt = t(start, "recordTriggerType")
        flows.append(
            (
                code(f.name.split(".")[0]),
                t(r, "label"),
                t(r, "processType") + (f" / {trigger_type}" if trigger_type else "") + (f" ({rtt})" if rtt else ""),
                code(t(start, "object")),
                t(r, "description"),
                "Y" if "<faultConnector>" in body else "",
                t(r, "apiVersion"),
                "AS-IS",
                "운영" if t(r, "status") == "Active" else t(r, "status"),
            )
        )

    # LWC
    lwcs = []
    d = SRC / "lwc"
    for comp in sorted(p for p in d.iterdir() if p.is_dir()) if d.exists() else []:
        meta = load(comp / f"{comp.name}.js-meta.xml") if (comp / f"{comp.name}.js-meta.xml").exists() else None
        targets = [x.text for x in meta.iter(NS + "target")] if meta is not None else []
        apex = set()
        for js in comp.glob("*.js"):
            apex |= set(re.findall(r"@salesforce/apex/([\w.]+)", js.read_text(encoding="utf-8", errors="replace")))
        lwcs.append(
            (
                code(comp.name),
                t(meta, "masterLabel"),
                t(meta, "description"),
                ", ".join(x.replace("lightning__", "") for x in targets),
                "Y" if t(meta, "isExposed") == "true" else "",
                ", ".join(sorted(apex)),
                "AS-IS",
                "운영",
            )
        )

    # Aura
    auras = []
    d = SRC / "aura"
    for comp in sorted(p for p in d.iterdir() if p.is_dir()) if d.exists() else []:
        cmp = next(comp.glob("*.cmp"), None) or next(comp.glob("*.app"), None)
        txt = cmp.read_text(encoding="utf-8", errors="replace") if cmp else ""
        ctrl = re.search(r'controller="([\w.]+)"', txt)
        impl = re.search(r'implements="([^"]+)"', txt)
        auras.append((code(comp.name), ctrl.group(1) if ctrl else "", impl.group(1) if impl else "", "AS-IS", "운영"))

    # VF
    pages = []
    d = SRC / "pages"
    for f in sorted(d.glob("*.page")):
        txt = f.read_text(encoding="utf-8", errors="replace")
        meta = load(f.with_name(f.name + "-meta.xml"))
        ctrl = re.search(r'(?:controller|standardController|extensions)="([^"]+)"', txt)
        render = re.search(r'renderAs="(\w+)"', txt)
        pages.append((code(f.stem), t(meta, "label"), t(meta, "description"), ctrl.group(1) if ctrl else "", render.group(1) if render else "", "AS-IS", "운영"))

    summary = [
        ("Apex 클래스 (테스트 제외)", len(nt)),
        ("Apex 테스트 클래스", len(classes) - len(nt)),
        ("Trigger", len(trig)),
        ("Flow", len(flows)),
        ("LWC", len(lwcs)),
        ("Aura", len(auras)),
        ("Visualforce Page", len(pages)),
    ]
    kinds = defaultdict(int)
    for c in nt:
        for k in c["kinds"] or ["기타"]:
            kinds[k] += 1
    lines += table(["구분", "수"], summary)
    lines += ["", "Apex 클래스 유형별 (한 클래스가 여러 유형에 들 수 있다)", ""]
    lines += table(["유형", "클래스 수"], sorted(kinds.items(), key=lambda x: -x[1]))
    lines.append("")

    lines += ["## 1. Apex 클래스", ""]
    lines += table(
        ["클래스", "유형", "설명", "공유", "API", "줄 수", "출처 REQ", "상태"],
        [(code(c["name"]), ", ".join(c["kinds"]) or "기타", c["desc"], c["sharing"] or "선언 없음", c["api"], c["lines"], "AS-IS", "운영" if c["status"] in ("Active", "") else c["status"]) for c in nt],
    )
    lines += ["", "## 2. Apex 테스트 클래스", ""]
    lines += table(["클래스", "설명", "API", "줄 수"], [(code(c["name"]), c["desc"], c["api"], c["lines"]) for c in classes if c["is_test"]])
    lines += ["", "## 3. Trigger", "", "처리 순서와 Handler 메서드별 처리는 `03_자동화정의서.md` §2 를 본다.", ""]
    lines += table(["Trigger", "객체", "이벤트", "Handler", "API", "출처 REQ", "상태"], trig)
    lines += ["", "## 4. Flow", ""]
    lines += table(["Flow (API)", "Label", "유형 / 시작 조건", "객체", "설명", "Fault Path", "API", "출처 REQ", "상태"], flows)
    lines += ["", "## 5. Lightning Web Component", ""]
    lines += table(["컴포넌트", "Label", "설명", "배치 대상", "노출", "호출 Apex", "출처 REQ", "상태"], lwcs)
    lines += ["", "## 6. Aura Component", ""]
    lines += table(["컴포넌트", "Controller", "implements", "출처 REQ", "상태"], auras)
    lines += ["", "## 7. Visualforce Page", ""]
    lines += table(["페이지", "Label", "설명", "Controller·Extension", "renderAs", "출처 REQ", "상태"], pages)
    lines.append("")

    # 화면 구성
    lines += ["## 8. 화면 구성", "", "### Lightning App", ""]
    rows = []
    d = SRC / "applications"
    for f in sorted(d.glob("*.xml")):
        r = load(f)
        rows.append((code(f.name.split(".")[0]), t(r, "label"), t(r, "description"), t(r, "navType"), ", ".join(x.text for x in all_(r, "tabs") if x.text)))
    lines += table(["앱 (API)", "Label", "설명", "내비게이션", "탭"], rows)
    lines += ["", "### Custom Tab", ""]
    rows = []
    d = SRC / "tabs"
    for f in sorted(d.glob("*.xml")):
        r = load(f)
        target = "객체" if t(r, "customObject") == "true" else ("LWC " + t(r, "lwcComponent") if t(r, "lwcComponent") else ("Lightning Page " + t(r, "flexiPage") if t(r, "flexiPage") else ("VF " + t(r, "page") if t(r, "page") else ("Aura " + t(r, "auraComponent") if t(r, "auraComponent") else ""))))
        rows.append((code(f.name.split(".")[0]), t(r, "label") or "(객체 Label)", target, t(r, "description")))
    lines += table(["탭 (API)", "Label", "대상", "설명"], rows)
    lines += ["", "### Lightning Page (FlexiPage)", ""]
    lines += table(["페이지 (API)", "Label", "유형", "객체", "설명"], [(code(p["name"]), p["label"], p["type"], code(p["object"]), p["description"]) for p in flexipages])
    lines += ["", "### Quick Action", ""]
    rows = []
    d = SRC / "quickActions"
    for f in sorted(d.glob("*.xml")):
        r = load(f)
        base = f.name[: -len(".quickAction-meta.xml")]
        obj, _, name = base.rpartition(".")
        target = t(r, "lightningWebComponent") or t(r, "lightningComponent") or t(r, "flowDefinition") or t(r, "page") or t(r, "targetObject")
        rows.append((code(obj) if obj else "(글로벌)", code(name), t(r, "label"), t(r, "type"), target, t(r, "description")))
    lines += table(["객체", "Action (API)", "Label", "유형", "대상", "설명"], rows)
    lines += ["", "### Path (Path Assistant)", ""]
    rows = []
    d = SRC / "pathAssistants"
    for f in sorted(d.glob("*.xml")):
        r = load(f)
        rows.append((code(f.name.split(".")[0]), code(t(r, "entityName")), t(r, "fieldName"), t(r, "recordTypeName"), "Y" if t(r, "active") == "true" else ""))
    lines += table(["Path (API)", "객체", "필드", "Record Type", "활성"], rows)
    lines += ["", "Page Layout·Record Type·Compact Layout 은 `02_필드정의서.md` 객체별 \"Record Type · 화면\" 에 있다.", ""]

    # 기타 설정
    lines += ["## 9. 기타 설정", "", "### Remote Site", ""]
    rows = []
    d = SRC / "remoteSiteSettings"
    for f in sorted(d.glob("*.xml")):
        r = load(f)
        url = t(r, "url")
        rows.append((code(f.name.split(".")[0]), url, "Y" if t(r, "isActive") == "true" else "", "평문 http" if url.startswith("http://") else "", t(r, "description")))
    lines += table(["이름", "URL", "활성", "비고", "설명"], rows)
    lines += ["", "### Custom Metadata 레코드", ""]
    rows = []
    d = SRC / "customMetadata"
    for f in sorted(d.glob("*.xml")):
        r = load(f)
        rows.append((code(f.name.split(".md")[0]), t(r, "label"), len(all_(r, "values"))))
    lines += table(["레코드", "Label", "값 필드 수"], rows)
    lines += ["", "> Custom Metadata 값은 문서에 옮기지 않았다 (연동 키·설정 값이 있을 수 있음).", "", "### Custom Label · Static Resource · 승인 프로세스", ""]
    labels = 0
    lf = SRC / "labels" / "CustomLabels.labels-meta.xml"
    if lf.exists():
        labels = len(all_(load(lf), "labels"))
    rows = [
        ("Custom Label", labels, "`force-app/main/default/labels/`"),
        ("Static Resource", len(list((SRC / "staticresources").glob("*.resource-meta.xml"))), ", ".join(f.name.split(".")[0] for f in sorted((SRC / "staticresources").glob("*.resource-meta.xml")))),
        ("승인 프로세스", len(list((SRC / "approvalProcesses").glob("*.xml"))), "`03_자동화정의서.md` §3"),
        ("Assignment Rule", len(list((SRC / "assignmentRules").glob("*.xml"))), ", ".join(f.name.split(".")[0] for f in sorted((SRC / "assignmentRules").glob("*.xml")))),
    ]
    lines += table(["구분", "수", "내용"], rows)
    write("05_프로그램목록.md", lines)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if not SRC.exists():
        sys.exit(f"소스 폴더가 없다: {SRC}")
    objs = read_objects()
    layouts = read_layouts()
    flexipages = read_flexipages()
    gvs = read_value_sets("globalValueSets", "customValue")
    svs = read_value_sets("standardValueSets", "standardValue")
    classes = class_info()
    build_objects(objs)
    build_fields(objs, layouts, flexipages, gvs, svs)
    build_security(objs, classes)
    build_programs(objs, classes, flexipages)


if __name__ == "__main__":
    main()
