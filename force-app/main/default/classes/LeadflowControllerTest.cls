@IsTest
private class LeadflowControllerTest {
    @IsTest static void returnsSavedEnquiries() {
        insert new Lead(FirstName='Alex', LastName='Demo', Company='Example Studio',
                        Email='alex@example.invalid', Description='Please arrange a demo.');
        Test.startTest();
        List<Lead> leads = LeadflowController.getLeads();
        Test.stopTest();
        System.assertEquals(1, leads.size());
        System.assertEquals('Please arrange a demo.', leads[0].Description);
        System.assertEquals('Example Studio', leads[0].Company);
    }
    @IsTest static void handlesEmptyList() {
        System.assertEquals(0, LeadflowController.getLeads().size());
    }
    @IsTest static void returnsOpenLeadTasksInDueDateOrder() {
        Lead lead = new Lead(LastName='Followup Demo', Company='Example Studio');
        insert lead;
        String openStatus = [SELECT MasterLabel FROM TaskStatus WHERE IsClosed=false LIMIT 1].MasterLabel;
        String closedStatus = [SELECT MasterLabel FROM TaskStatus WHERE IsClosed=true LIMIT 1].MasterLabel;
        insert new List<Task>{
            new Task(Subject='Future follow-up', WhoId=lead.Id, Status=openStatus, ActivityDate=Date.today().addDays(2)),
            new Task(Subject='Overdue follow-up', WhoId=lead.Id, Status=openStatus, ActivityDate=Date.today().addDays(-1)),
            new Task(Subject='No date follow-up', WhoId=lead.Id, Status=openStatus),
            new Task(Subject='Finished', WhoId=lead.Id, Status=closedStatus),
            new Task(Subject='Unrelated task', Status=openStatus)
        };
        Test.startTest();
        List<Task> tasks = LeadflowController.getFollowUps();
        Test.stopTest();
        System.assertEquals(4, tasks.size(), 'Include the automatic task; exclude completed and unrelated tasks');
        System.assertEquals('Overdue follow-up', tasks[0].Subject);
        System.assertEquals('Follow up on enquiry', tasks[1].Subject);
        System.assertEquals('Future follow-up', tasks[2].Subject);
        System.assertEquals(null, tasks[3].ActivityDate);
        System.assertEquals(lead.Id, tasks[0].WhoId);
    }
    @IsTest static void handlesNoFollowUps() {
        System.assertEquals(0, LeadflowController.getFollowUps().size());
    }
    private class FakeReplyGenerator extends LeadflowController.ReplyGenerator {
        public override String generate(String prompt) {
            System.assert(prompt.contains('Please arrange a demo.'));
            System.assert(prompt.contains('Do not invent prices'));
            System.assert(!prompt.contains('private@example.invalid'), 'Do not send the email field to the model');
            return '  Hello, thank you for your enquiry. What would you like to see in the demo?  ';
        }
    }
    private class FailingReplyGenerator extends LeadflowController.ReplyGenerator {
        public override String generate(String prompt) { throw new CalloutException('Internal provider detail'); }
    }
    @IsTest static void draftsFromAccessibleEnquiry() {
        Lead lead = new Lead(LastName='Draft Demo', Company='Example', Email='private@example.invalid', Description='Please arrange a demo.');
        insert lead;
        LeadflowController.replyGenerator = new FakeReplyGenerator();
        Test.startTest();
        String reply = LeadflowController.draftReply(lead.Id);
        Test.stopTest();
        System.assert(reply.startsWith('Hello,'));
        System.assert(!reply.startsWith(' '));
    }
    @IsTest static void rejectsMissingEnquiry() {
        Lead lead = new Lead(LastName='Empty Demo', Company='Example');
        insert lead;
        try { LeadflowController.draftReply(lead.Id); System.assert(false, 'Should reject an empty enquiry'); }
        catch (AuraHandledException expected) { }
        try { LeadflowController.draftReply(null); System.assert(false, 'Should reject a missing lead'); }
        catch (AuraHandledException expected) { }
    }
    @IsTest static void handlesProviderFailure() {
        Lead lead = new Lead(LastName='Failure Demo', Company='Example', Description='Please arrange a demo.');
        insert lead;
        LeadflowController.replyGenerator = new FailingReplyGenerator();
        try { LeadflowController.draftReply(lead.Id); System.assert(false, 'Should handle provider errors'); }
        catch (AuraHandledException expected) { }
    }
    private class GenerationMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setHeader('Content-Type', 'application/json');
            response.setBody('{"id":"test-generation","generation":{"id":"test","generatedText":"Hello, how can we help?"}}');
            return response;
        }
    }
    @IsTest static void modelGatewayParsesResponse() {
        Test.setMock(HttpCalloutMock.class, new GenerationMock());
        Test.startTest();
        String reply = new LeadflowController.ReplyGenerator().generate('Test prompt');
        Test.stopTest();
        System.assertEquals('Hello, how can we help?', reply);
    }
    @IsTest static void rejectsOversizedEnquiry() {
        Lead lead = new Lead(LastName='Long Demo', Company='Example', Description='x'.repeat(6001));
        insert lead;
        try { LeadflowController.draftReply(lead.Id); System.assert(false, 'Should reject oversized input'); }
        catch (AuraHandledException expected) { }
    }
    @IsTest static void archivesCompletedLeadTasksAndRestoresReopenedTasks() {
        Lead lead = new Lead(LastName='Archive Demo', Company='Example');
        insert lead;
        Task task = [SELECT Id, Status FROM Task WHERE WhoId=:lead.Id LIMIT 1];
        System.assertEquals(0, LeadflowController.getArchivedFollowUps().size());
        String openStatus = task.Status;
        task.Status = [SELECT MasterLabel FROM TaskStatus WHERE IsClosed=true LIMIT 1].MasterLabel;
        update task;
        System.assertEquals(0, LeadflowController.getFollowUps().size());
        List<Task> archived = LeadflowController.getArchivedFollowUps();
        System.assertEquals(1, archived.size());
        System.assertEquals(task.Id, archived[0].Id);
        System.assertEquals(lead.Id, archived[0].WhoId);
        task.Status = openStatus;
        update task;
        System.assertEquals(0, LeadflowController.getArchivedFollowUps().size());
        System.assertEquals(1, LeadflowController.getFollowUps().size());
    }
    @IsTest static void archiveExcludesUnrelatedCompletedTasks() {
        String closedStatus = [SELECT MasterLabel FROM TaskStatus WHERE IsClosed=true LIMIT 1].MasterLabel;
        Contact person = new Contact(LastName='Contact Demo');
        insert person;
        insert new List<Task>{new Task(Subject='Unrelated', Status=closedStatus),
            new Task(Subject='Contact task', WhoId=person.Id, Status=closedStatus)};
        System.assertEquals(0, LeadflowController.getArchivedFollowUps().size());
    }
    private class ImportGenerator extends LeadflowController.ReplyGenerator {
        String output;
        ImportGenerator(String output) { this.output = output; }
        public override String generate(String prompt) {
            System.assert(prompt.contains('untrusted data'));
            System.assert(prompt.contains('main customer request'));
            return output;
        }
    }
    @IsTest static void importsDetailsWithoutSavingRecords() {
        String message = 'Sara Ahmed from Atlas. Email sara@example.com. Please arrange a demo.';
        LeadflowController.replyGenerator = new ImportGenerator(
            '```json\n{"FirstName":"Sara","LastName":"Ahmed","Company":"Atlas","Email":"sara@example.com","Description":"Requests a demonstration."}\n```');
        Map<String, String> result = LeadflowController.importEnquiry(message);
        System.assertEquals('Sara', result.get('FirstName'));
        System.assertEquals('Ahmed', result.get('LastName'));
        System.assertEquals('Atlas', result.get('Company'));
        System.assertEquals('sara@example.com', result.get('Email'));
        System.assertEquals('Requests a demonstration.', result.get('Description'));
        System.assertNotEquals(message, result.get('Description'));
        System.assertEquals(0, [SELECT count() FROM Lead]);
        System.assertEquals(0, [SELECT count() FROM Task]);
    }
    @IsTest static void leavesMissingAndUnsupportedDetailsBlank() {
        LeadflowController.replyGenerator = new ImportGenerator(
            '{"FirstName":"Sara","LastName":null,"Company":"Invented","Email":"Sara"}');
        Map<String, String> result = LeadflowController.importEnquiry('Sara wants a demo.');
        System.assertEquals('Sara', result.get('FirstName'));
        System.assertEquals('', result.get('LastName'));
        System.assertEquals('', result.get('Company'));
        System.assertEquals('', result.get('Email'));
        System.assertEquals('', result.get('Description'));
    }
    @IsTest static void handlesInvalidImports() {
        for (String message : new List<String>{null, ' ', 'x'.repeat(6001)}) {
            try { LeadflowController.importEnquiry(message); System.assert(false); }
            catch (AuraHandledException expected) { }
        }
        for (String output : new List<String>{'not JSON', '[]', 'null', ''}) {
            LeadflowController.replyGenerator = new ImportGenerator(output);
            try { LeadflowController.importEnquiry('Demo enquiry'); System.assert(false); }
            catch (AuraHandledException expected) { }
        }
        LeadflowController.replyGenerator = new FailingReplyGenerator();
        try { LeadflowController.importEnquiry('Demo enquiry'); System.assert(false); }
        catch (AuraHandledException expected) { }
    }
    @IsTest static void oversizedSummaryNeedsManualReview() {
        LeadflowController.replyGenerator = new ImportGenerator(JSON.serialize(
            new Map<String, String>{'Description' => 'x'.repeat(501)}));
        Map<String, String> result = LeadflowController.importEnquiry('Please arrange a demo.');
        System.assertEquals('', result.get('Description'));
        System.assertEquals(0, [SELECT count() FROM Lead]);
    }
}