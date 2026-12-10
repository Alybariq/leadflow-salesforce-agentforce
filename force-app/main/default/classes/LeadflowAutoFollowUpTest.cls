@IsTest
private class LeadflowAutoFollowUpTest {
    @IsTest static void createsOneTaskDueTomorrow() {
        Lead lead = new Lead(LastName='Automation Demo', Company='Example Studio', Description='Please send pricing.');
        Test.startTest();
        insert lead;
        lead.Description = 'Updated enquiry';
        update lead;
        Test.stopTest();
        List<Task> tasks = [SELECT WhoId, OwnerId, Subject, ActivityDate, IsClosed FROM Task WHERE WhoId=:lead.Id];
        System.assertEquals(1, tasks.size(), 'Updates must not create duplicate automatic tasks');
        System.assertEquals(lead.Id, tasks[0].WhoId);
        System.assertEquals(UserInfo.getUserId(), tasks[0].OwnerId);
        System.assertEquals('Follow up on enquiry', tasks[0].Subject);
        System.assertEquals(Date.today().addDays(1), tasks[0].ActivityDate);
        System.assertEquals(false, tasks[0].IsClosed);
    }
    @IsTest static void handlesBulkEnquiries() {
        List<Lead> leads = new List<Lead>();
        for (Integer i=0; i<200; i++) {
            leads.add(new Lead(LastName='Bulk Demo '+i, Company='Example Studio'));
        }
        Test.startTest();
        insert leads;
        Test.stopTest();
        Set<Id> leadIds = new Map<Id,Lead>(leads).keySet();
        List<Task> tasks = [SELECT WhoId, ActivityDate FROM Task WHERE WhoId IN :leadIds];
        System.assertEquals(200, tasks.size());
        Set<Id> linkedLeads = new Set<Id>();
        for (Task task : tasks) {
            linkedLeads.add(task.WhoId);
            System.assertEquals(Date.today().addDays(1), task.ActivityDate);
        }
        System.assertEquals(200, linkedLeads.size(), 'Exactly one follow-up per lead');
    }
}