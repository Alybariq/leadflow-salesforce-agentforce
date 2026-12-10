trigger LeadflowAutoFollowUp on Lead (after insert) {
    // Creation only: editing a lead never schedules another automatic task.
    String openStatus = [SELECT MasterLabel FROM TaskStatus
                         WHERE IsClosed = false ORDER BY IsDefault DESC LIMIT 1].MasterLabel;
    List<Task> followUps = new List<Task>();
    for (Lead lead : Trigger.new) {
        if (!lead.IsConverted) {
            // A lead queue need not support Tasks. Fall back to the lead creator.
            Id taskOwner = lead.OwnerId.getSObjectType() == User.SObjectType
                ? lead.OwnerId : lead.CreatedById;
            followUps.add(new Task(
                WhoId = lead.Id,
                OwnerId = taskOwner,
                Subject = 'Follow up on enquiry',
                ActivityDate = Date.today().addDays(1),
                Status = openStatus,
                Description = 'Automatically created by Leadflow. Review the customer enquiry and follow up.'
            ));
        }
    }
    // Atomic save: a successful enquiry save guarantees its follow-up exists.
    if (!followUps.isEmpty()) { insert followUps; }
}