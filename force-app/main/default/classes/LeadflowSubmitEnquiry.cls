public with sharing class LeadflowSubmitEnquiry {
    public class Request {
        @InvocableVariable(label='First name') public String firstName;
        @InvocableVariable(label='Last name' required=true) public String lastName;
        @InvocableVariable(label='Company' required=true) public String company;
        @InvocableVariable(label='Email' required=true) public String email;
        @InvocableVariable(label='Enquiry summary' required=true) public String summary;
        @InvocableVariable(label='Customer confirmed' required=true) public Boolean confirmed;
    }
    public class Result {
        @InvocableVariable(label='Saved') public Boolean saved;
        @InvocableVariable(label='Message') public String message;
    }
    @InvocableMethod(label='Submit Leadflow Enquiry' description='Create a new customer enquiry after confirmation. Validates required details and email extension. The existing Lead trigger creates the follow-up. Does not read or update existing Leads.')
    public static List<Result> submit(List<Request> requests) {
        Set<String> extensions = new Set<String>([SELECT Body FROM StaticResource WHERE Name='LeadflowEmailExtensions' LIMIT 1].Body.toString().split('\n'));
        List<Result> results = new List<Result>();
        List<Lead> leads = new List<Lead>();
        List<Integer> positions = new List<Integer>();
        for (Request input : requests) {
            Result result = new Result(); result.saved = false;
            results.add(result);
            if (input == null || input.confirmed != true) {
                result.message = 'Ask the customer to confirm the enquiry before submitting.';
                continue;
            }
            if (String.isBlank(input.lastName) || String.isBlank(input.company) || String.isBlank(input.email) || String.isBlank(input.summary)) {
                result.message = 'Last name, company, email and enquiry summary are required.';
                continue;
            }
            String email = input.email.trim();
            String extension = email.substringAfterLast('.').toLowerCase();
            if (!Pattern.matches('[^\\s@]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+', email)
                || !extensions.contains(extension) || email.substringBefore('@').contains('..')
                || email.startsWith('.') || email.substringBefore('@').endsWith('.')) {
                result.message = 'Please enter a valid email address and check its extension, for example test@test.com.';
                continue;
            }
            if ((input.firstName != null && input.firstName.length() > 40) || input.lastName.length() > 80 || input.company.length() > 255 || email.length() > 80 || input.summary.length() > 500) {
                result.message = 'Shorten the supplied details; the enquiry summary must be at most 500 characters.';
                continue;
            }
            leads.add(new Lead(FirstName=input.firstName, LastName=input.lastName.trim(), Company=input.company.trim(), Email=email,
                Description=input.summary.trim(), OwnerId=(Id)System.Label.Leadflow_Enquiry_Owner));
            positions.add(results.size()-1);
        }
        if (!leads.isEmpty()) {
            Database.SaveResult[] saved = Database.insert(leads, false, AccessLevel.USER_MODE);
            for (Integer i=0;i<saved.size();i++) {
                Result result = results[positions[i]];
                result.saved = saved[i].isSuccess();
                result.message = result.saved ? 'Your enquiry was saved and a follow-up was scheduled for tomorrow.'
                    : 'The enquiry could not be saved. No success is confirmed. Please contact the sales team or try again.';
            }
        }
        return results;
    }
}