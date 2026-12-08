/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2026. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/
/*****************************************
*파일명: TriggerHandler_Seal.cls
*작성자: HS
*생성일자: 2026-03-12
*파일설명: Seal Trigger Handler
*주요기능: before insert / before update / after insert 처리
    - before insert :
        1. 활성변경일자(Activated_Date__c) 자동 입력
    - before update :
        1. 활성변경일자(Activated_Date__c) 자동 갱신
    - after insert :
        1. PK값 자동 입력
        2. ItemNo 값 자동 입력

*수정이력:
    - 2026-05-14 / HN / before insert, before update 추가
                      : Status '활성' 변경 시 Activated_Date__c 자동 업데이트
    - 2026-05-18 / HN / before insert, before update 추가
                      : Est_Equip_Type__c 기반 Equip_Type__c 자동 세팅
    - 2026-06-17 / HN / after insert/update/delete 추가
                      : Company__c 기반 Cnt_FKSM_Seal__c / Cnt_Competitor_Seal__c 집계
    - 2026-06-18 / HN / updateRepCustSealCounts Account DML try-catch 추가
                      : 거래처 확인규칙 위반 시 addError로 사용자 친화적 메시지 노출


*****************************************/
public with sharing class TriggerHandler_Seal extends TriggerHandler {

    private List<Asset> newList;
    private List<Asset> oldList;
    private Map<Id, Asset> oldMap;

    public TriggerHandler_Seal() {
        this.newList = (List<Asset>)Trigger.new;
        this.oldList = (List<Asset>)Trigger.old;
        this.oldMap = (Map<Id, Asset>)Trigger.oldMap;
    }

    /*
     * [before insert] 활성변경일자 자동 입력
     * Status가 '활성'인 상태로 insert될 경우 Activated_Date__c를 오늘 날짜로 설정
     */
    public override void beforeInsert() {
        for (Asset ast : newList) {
            if (ast.Status == '활성') {
                ast.Activated_Date__c = System.today();
            }
        }
        setEquipType(newList, null);
    }

    /*
     * [before update] 활성변경일자 자동 갱신
     * 기존 Status가 '활성'이 아닌 상태에서 '활성'으로 변경될 경우에만 Activated_Date__c를 오늘 날짜로 갱신
     * '활성' → '활성' 유지 시에는 갱신하지 않음
     */
    public override void beforeUpdate() {
        for (Asset ast : newList) {
            Asset oldAst = oldMap.get(ast.Id);
            if (oldAst.Status != '활성' && ast.Status == '활성') {
                ast.Activated_Date__c = System.today();
            }
        }
        setEquipType(newList, oldMap);
    }

    /*
     * [before insert / before update] Est_Equip_Type__c 기반 Equip_Type__c 자동 세팅
     * - insert: Est_Equip_Type__c가 null이 아닌 경우에만 세팅
     * - update: Est_Equip_Type__c 값이 변경된 경우에만 세팅
     */
    private void setEquipType(List<Asset> targets, Map<Id, Asset> oldMap) {
        for (Asset ast : targets) {
            if (String.isEmpty(ast.Est_Equip_Type__c)) continue;

            if (oldMap != null) {
                Asset oldAst = oldMap.get(ast.Id);
                if (oldAst != null && oldAst.Est_Equip_Type__c == ast.Est_Equip_Type__c) continue;
            }

            ast.Equip_Type__c = resolveEquipType(ast.Est_Equip_Type__c);
        }
    }

    /*
     * Est_Equip_Type__c 값 → Equip_Type__c 값 매핑 테이블
     *
     * [현재 API 값 기준]
     *   201         = Pump       → P (Pump Seal)
     *   202         = Mixer      → M (Mixer Seal)
     *   214         = Compressor → B (Gaspac)
     *   215         = Blower     → O (Other)
     *   그 외                    → O (Other)
     *
     * [값 변경 시] when 절의 API 값만 수정하면 됨
     */
    private static String resolveEquipType(String estEquipType) {
        switch on estEquipType {
            when '201'        { return 'P'; }  // Pump → Pump Seal
            when '202'        { return 'M'; }  // Mixer → Mixer Seal
            when '214'        { return 'B'; }  // Compressor → Gaspac
            when '215'        { return 'O'; }  // Blower → Other
            when else         { return 'O'; }  // 그 외 → Other
        }
    }

    /*
     * [after insert] PK값 / ItemNo 자동 입력 + 대표거래처 Seal 카운트 갱신
     */
    public override void afterInsert() {

        List<Asset> liUpdateAsset = new List<Asset>();

        for (Asset ast : newList) {
            String useCust = ast.F_Account_Cust_Cd__c;
            if (String.isEmpty(useCust)) {
                ast.addError('거래처의 거래처코드 값이 없습니다. 거래처 정보에서 코드값이 있는지 확인하세요.');
                return;
            }

            if (String.isEmpty(ast.PK__c)) {
                Asset a = new Asset();

                String itemNo = ast.Name.replaceAll('[-/.,;]', ' ').deleteWhitespace();
                String PK = itemNo + ast.Dwg_No__c.replace('\n', ' ') + useCust + ast.BoM__c + ast.Company__c;
                a.Id = ast.Id;
                a.Item_No__c = itemNo;
                a.PK__c = PK.deleteWhitespace();
                liUpdateAsset.add(a);
            }
        }

        if (!liUpdateAsset.isEmpty()) {
            update liUpdateAsset;
        }

        updateRepCustSealCounts(newList);
    }

    /*
     * [after update] Status 또는 Company__c 변경 시 대표거래처 Seal 카운트 갱신
     */
    public override void afterUpdate() {
        List<Asset> changed = new List<Asset>();
        for (Asset ast : newList) {
            Asset oldAst = oldMap.get(ast.Id);
            if (oldAst != null && (oldAst.Status != ast.Status || oldAst.Company__c != ast.Company__c)) {
                changed.add(ast);
            }
        }
        if (!changed.isEmpty()) {
            updateRepCustSealCounts(changed);
        }
    }

    /*
     * [after delete] 대표거래처 Seal 카운트 갱신
     */
    public override void afterDelete() {
        updateRepCustSealCounts(oldList);
    }

    /*
     * F_Account_Rep_Cust_Cd__c 기준으로 대표거래처(Is_RepCust__c = true)의
     * Cnt_Seal__c / Cnt_New_Seal__c / Cnt_Active_Seal__c /
     * Cnt_FKSM_Seal__c / Cnt_Competitor_Seal__c 를 재집계하여 업데이트
     */
    private void updateRepCustSealCounts(List<Asset> assets) {
        Set<String> repCustCodes = new Set<String>();
        for (Asset ast : assets) {
            if (String.isNotEmpty(ast.F_Account_Rep_Cust_Cd__c)) {
                repCustCodes.add(ast.F_Account_Rep_Cust_Cd__c);
            }
        }
        if (repCustCodes.isEmpty()) return;

        Map<String, Integer> totalByCode      = new Map<String, Integer>();
        Map<String, Integer> newByCode        = new Map<String, Integer>();
        Map<String, Integer> activeByCode     = new Map<String, Integer>();
        Map<String, Integer> fksmByCode       = new Map<String, Integer>();
        Map<String, Integer> competitorByCode = new Map<String, Integer>();
        for (String code : repCustCodes) {
            totalByCode.put(code, 0);
            newByCode.put(code, 0);
            activeByCode.put(code, 0);
            fksmByCode.put(code, 0);
            competitorByCode.put(code, 0);
        }

        for (Asset ast : [
            SELECT F_Account_Rep_Cust_Cd__c, Status, Company__c
            FROM Asset
            WHERE F_Account_Rep_Cust_Cd__c IN :repCustCodes
            WITH USER_MODE
        ]) {
            String code = ast.F_Account_Rep_Cust_Cd__c;
            totalByCode.put(code, totalByCode.get(code) + 1);
            if (ast.Status == '신규') newByCode.put(code, newByCode.get(code) + 1);
            if (ast.Status == '활성') activeByCode.put(code, activeByCode.get(code) + 1);
            if (ast.Company__c == 'FKSM') {
                fksmByCode.put(code, fksmByCode.get(code) + 1);
            } else {
                competitorByCode.put(code, competitorByCode.get(code) + 1);
            }
        }

        List<Account> toUpdate = new List<Account>();
        for (Account acc : [
            SELECT Id, Rep_Cust_Cd__c
            FROM Account
            WHERE Rep_Cust_Cd__c IN :repCustCodes
            AND Is_RepCust__c = true
            WITH USER_MODE
        ]) {
            String code = acc.Rep_Cust_Cd__c;
            acc.Cnt_Seal__c            = totalByCode.get(code);
            acc.Cnt_New_Seal__c        = newByCode.get(code);
            acc.Cnt_Active_Seal__c     = activeByCode.get(code);
            acc.Cnt_FKSM_Seal__c       = fksmByCode.get(code);
            acc.Cnt_Competitor_Seal__c = competitorByCode.get(code);
            toUpdate.add(acc);
        }

        if (!toUpdate.isEmpty()) {
            try {
                TriggerHandler_Account.setUpdatingFromSealCount(true);
                update toUpdate;
            } catch (DmlException e) {
                String errMsg = '먼저 거래처의 정보를 업데이트 해주세요 :' + e.getDmlMessage(0);
                for (Asset ast : assets) {
                    ast.addError(errMsg);
                }
            } finally {
                TriggerHandler_Account.setUpdatingFromSealCount(false);
            }
        }
    }
}