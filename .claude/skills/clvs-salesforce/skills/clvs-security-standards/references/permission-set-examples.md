# Permission Set 메타데이터 예시

기준 설계 `security.md` 예시(견적 무상제공)를 메타데이터로 옮긴 것이다. 부여하는 권한만 넣는다.

## 기능 PS — `permissionsets/PS_QuoteUser.permissionset-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">
    <label>견적 사용자</label>
    <description>견적 작성·조회. REQ-SAL-001</description>
    <hasActivationRequired>false</hasActivationRequired>
    <objectPermissions>
        <allowCreate>true</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>true</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Quote</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
    <!-- 결재자만 편집: 사용자 PS 는 읽기만 -->
    <fieldPermissions>
        <editable>false</editable>
        <field>Quote.IsFreeOfCharge__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>true</editable>
        <field>Quote.FreeOfChargeReason__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <classAccesses>
        <apexClass>QuoteApprovalController</apexClass>
        <enabled>true</enabled>
    </classAccesses>
</PermissionSet>
```

- `objectPermissions` 블록은 retrieve 결과와 같은 형식이 되도록 6개 값을 모두 적는다 (다음 retrieve 때 diff 가 생기지 않는다).
- 필수 필드·Master-Detail 은 `fieldPermissions` 에 넣지 않는다.

## 기능 PS — `permissionsets/PS_QuoteApprover.permissionset-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">
    <label>견적 승인자</label>
    <description>무상제공 견적 결재. REQ-SAL-003</description>
    <hasActivationRequired>false</hasActivationRequired>
    <customPermissions>
        <enabled>true</enabled>
        <name>QuoteFreeOfChargeApprove</name>
    </customPermissions>
    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>true</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Quote</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
    <fieldPermissions>
        <editable>true</editable>
        <field>Quote.IsFreeOfCharge__c</field>
        <readable>true</readable>
    </fieldPermissions>
</PermissionSet>
```

## 직무 PSG — `permissionsetgroups/PSG_SalesManager.permissionsetgroup-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<PermissionSetGroup xmlns="http://soap.sforce.com/2006/04/metadata">
    <label>영업 관리자</label>
    <description>영업팀장 직무. REQ-SAL-001, REQ-SAL-003</description>
    <hasActivationRequired>false</hasActivationRequired>
    <permissionSets>PS_QuoteUser</permissionSets>
    <permissionSets>PS_QuoteApprover</permissionSets>
    <status>Updated</status>
</PermissionSetGroup>
```

## 예외 — Muting PS

PSG 안의 권한 하나만 빼야 할 때 쓴다. Muting PS 는 PSG 에 `mutingPermissionSets` 로 연결한다.

`mutingpermissionsets/MPS_SalesManager_NoQuoteEdit.mutingpermissionset-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<MutingPermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">
    <label>영업 관리자 - 견적 편집 제외</label>
    <objectPermissions>
        <allowEdit>true</allowEdit>
        <object>Quote</object>
    </objectPermissions>
</MutingPermissionSet>
```

Muting PS 에서 `true` 는 "이 권한을 끈다"는 뜻이다.

## 탭 · 앱 표시 — 기능 PS 안

새 객체 탭과 Lightning 앱은 기능 PS 에서 보이게 한다. Profile 로 주지 않는다.

```xml
    <applicationVisibilities>
        <application>QuoteManagement</application>
        <visible>true</visible>
    </applicationVisibilities>
    <tabSettings>
        <tab>ServiceRequest__c</tab>
        <visibility>Visible</visibility>
    </tabSettings>
    <tabSettings>
        <tab>standard-Quote</tab>
        <visibility>Available</visibility>
    </tabSettings>
```

- `<tab>`: 사용자 정의 객체 탭은 객체 API Name 그대로(`__c` 포함), 표준 객체 탭은 `standard-` 접두어(`standard-Account`).
- `<visibility>`: `Visible` 은 앱의 탭 막대에 보인다, `Available` 은 "모든 탭" 에서 사용자가 추가할 수 있다. 숨길 탭은 `None` 블록을 넣지 않고 빼 둔다 (부여하는 권한만).
- `applicationVisibilities` 는 `application`·`visible` 만 쓴다. 기본 앱 지정은 Profile 설정이다 (§1 표).
- 탭이 가리키는 객체·앱이 같은 배포에 없거나 Org 에 없으면 배포가 실패한다.

## 할당 (배포 후 수동 작업)

할당은 메타데이터가 아니다. 릴리스 이력서 "배포 후 수동 작업"에 적고, 배포 담당자가 비운영 Org에서는 아래처럼 실행한다. 운영 Org 할당은 `guard-sf-org` 가 차단하므로 Setup 화면이나 배포 담당자 절차로 한다.

```bash
sf org assign permset --name PS_QuoteUser --on-behalf-of <username> --target-org <sandbox-alias>
```
