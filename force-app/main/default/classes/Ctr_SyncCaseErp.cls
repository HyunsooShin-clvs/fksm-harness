public with sharing class Ctr_SyncCaseErp {
  
  public class Request {
    @InvocableVariable(required=true)
    public Id recordId;
  }
  
  public class Response {
    @InvocableVariable
    public Boolean isSuccess;
    
    @InvocableVariable
    public String message;
    
    @InvocableVariable
    public Integer statusCode;
  }
  
  
  @InvocableMethod(label='고객불만 ERP 전송' description='고객불만 ERP 전송' callout=true)
  public static List<Response> caseToErp(List<Request> requests) {
    String SYNC_FLAG = 'C';
    List<Response> responses = new List<Response>();
    
    if (requests == null || requests.isEmpty()) {
      return responses;
    }
    
    Request req = requests[0];
    
    Response res = new Response();
    
    try {
      Map<String, Object> result = Client_Case.requestApi(req.recordId, SYNC_FLAG);
      
      res.isSuccess  = 'success'.equals(result?.get('status'));
      res.message    = (String) result?.get('message');
      res.statusCode = (Integer) result?.get('statusCode');
      
    } catch (Exception e) {
      res.isSuccess  = false;
      res.message    = e.getMessage();
      res.statusCode = 500;
    }
    
    responses.add(res);
    return responses;
  }
}