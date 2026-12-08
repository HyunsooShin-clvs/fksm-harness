/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
*파일명: TriggerHandler_Opportunity
*작성자: hsshin
*생성일자: 2025-10-02
*파일설명: 기회 Trigger
*주요기능: 
    1. 기회 및 패키지 단계가 변경될 때, 관련된 기회 및 패키지 단계 변경 자동화
    2. 기회이름 생성 자동화

*수정일자 : 2026-06-16
*수정자 : hanna
*수정사항: 기회 단계가 '네고' 또는 '수주검토'로 변경 시 Que_QuoteEstimateSync 호출 추가

*수정일자 : 2026-05-14
*수정자 : hsshin
*수정사항: 기회 Trigger 개선

*수정일자 : 2025-12-26
*수정자 : hsshin
*수정사항: 기회와 관련된 수주가 없을 때, 수주성공 단계로 변경 불가

*수정일자 : 2025-11
*수정자 : hsshin
*수정사항: 기회 이름 자동화 주석 처리

*수정일자 : 2025-11
*수정자 : hsshin
*수정사항: 기회 이름 자동화
***********************************************************************/
public class TriggerHandler_Opportunity extends TriggerHandler {
    
    public static Boolean isOpportunityTriggerRunning = false;
    public static final String FIRSTFIT          = Clvs_Util.getRecordTypeLabelValueMap('Opportunity').get('First_Fit');
    public static final String AFTERMARKET       = Clvs_Util.getRecordTypeLabelValueMap('Opportunity').get('AM_Market');
    public static final String UNITPRICECONTRACT = Clvs_Util.getRecordTypeLabelValueMap('Opportunity').get('UnitPrice_Contract');

    private List<Opportunity> newList;
    private Map<Id, Opportunity> oldMap;

    public TriggerHandler_Opportunity() {
        this.newList = (List<Opportunity>) Trigger.new;
        this.oldMap = (Map<Id, Opportunity>) Trigger.oldMap;
    }

