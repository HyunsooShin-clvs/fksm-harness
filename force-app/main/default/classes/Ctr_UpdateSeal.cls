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
*파일명: Ctr_UpdateSeal
*작성자: hsshin
*생성일자: 2025-10-29
*파일설명: 고객불만 Upsert API Controller
*주요기능: 중계서버로부터 전달받은 Seal 정보 Upsert


*수정일자 : 2026-05-19
*수정자 : hnryu
*수정사항: 1. EquipQty1 → EquipQty, EquipQty2 → SealQty DTO 필드명 변경
           2. 경쟁사 관련 신규 필드 3개 추가 (CompetitorYn, Competitor, CompetitorEtcDetail)
***********************************************************************/
@RestResource(urlMapping='/seal/update')
global with sharing class Ctr_UpdateSeal {
  public static Datetime requestTime;
  public static Datetime responseTime;
  public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap(
      'Log__c'
    )
    .get('InboundAPI');
  public static final String CLASSNAME = 'Ctr_UpdateSeal';

  @HttpPost
  global static ApiResponse doPost() {
    requestTime = Datetime.now();
    RestRequest req = RestContext.request;
    RestResponse res = RestContext.response;
    ApiResponse response = new ApiResponse();
    response.status = 200;
    response.message = 'Upsert processed';
    response.results = new List<ResultDetail>();
    response.timestamp = Datetime.now().format('yyyy-MM-dd HH:mm:ss');

    List<Asset> liUpsertAsset = new List<Asset>();

    try {
      List<SealDTO> liSealDTO = (List<SealDTO>) JSON.deserialize(
        req.requestBody.toString(),
        List<SealDTO>.class
      );
      Set<String> sCustCd = new Set<String>();
      Set<String> sBOM = new Set<String>();
      for (SealDTO dto : liSealDTO) {
        if (String.isNotEmpty(dto.CustCd))
          sCustCd.add(dto.CustCd);
        if (String.isNotEmpty(dto.UseCust))
          sCustCd.add(dto.UseCust);
        if (String.isNotEmpty(dto.OEM))
          sCustCd.add(dto.OEM);
        if (String.isNotEmpty(dto.BOM))
          sBOM.add(dto.BOM);
      }

      /* 거래처정보 쿼리 */
      Map<String, Id> mExistingAccount = new Map<String, Id>();
      for (Account a : [
        SELECT Id, Cust_Cd__c
        FROM Account
        WHERE Cust_Cd__c IN :sCustCd
      ]) {
        mExistingAccount.put(a.Cust_Cd__c, a.Id);
      }

      /* 품목 쿼리 */
      Map<String, Id> mExistingProduct = new Map<String, Id>();
      for (Product2 prd : [
        SELECT Id, Product_Code__c
        FROM Product2
        WHERE Product_Code__c IN :sBOM
      ]) {
        mExistingProduct.put(prd.Product_Code__c, prd.Id);
      }

      List<SealDTO> liFilterDTO = new List<SealDTO>();

      for (SealDTO dto : liSealDTO) {
        /* Validation */
        if (
          (String.isNotEmpty(dto.CustCd) &&
          String.isEmpty(mExistingAccount.get(dto.CustCd))) ||
          (String.isNotEmpty(dto.UseCust) &&
          String.isEmpty(mExistingAccount.get(dto.UseCust))) ||
          String.isEmpty(dto.CoCd) ||
          String.isEmpty(dto.ItemNo) ||
          String.isEmpty(dto.DwgNo) ||
          String.isEmpty(dto.UseCust)
        ) {
          ResultDetail fail = new ResultDetail();
          fail.ItemNo = dto.ItemNo;
          fail.DwgNo = dto.DwgNo;
          fail.UseCust = dto.UseCust;
          fail.BOM = dto.BOM;
          fail.Company = dto.Company;
          fail.success = false;
          fail.errors = new List<String>();
          if (
            String.isNotEmpty(dto.CustCd) &&
            String.isEmpty(mExistingAccount.get(dto.CustCd))
          )
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.CustCd +
                ' not found for field Cust_Cd__c(CustCd) in entity Account'
            );
          if (
            String.isNotEmpty(dto.UseCust) &&
            String.isEmpty(mExistingAccount.get(dto.UseCust))
          )
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.UseCust +
                ' not found for field Cust_Cd__c(UseCustCd) in entity Account'
            );
          if (String.isEmpty(dto.CoCd))
            fail.errors.add('Required Field: CoCd is Not Null');
          if (String.isEmpty(dto.ItemNo))
            fail.errors.add('Required Field: ItemNo is Not Null');
          if (String.isEmpty(dto.DwgNo))
            fail.errors.add('Required Field: DwgNo is Not Null');
          if (String.isEmpty(dto.UseCust))
            fail.errors.add('Required Field: UseCust is Not Null');
          System.debug('fail.errors ===' + fail.errors);
          response.results.add(fail);
          continue;
        }

        Asset ast = new Asset();

        // ast.Name = dto.ItemNo; // 2026-03-05 수정 > SealListName 컬럼으로 변경
        ast.Name = dto.SealListName;
        ast.Co_Cd__c = dto.CoCd;
        ast.Plant__c = dto.Plant;
        ast.Unit__c = dto.Unit;
        ast.Item_No__c = dto.ItemNo;
        ast.DE_NDE__c = dto.Dende;
        ast.Equipment_Qty_1__c = dto.EquipQty;
        ast.Equipment_Qty_2__c = dto.SealQty;
        ast.Seal_Qty_Pump__c = dto.PumpQty;
        ast.Seal_Qty_Mixer__c = dto.MixerQty;
        ast.OEM_Text__c = dto.OEM;
        ast.Equipment_Type__c = dto.PumpType;
        ast.Model__c = dto.Model;
        ast.BoM__c = dto.BOM;
        ast.Dwg_No__c = dto.DwgNo;
        ast.Dwg_Rev__c = dto.DwgRev;
        ast.Inner_Seal_Type__c = dto.InnerSealType;
        ast.Outer_Seal_Type__c = dto.OuterSealType;
        ast.Inner_Seal_Size__c = dto.InnerSealSize;
        ast.Inner_Seal_Size_Unit__c = dto.InnerSealSizeUnit;
        ast.Outer_Seal_Size__c = dto.OuterSealSize;
        ast.Outer_Seal_Size_Unit__c = dto.OuterSealSizeUnit;
        ast.Inner_Seal_Material__c = dto.InnerSealMatl;
        ast.Outer_Seal_Material__c = dto.OuterSealMatl;
        ast.Pipe_Plan__c = dto.PipePlan;
        ast.Service__c = dto.Service;
        ast.Product__c = dto.Product;
        ast.S_G__c = dto.SG;
        ast.Viscosity__c = dto.Viscosty;
        ast.Viscosity_Unit__c = dto.CviscostyUnit;
        ast.Temperature_Rtd__c = dto.TempRtd;
        ast.Temperature_Min__c = dto.TempMin;
        ast.Temperature_Max__c = dto.TempMax;
        ast.Vapor_Pressure__c = dto.VaporPressure;
        ast.Vapor_Pressure_Unit__c = dto.VaporPressureUnit;
        ast.Suction_Pressure_Rtd__c = dto.SuctionPressure;
        ast.Suction_Pressure_Min__c = dto.SuctionPressureMin;
        ast.Suction_Pressure_Max__c = dto.SuctionPressureMax;
        ast.Suction_Pressure_Unit__c = dto.SuctionPressureUnit;
        ast.Discharge_Pressure_Rtd__c = dto.DischargePressure;
        ast.Discharge_Pressure_Min__c = dto.DischargePressureMin;
        ast.Discharge_Pressure_Max__c = dto.DischargePressureMax;
        ast.Discharge_Pressure_Unit__c = dto.DischargePressureUnit;
        ast.Seal_Chamber_Pressure_Rtd__c = dto.ChamberPressureRtd;
        ast.Seal_Chamber_Pressure_Min__c = dto.ChamberPressureMin;
        ast.Seal_Chamber_Pressure_Max__c = dto.ChamberPressureMax;
        ast.Chamber_Pressure_Unit__c = dto.ChamberPressureUnit;
        ast.RPM__c = dto.RPM;
        ast.Rotation__c = dto.Rotation;
        ast.Shaft_Size__c = dto.ShaftSize;
        ast.Shaft_Size_Unit__c = dto.ShaftSizeUnit;
        ast.Company__c = dto.Company;
        ast.Cust_Remark__c = dto.CustRemark;
        ast.ER_Job_No__c = dto.ERJobNo;
        ast.ER_Job_Seq__c = dto.ERJobSeq;
        ast.AccountId = mExistingAccount.get(dto.UseCust);
        ast.Related_Cust__c = mExistingAccount.get(dto.CustCd);
        // Use_Cust_Qrc_Div__c > F_Use_Cust_Qrc_Div__c로 변경으로 인해 사용X (26.05.14)
        // ast.Use_Cust_Qrc_Div__c = dto.UseCustQrcDiv;
        ast.So_No__c = dto.SoNo;
        ast.So_Seq__c = dto.SoSeq;
        ast.Product2Id = mExistingProduct.get(dto.BOM);
        ast.Equip_Type__c = dto.EquipType;
        ast.Temperature_Unit__c = dto.TempUnit;
        ast.IsCompetitorProduct = dto.CompetitorYn == 'Y';
        ast.Competitor__c = dto.Competitor;
        ast.Competitor_ETC_Detail__c = dto.CompetitorEtcDetail;

        String PK =
          dto.ItemNo.replace('\n', ' ') +
          dto.DwgNo.replace('\n', ' ') +
          dto.UseCust +
          dto.BOM +
          dto.Company;
        ast.PK__c = PK.deleteWhitespace();
        liUpsertAsset.add(ast);
        liFilterDTO.add(dto);
      }
      liSealDTO = liFilterDTO;

      /* Seal Upsert */
      if (!liUpsertAsset.isEmpty()) {
        List<Database.UpsertResult> liUpsertResult = Database.upsert(
          liUpsertAsset,
          Asset.PK__c,
          false
        );
        List<Asset> liUpdateStatus = new List<Asset>();
        for (Integer i = 0; i < liUpsertResult.size(); i++) {
          Database.UpsertResult dur = liUpsertResult[i];
          ResultDetail rd = new ResultDetail();
          SealDTO dto = liSealDTO[i];
          rd.ItemNo = dto.ItemNo;
          rd.DwgNo = dto.DwgNo;
          rd.UseCust = dto.UseCust;
          rd.BOM = dto.BOM;
          rd.Company = dto.Company;
          rd.errors = new List<String>();

          rd.operation = dur.isCreated() ? 'insert' : 'update';

          if (dur.isSuccess()) {
            if (dur.isCreated()) {
              liUpdateStatus.add(new Asset(Id = dur.getId(), Status = '신규'));
            }
            rd.success = true;
          } else {
            rd.success = false;
            for (Database.Error err : dur.getErrors()) {
              rd.errors.add(err.getMEssage());
            }
          }

          response.results.add(rd);
        }

        if (liUpdateStatus.size() > 0)
          update liUpdateStatus;
      }

      /* Response Result Count */
      Integer successCount = 0;
      Integer failureCount = 0;
      for (ResultDetail r : response.results) {
        if (r.success)
          successCount++;
        else
          failureCount++;
      }
      response.successCount = successCount;
      response.failureCount = failureCount;

      /* Log 생성 */
      Log.LogWrapper lw = new Log.LogWrapper();
      lw.recordTypeId = recordTypeId;
      lw.method = req.httpMethod;
      lw.endpoint = req.requestURI;
      lw.requestBody = req.requestBody.toString();
      lw.requestTime = requestTime;
      lw.relatedObject = 'Asset';
      lw.className = CLASSNAME;
      lw.status = 'Success';
      lw.statusCode = String.valueOf(response.status);
      lw.responseBody = response.toString();
      lw.responseTime = Datetime.now();
      Log.createLog(lw);

      return response;
    } catch (Exception e) {
      res.statusCode = 500;
      response.status = 500;
      response.message = 'Internal Server Error / ' + e.getMessage();
      response.timestamp = Datetime.now().format('yyyy-MM-dd HH:mm:ss');
      response.results = null;

      Log.LogWrapper lw = new Log.LogWrapper();
      lw.recordTypeId = recordTypeId;
      lw.method = req.httpMethod;
      lw.status = 'Error';
      lw.statusCode = String.valueOf(response.status);
      lw.endpoint = req.requestURI;
      lw.requestBody = req.requestBody.toString();
      lw.requestTime = requestTime;
      lw.responseBody = response.toString();
      lw.responseTime = Datetime.now();
      lw.relatedObject = 'Asset';
      lw.errorMessage = 'System Exception';
      lw.exceptionMessage = e.getMessage();
      lw.className = CLASSNAME;
      Log.createLog(lw);

      return response;
    }
  }

  global class SealDTO {
    public String CRMSealId;
    public String CoCd;
    public String Plant;
    public String Unit;
    public String ItemNo;
    public String Dende;
    public Integer EquipQty;
    public Integer SealQty;
    public Integer PumpQty;
    public Integer MixerQty;
    public String OEM;
    public String PumpType;
    public String Model;
    public String BOM;
    public String DwgNo;
    public String DwgRev;
    public String InnerSealType;
    public String OuterSealType;
    public Decimal InnerSealSize;
    public String InnerSealSizeUnit;
    public Decimal OuterSealSize;
    public String OuterSealSizeUnit;
    public String InnerSealMatl;
    public String OuterSealMatl;
    public String PipePlan;
    public String Service;
    public String Product;
    public String SG;
    public String Viscosty;
    public String CviscostyUnit;
    public String TempRtd;
    public String TempMin;
    public String TempMax;
    public String VaporPressure;
    public String VaporPressureUnit;
    public String SuctionPressure;
    public String SuctionPressureMin;
    public String SuctionPressureMax;
    public String SuctionPressureUnit;
    public String DischargePressure;
    public String DischargePressureMin;
    public String DischargePressureMax;
    public String DischargePressureUnit;
    public String ChamberPressureRtd;
    public String ChamberPressureMin;
    public String ChamberPressureMax;
    public String ChamberPressureUnit;
    public String RPM;
    public String Rotation;
    public Decimal ShaftSize;
    public String ShaftSizeUnit;
    public String Company;
    public String CustRemark;
    public String ERJobNo;
    public Integer ERJobSeq;
    public String CustCd;
    public String UseCust;
    //Use_Cust_Qrc_Div__c > F_Use_Cust_Qrc_Div__c로 변경으로 인해 사용X (26.05.14)
    // public String UseCustQrcDiv;
    public String SoNo;
    public Integer SoSeq;
    public String EquipType;
    public String TempUnit;
    public String SealListName; // 2026-03-05 수정 > 신규 컬럼 추가
    public String CompetitorYn; // 2026-05-19 수정 > 경쟁사 여부 ('Y'/'N')
    public String Competitor; // 2026-05-19 수정 > 경쟁사
    public String CompetitorEtcDetail; // 2026-05-19 수정 > 경쟁사 상세(ETC)
  }

  global class ApiResponse {
    public Integer status;
    public String message;
    public Long successCount;
    public Long failureCount;
    public List<ResultDetail> results;
    public String timestamp;
  }

  global class ResultDetail {
    public String ItemNo;
    public String DwgNo;
    public String UseCust;
    public String BOM;
    public String Company;
    public Boolean success;
    public String operation;
    public List<String> errors;
  }
}
