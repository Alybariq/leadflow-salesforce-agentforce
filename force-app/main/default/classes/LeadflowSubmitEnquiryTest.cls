@IsTest private class LeadflowSubmitEnquiryTest {
    static LeadflowSubmitEnquiry.Request request(String email) {
        LeadflowSubmitEnquiry.Request r = new LeadflowSubmitEnquiry.Request();
        r.firstName='Demo';r.lastName='Customer';r.company='Example';r.email=email;r.summary='Requests a CRM demo and pricing.';r.confirmed=true;return r;
    }
    @IsTest static void createsLeadAndAutomaticTask() {
        LeadflowSubmitEnquiry.Result result=LeadflowSubmitEnquiry.submit(new List<LeadflowSubmitEnquiry.Request>{request('demo@example.com')})[0];
        System.assertEquals(true,result.saved);
        Lead lead=[SELECT Id,Description,OwnerId FROM Lead LIMIT 1];
        System.assertEquals('Requests a CRM demo and pricing.',lead.Description);
        System.assertEquals((Id)System.Label.Leadflow_Enquiry_Owner,lead.OwnerId);
        Task task=[SELECT ActivityDate,OwnerId FROM Task WHERE WhoId=:lead.Id LIMIT 1];
        System.assertEquals(Date.today().addDays(1),task.ActivityDate);
        System.assertEquals(lead.OwnerId,task.OwnerId);
    }
    @IsTest static void rejectsInvalidDetailsAndUnconfirmedSubmission() {
        List<LeadflowSubmitEnquiry.Request> inputs=new List<LeadflowSubmitEnquiry.Request>();
        for(String email:new List<String>{'a@example.con','a@example','a@@example.com','a@-example.com','a b@example.com'}) inputs.add(request(email));
        LeadflowSubmitEnquiry.Request missing=request('a@example.com');missing.company='';inputs.add(missing);
        LeadflowSubmitEnquiry.Request unconfirmed=request('a@example.com');unconfirmed.confirmed=false;inputs.add(unconfirmed);
        LeadflowSubmitEnquiry.Request longSummary=request('a@example.com');longSummary.summary='x'.repeat(501);inputs.add(longSummary);
        inputs.add(null);
        for(LeadflowSubmitEnquiry.Result result:LeadflowSubmitEnquiry.submit(inputs)) System.assertEquals(false,result.saved);
        System.assertEquals(0,[SELECT count() FROM Lead]);System.assertEquals(0,[SELECT count() FROM Task]);
    }
    @IsTest static void supportsMixedBulkRequests() {
        List<LeadflowSubmitEnquiry.Result> results=LeadflowSubmitEnquiry.submit(new List<LeadflowSubmitEnquiry.Request>{request('a@example.ma'),request('a@example.con'),request('a@example.fr')});
        System.assertEquals(true,results[0].saved);System.assertEquals(false,results[1].saved);System.assertEquals(true,results[2].saved);
        System.assertEquals(2,[SELECT count() FROM Lead]);System.assertEquals(2,[SELECT count() FROM Task]);
    }
    @IsTest static void createsAsDedicatedAgentWithLimitedPermissions() {
        User agent=new User(FirstName='Test',LastName='Enquiry Agent',Alias='lftest',Email='agent@example.com',
            Username='leadflow.test.'+UserInfo.getOrganizationId()+'.'+DateTime.now().getTime()+'@example.invalid',
            ProfileId=[SELECT Id FROM Profile WHERE Name='Einstein Agent User' LIMIT 1].Id,
            TimeZoneSidKey='Africa/Casablanca',LocaleSidKey='en_US',EmailEncodingKey='UTF-8',LanguageLocaleKey='en_US');
        insert agent;
        insert new PermissionSetAssignment(AssigneeId=agent.Id,PermissionSetId=[SELECT Id FROM PermissionSet WHERE Name='Leadflow_Service_Agent' LIMIT 1].Id);
        System.runAs(agent) {
            LeadflowSubmitEnquiry.Result result=LeadflowSubmitEnquiry.submit(new List<LeadflowSubmitEnquiry.Request>{request('limited@example.com')})[0];
            System.assertEquals(true,result.saved,result.message);
        }
        System.assertEquals(1,[SELECT count() FROM Lead]);
        System.assertEquals(1,[SELECT count() FROM Task]);
    }
}