    public override void afterUpdate() {

        if (isOpportunityTriggerRunning) return;
        isOpportunityTriggerRunning = true;

        // Map 사용으로 동일 Id 중복 DML 방지
        Map<Id, Package__c>  mapUpdatePackage     = new Map<Id, Package__c>();
        Map<Id, Opportunity> mapUpdateOpportunity = new Map<Id, Opportunity>();
        Map<Id, Quote>       mapUpdateQuote       = new Map<Id, Quote>();

        try {

            // ── [1단계] 처리 대상 ID 사전 수집 (SOQL 진입 전) ──────────────
            Set<Id> epcPkgIds   = new Set<Id>();
            Set<Id> oemPkgIds   = new Set<Id>();
            Set<Id> orderOppIds = new Set<Id>();
            Set<Id> syncOppIds  = new Set<Id>();

            for (Opportunity opp : newList) {
                Opportunity oldOpp = oldMap.get(opp.Id);

                // REQ-009: 견적 마감 대상 수집
                if (opp.SyncedQuote__c != null &&
                    (opp.StageName == '수주' || opp.StageName == '수주실패') &&
                    oldOpp.StageName != opp.StageName) {
                    mapUpdateQuote.put(opp.SyncedQuote__c, new Quote(Id = opp.SyncedQuote__c, Status = '마감'));
                }

                // 모든 레코드 유형 대상: 수주성공 전환 시 OrderProduct 검증용 수집 (continue 이전에 처리)
                if (opp.CloseType__c == '수주성공' && oldOpp.CloseType__c != '수주성공') {
                    orderOppIds.add(opp.Id);
                }

                // 견적/견적제품 ERP 전송 대상 수집 (모든 레코드 유형, continue 이전에 처리)
                if (oldOpp.StageName != opp.StageName &&
                    (opp.StageName == '네고' || opp.StageName == '수주검토')) {
                    syncOppIds.add(opp.Id);
                }

                // First_Fit + 패키지 연결 기회만 아래 패키지 단계 자동화 대상
                if (opp.RecordTypeId != FIRSTFIT || opp.Package__c == null) continue;

                if (opp.Type == '프로젝트_예산용') {
                    if ((opp.StageName == '수주'     && opp.CloseType__c == 'OEM 전환'    && oldOpp.CloseType__c != 'OEM 전환') ||
                        (opp.StageName == '수주실패' && opp.CloseType__c == 'EPC 수주실패' && oldOpp.CloseType__c != 'EPC 수주실패')) {
                        epcPkgIds.add(opp.Package__c);
                    }
                } else if (opp.Type == '프로젝트_구매용') {
                    if ((opp.StageName == '수주'     && opp.CloseType__c == '수주성공' && oldOpp.CloseType__c != '수주성공') ||
                        (opp.StageName == '수주실패' && opp.CloseType__c == '수주실패' && oldOpp.CloseType__c != '수주실패')) {
                        oemPkgIds.add(opp.Package__c);
                    }
                }
            }
            System.debug('orderOppIds === ' + orderOppIds);

            // ── [2단계] 벌크 SOQL (루프 외부, 쿼리 횟수 고정) ─────────────
            Map<Id, Package__c> epcPkgMap = new Map<Id, Package__c>();
            if (!epcPkgIds.isEmpty()) {
                for (Package__c pkg : [
                    SELECT Id, Stage__c, Type__c,
                        (SELECT Id, StageName, Type, CloseType__c, Other_Exception__c, Reason_Fail__c, Reason_Success__c
                         FROM Opportunity_Package__r WHERE Type = '프로젝트_예산용')
                    FROM Package__c WHERE Id IN :epcPkgIds AND Type__c = 'EPC Bidding'
                ]) {
                    epcPkgMap.put(pkg.Id, pkg);
                }
            }

            Map<Id, Package__c> oemPkgMap = new Map<Id, Package__c>();
            if (!oemPkgIds.isEmpty()) {
                for (Package__c pkg : [
                    SELECT Id, Stage__c, Type__c,
                        (SELECT Id, StageName, Type, CloseType__c, Other_Exception__c, Reason_Fail__c, Reason_Success__c, SyncedQuote__c
                         FROM Opportunity_Package__r WHERE Type = '프로젝트_구매용')
                    FROM Package__c WHERE Id IN :oemPkgIds AND Type__c = 'OEM Bidding'
                ]) {
                    oemPkgMap.put(pkg.Id, pkg);
                }
            }

            Set<Id> oppsWithOrders = new Set<Id>();
            if (!orderOppIds.isEmpty()) {
                for (OrderProduct__c op : [SELECT Opportunity__c FROM OrderProduct__c WHERE Opportunity__c IN :orderOppIds]) {
                    oppsWithOrders.add(op.Opportunity__c);
                }
            }
            System.debug('oppsWithORders === ' + oppsWithOrders);

            // ── [3단계] 처리 루프 (SOQL 없음) ──────────────────────────────
            for (Opportunity opp : newList) {
                Opportunity oldOpp = oldMap.get(opp.Id);

                /* 기회 단계 변경 자동화 */
                if (opp.RecordTypeId == FIRSTFIT) {

                    if (opp.Type == '프로젝트_예산용') {

                        if (opp.StageName == '수주' && opp.CloseType__c == 'OEM 전환' && oldOpp.CloseType__c != 'OEM 전환') {
                            Package__c pkg = epcPkgMap.get(opp.Package__c);
                            if (pkg == null) continue;

                            if (pkg.Stage__c != '수주성공') {
                                pkg.Stage__c = '수주성공';
                                mapUpdatePackage.put(pkg.Id, pkg);
                            }

                            for (Opportunity child : pkg.Opportunity_Package__r) {
                                if (child.Id == opp.Id) continue;
                                child.StageName          = '수주';
                                child.CloseType__c       = 'OEM 전환';
                                child.Other_Exception__c = '';
                                child.Reason_Fail__c     = '';
                                mapUpdateOpportunity.put(child.Id, child);
                            }

                        } else if (opp.StageName == '수주실패' && opp.CloseType__c == 'EPC 수주실패' && oldOpp.CloseType__c != 'EPC 수주실패') {
                            Package__c pkg = epcPkgMap.get(opp.Package__c);
                            if (pkg == null) continue;

                            if (pkg.Stage__c != '수주실패') {
                                pkg.Stage__c = '수주실패';
                                mapUpdatePackage.put(pkg.Id, pkg);
                            }

                            for (Opportunity child : pkg.Opportunity_Package__r) {
                                if (child.Id == opp.Id) continue;
                                child.StageName          = '수주실패';
                                child.CloseType__c       = 'EPC 수주실패';
                                child.Other_Exception__c = '';
                                child.Reason_Success__c  = '';
                                mapUpdateOpportunity.put(child.Id, child);
                            }
                        }

                    } else if (opp.Type == '프로젝트_구매용') {

                        if (opp.StageName == '수주') {

                            if (opp.CloseType__c == '우회수주' && oldOpp.CloseType__c != '우회수주') {
                                mapUpdateOpportunity.put(opp.Id, new Opportunity(Id = opp.Id, Probability = 0));
                                continue;
                            }

                            if (opp.CloseType__c == '수주성공' && oldOpp.CloseType__c != '수주성공') {
                                // OrderProduct 선검증 (mapUpdateOpportunity 적재 전 실행 — 이후 내부 DML이 VR_16을 발동시키는 것을 방지)
                                if (!oppsWithOrders.contains(opp.Id)) {
                                    opp.addError('기회에 등록된 수주가 없으면 \'수주\' 단계로 변경할 수 없습니다.');
                                    continue;
                                }

                                Package__c pkg = oemPkgMap.get(opp.Package__c);
                                if (pkg == null) continue;

                                // SyncedQuote 선검증 후 children 처리
                                // Boolean hasMissingQuote = false;
                                // for (Opportunity child : pkg.Opportunity_Package__r) {
                                //     if (child.Id == opp.Id) continue;
                                //     if (child.SyncedQuote__c == null) {
                                //         opp.addError('패키지와 관련된 기회들 중 마감된 견적이 연결되지 않은 기회가 있습니다.');
                                //         hasMissingQuote = true;
                                //         break;
                                //     }
                                // }
                                // if (hasMissingQuote) continue;

                                mapUpdateOpportunity.put(opp.Id, new Opportunity(Id = opp.Id, Probability = 100));

                                if (pkg.Stage__c != '수주성공') {
                                    pkg.Stage__c = '수주성공';
                                    mapUpdatePackage.put(pkg.Id, pkg);
                                }

                                for (Opportunity child : pkg.Opportunity_Package__r) {
                                    if (child.Id == opp.Id) continue;
                                    child.StageName          = '수주';
                                    child.CloseType__c       = '우회수주';
                                    child.Other_Exception__c = '';
                                    child.Reason_Fail__c     = '';
                                    child.Probability        = 0;
                                    mapUpdateOpportunity.put(child.Id, child);
                                    // REQ-009: child는 isOpportunityTriggerRunning=true로 afterUpdate가 skip되므로 여기서 직접 수집
                                    if(child.SyncedQuote__c != null) mapUpdateQuote.put(child.SyncedQuote__c, new Quote(Id = child.SyncedQuote__c, Status = '마감'));
                                }
                            }

                        } else if (opp.StageName == '수주실패' && opp.CloseType__c == '수주실패' && oldOpp.CloseType__c != '수주실패') {
                            Package__c pkg = oemPkgMap.get(opp.Package__c);
                            if (pkg == null) continue;

                            if (pkg.Stage__c != '수주실패') {
                                pkg.Stage__c = '수주실패';
                                mapUpdatePackage.put(pkg.Id, pkg);
                            }

                            for (Opportunity child : pkg.Opportunity_Package__r) {
                                if (child.Id == opp.Id) continue;
                                child.StageName          = '수주실패';
                                child.CloseType__c       = 'OEM 수주실패';
                                child.Other_Exception__c = '';
                                child.Reason_Success__c  = '';
                                mapUpdateOpportunity.put(child.Id, child);
                            }
                        }
                    }
                }

                // 기회와 연결된 수주가 없을 경우, 수주성공으로 변경 불가
                if (opp.CloseType__c == '수주성공' && oldOpp.CloseType__c != '수주성공') {
                    if (!oppsWithOrders.contains(opp.Id)) {
                        opp.addError('기회에 등록된 수주가 없으면 \'수주\' 단계로 변경할 수 없습니다.');
                    }
                }
            }

            System.debug('mapUpdatePackage === '     + mapUpdatePackage);
            System.debug('mapUpdateOpportunity === ' + mapUpdateOpportunity);
            System.debug('mapUpdateQuote === ' + mapUpdateQuote);

            if (!mapUpdatePackage.isEmpty())     update mapUpdatePackage.values();
            if (!mapUpdateOpportunity.isEmpty()) update mapUpdateOpportunity.values();
            if (!mapUpdateQuote.isEmpty())       update mapUpdateQuote.values();
            isOpportunityTriggerRunning = false;

            if (!syncOppIds.isEmpty()) System.enqueueJob(new Que_QuoteEstimateSync(syncOppIds));

        } catch (DmlException de) {
            System.debug('!!!Catch DmlException');
            for (Opportunity opp : newList) {
                opp.addError(de.getDmlMessage(0));
            }
        } catch (Exception e) {
            System.debug('!!!Catch Exception');
            for (Opportunity opp : newList) {
                opp.addError(e.getMessage());
            }
        }

    }


