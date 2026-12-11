"""표준 객체의 필드 Label·유형·길이를 비운영 Org describe 로 받아 std_fields.json 에 저장한다.

소스 XML 에는 표준 필드의 Label·유형이 없어서 build_asis_docs.py 가 이 파일로 채운다.
스키마(describe)만 조회한다. 레코드는 조회하지 않는다.
운영 Org 는 쓰지 않는다 — 운영을 복제한 Sandbox(UAT Partial)를 쓴다.
Label 은 조회 사용자의 언어로 나온다. 한국어 사용자로 인증한 Org 를 쓴다.
describe 는 조회 사용자의 필드 권한(FLS)을 따른다. FKSM 은 시스템 관리자 Profile 에도 FLS 가 꺼진 표준 필드가 있어서,
describe 에 없는 소스 필드는 Tooling API FieldDefinition 으로 Label·DataType 을 받는다 (`"source": "tooling"`).

사용: python scripts/asis/fetch_std_fields.py [--target-org fksm-harness-uat]
출력: scripts/asis/std_fields.json
"""

import json
import subprocess
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OBJ_DIR = ROOT / "force-app" / "main" / "default" / "objects"
OUT = Path(__file__).resolve().parent / "std_fields.json"

# describe 할 수 없는 객체는 대신 볼 객체를 적는다. Activity 필드는 Task·Event 에 같이 나온다.
DESCRIBE_AS = {"Activity": "Task"}


def target_org():
    args = sys.argv[1:]
    if "--target-org" in args:
        return args[args.index("--target-org") + 1]
    return "fksm-harness-uat"


def describe(sobject, org):
    out = subprocess.run(
        ["sf", "sobject", "describe", "--sobject", sobject, "--target-org", org, "--json"],
        capture_output=True,
        shell=sys.platform == "win32",
    )
    data = json.loads(out.stdout.decode("utf-8"))
    if data.get("status") != 0:
        raise SystemExit(f"{sobject}: {data.get('message')}")
    return data["result"]


def tooling_fields(sobject, names, org):
    """describe 에 없는 필드(조회 사용자 Profile 에 FLS 가 없는 표준 필드)를 Tooling API FieldDefinition 으로 받는다.
    FieldDefinition(Tooling)은 FLS 와 관계없이 필드 정의를 돌려준다. DataType 은 화면 표기("Text(40)" 등)다."""
    if not names:
        return {}
    in_list = ",".join(f"'{n}'" for n in sorted(names))
    q = (
        "SELECT QualifiedApiName, Label, DataType FROM FieldDefinition "
        f"WHERE EntityDefinition.QualifiedApiName = '{sobject}' AND QualifiedApiName IN ({in_list})"
    )
    out = subprocess.run(
        ["sf", "data", "query", "--use-tooling-api", "--target-org", org, "--json", "-q", q],
        capture_output=True,
        shell=sys.platform == "win32",
    )
    data = json.loads(out.stdout.decode("utf-8"))
    if data.get("status") != 0:
        raise SystemExit(f"{sobject} FieldDefinition: {data.get('message')}")
    return {
        r["QualifiedApiName"]: {"label": r["Label"], "datatype": r["DataType"], "source": "tooling"}
        for r in data["result"]["records"]
    }


def source_std_fields(name):
    d = OBJ_DIR / name / "fields"
    return {f.name.split(".")[0] for f in d.glob("*.field-meta.xml")} if d.exists() else set()


def main():
    org = target_org()
    std = sorted(d.name for d in OBJ_DIR.iterdir() if d.is_dir() and "__" not in d.name)
    result = {"org": org, "date": date.today().isoformat(), "objects": {}}
    for name in std:
        d = describe(DESCRIBE_AS.get(name, name), org)
        fields = {}
        for f in d["fields"]:
            fields[f["name"]] = {
                "label": f["label"],
                "type": f["type"],
                "length": f["length"],
                "precision": f["precision"],
                "scale": f["scale"],
                "referenceTo": f["referenceTo"],
                "nillable": f["nillable"],
                "compound": f["compoundFieldName"],
            }
        missing = {n for n in source_std_fields(name) if "__" not in n and n not in fields}
        extra = tooling_fields(DESCRIBE_AS.get(name, name), missing, org)
        fields.update(extra)
        result["objects"][name] = {"label": d["label"], "fields": fields}
        left = sorted(missing - set(extra))
        print(f"{name}: {len(fields)} (Tooling 보완 {len(extra)}" + (f", 없음 {left})" if left else ")"))
    OUT.write_text(json.dumps(result, ensure_ascii=False, indent=1, sort_keys=True), encoding="utf-8")
    print(f"→ {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
