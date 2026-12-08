public with sharing class zz_Clvs_RememberCallout {

    /*
        - client_id
        - client_secret
        - EndPointUrl setup -> 사용시 수정
    */
    public static HttpRequest setup(){
        RememberAccessInfo__c CustomSetupOBJ = RememberAccessInfo__c.getInstance();
        String client_id     = CustomSetupOBJ.ClientKey__c;
        String client_secret = CustomSetupOBJ.SecretKey__c;
        String endPointUrl   = CustomSetupOBJ.EndPointUrl__c;
        
        HttpRequest req = new HttpRequest();
        req.setMethod('GET');
        req.setEndpoint(endPointUrl);
        req.setHeader('API-CLIENT-ID', client_id);
        req.setHeader('API-CLIENT-SECRET', client_secret);
        req.setHeader('Content-Length', '0');
        return req;        
    }

    // req 이후 response만 반환
    public static HttpResponse send(HttpRequest req){
        Http http = new Http();
        HttpResponse res = http.send(req);
        return res;
    }

    //API 요청 Date Time 형식으로 변환하는 메소드
    public static Datetime parseISO8601(String dateStr) {

        String[] dateTimeOffsetSplit = dateStr.split('T');
        String datePart = dateTimeOffsetSplit[0];                  // '2017-10-03'
        String timePart = dateTimeOffsetSplit[1].substring(0, 12); // '10:42:50.000'

        Datetime actualDatetime = Datetime.valueOf(datePart + ' ' + timePart);
        System.debug('Converted KST Datetime: ' + actualDatetime);

        return actualDatetime;

    }

    
    // 한글이 포함되어 있는지 확인하는 메소드
    public static Boolean containsHangul(String input) {

        String regexHangul = '[\\uac00-\\ud7af]';
        Pattern pattern = Pattern.compile(regexHangul);
        Matcher matcher = pattern.matcher(input);
        
        return matcher.find();  // 한글이 포함되면 true
    }
}