    public override void afterInsert() {

        // REQ-021: 새로운 First Fit 기회 생성 시 연결된 패키지 단계를 'Bidding'으로 변경
        Set<Id> packageIds = new Set<Id>();
        for (Opportunity opp : newList) {
            if (opp.RecordTypeId == FIRSTFIT && opp.Package__c != null) {
                packageIds.add(opp.Package__c);
            }
        }

        if (packageIds.isEmpty()) return;

        List<Package__c> liUpdatePackage = new List<Package__c>();
        for (Package__c pkg : [SELECT Id, Stage__c FROM Package__c
                                WHERE Id IN :packageIds
                                AND Stage__c IN ('수주성공', '수주실패')
                                WITH USER_MODE]) {
            pkg.Stage__c = 'Bidding';
            liUpdatePackage.add(pkg);
        }

        if (!liUpdatePackage.isEmpty()) update liUpdatePackage;
    }



    public override void beforeUpdate() {

        System.debug('[beforeUpdate] START!!!!');

        // REQ-008: 견적 금액 비교 및 TotalPrice 검증을 위한 Quote 사전 조회 (bulkify)
        Set<Id> syncedQuoteIds = new Set<Id>();
        for (Opportunity opp : newList) {
            Opportunity oldOpp = oldMap.get(opp.Id);
            if (opp.SyncedQuote__c != null &&
                (opp.StageName == '수주' || opp.StageName == '수주실패') &&
                oldOpp.StageName != opp.StageName) {
                syncedQuoteIds.add(opp.SyncedQuote__c);
            }
            // REQ-008: SyncedQuote 신규 설정 시 TotalPrice 검증용 수집
            if (opp.SyncedQuote__c != null && opp.SyncedQuote__c != oldOpp.SyncedQuote__c) {
                syncedQuoteIds.add(opp.SyncedQuote__c);
            }
        }

        Map<Id, Quote> quoteMap = new Map<Id, Quote>();
        if (!syncedQuoteIds.isEmpty()) {
            quoteMap = new Map<Id, Quote>([SELECT Id, TotalPrice FROM Quote WHERE Id IN :syncedQuoteIds WITH USER_MODE]);
        }

        for (Opportunity opp : newList) {
            Opportunity oldOpp = oldMap.get(opp.Id);

            // REQ-010: 마감상태 '우회수주' 직접 변경 제한 (트리거 자동변경 허용)
            // REQ-008 req4: 단가계약(UnitPrice_Contract) 제외, 이미 '수주' 단계인 경우도 허용
            if (opp.CloseType__c == '우회수주' && oldOpp.CloseType__c != '우회수주' && !isOpportunityTriggerRunning
                && (opp.RecordTypeId == UNITPRICECONTRACT || !(opp.StageName == '수주' && oldOpp.StageName == '수주'))) {
                System.debug('[REQ-010] START!!!!');
                opp.addError('마감상태를 \'우회수주\'로 직접 변경할 수 없습니다.');
            }

            // REQ-007: 성공확률 자동 변경
            if (opp.RecordTypeId == FIRSTFIT) {
                System.debug('[REQ-007] START!!!!');
                if (opp.CloseType__c == '우회수주' && oldOpp.CloseType__c != '우회수주') {
                    opp.Probability = 0;
                }
            } else if (opp.RecordTypeId == AFTERMARKET) {
                System.debug('[REQ-007] START!!!!');
                if (opp.StageName == '실행견적' && oldOpp.StageName != '실행견적') {
                    opp.Probability = 70;
                } else if (opp.StageName == '네고' && oldOpp.StageName != '네고') {
                    opp.Probability = 90;
                }
            }

            // REQ-008: SyncedQuote 신규 설정 시 TotalPrice 0 이상 확인 (단가계약 제외)
            if (opp.RecordTypeId != UNITPRICECONTRACT && opp.SyncedQuote__c != null && opp.SyncedQuote__c != oldOpp.SyncedQuote__c) {
                System.debug('[REQ-008] SyncedQuote TotalPrice check START!!!!');
                if (quoteMap.containsKey(opp.SyncedQuote__c)) {
                    Quote sq = quoteMap.get(opp.SyncedQuote__c);
                    System.debug('sq.TotalPrice === ' + sq.TotalPrice);
                    if (sq.TotalPrice <= 0) {
                        opp.addError('견적의 금액이 없을 경우 견적을 연결할 수 없습니다.');
                    }
                }
            }

            // REQ-008: '수주성공' 단계 변경 시 SyncedQuote 필수 (단가계약 제외, '수주실패' 및 이미 '수주'인 상태의 '우회수주' 변경은 제외)
            if (opp.RecordTypeId != UNITPRICECONTRACT
                && opp.StageName == '수주' && oldOpp.StageName != '수주' && opp.CloseType__c == '수주성공'
                && opp.SyncedQuote__c == null) {
                System.debug('[REQ-008] SyncedQuote required for 수주성공 START!!!!');
                opp.addError('수주성공으로 변경하려면 견적이 연결되어야합니다.');
            }

            // REQ-008: 기회 단계변경 제한_001 (견적 금액 불일치 시 수주/수주실패 변경 차단)
            // if ((opp.StageName == '수주' || opp.StageName == '수주실패') && oldOpp.StageName != opp.StageName) {
            //     System.debug('[REQ-008] amount mismatch check START!!!!');
            //     System.debug('opp.Amount === ' + opp.Amount);
            //     if (opp.SyncedQuote__c != null && quoteMap.containsKey(opp.SyncedQuote__c)) {
            //         Quote syncedQuote = quoteMap.get(opp.SyncedQuote__c);
            //         System.debug('syncedQuote.TotalPrice === ' + syncedQuote.TotalPrice);
            //         if (opp.Amount != syncedQuote.TotalPrice) {
            //             opp.addError('연결된 견적의 합계금액과 기회의 금액이 일치하지 않아 단계를 변경할 수 없습니다. 패키지와 관련된 모든 기회를 확인해주세요.');
            //         }
            //     }
            // }

            // REQ-011: 마감일자 자동 업데이트
            if ((opp.StageName == '수주' || opp.StageName == '수주실패') && oldOpp.StageName != opp.StageName) {
                System.debug('[REQ-011] START!!!!');
                opp.CloseDate = Date.today();
            }
        }
    }


}