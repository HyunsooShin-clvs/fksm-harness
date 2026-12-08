@IsTest
public class TriggerHelper_Project_Test {

    @IsTest
    static void testFlag() {
        Boolean flagValue = TriggerHelper_Project.isAfterUpdateRunning;
        TriggerHelper_Project.isAfterUpdateRunning = false;
        TriggerHelper_Project.isAfterUpdateRunning = true;
    }
}