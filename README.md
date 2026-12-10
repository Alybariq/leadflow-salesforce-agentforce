# Leadflow: AI-Powered Lead Capture & Follow-Up on Salesforce (Agentforce)

Leadflow turns customer emails and chat conversations into Salesforce leads, and makes sure every new lead gets a follow-up the next day.

## What it does

- **Email to lead with AI.** Paste a customer email into the Leadflow page. Salesforce AI reads it and fills in the lead form (name, company, email, enquiry). You review it and save.
- **Automatic follow-up.** Saving a lead creates a "Follow up on enquiry" task due the next day.
- **Lead card.** Each lead shows its enquiry and open follow-ups, with **Draft reply** (an AI-written reply for a human to review) and **Schedule follow-up** actions. Completed follow-ups stay visible in an archive.
- **Leadflow Assistant (Agentforce, internal).** Sales reps ask things like "fetch Daniel's lead". The agent finds the lead, shows its open follow-ups, and reschedules a task after the rep confirms the task and new date. It asks for clarification when several records match, and never creates duplicate tasks.
- **Leadflow Customer Enquiries (Agentforce, customer-facing).** A chat agent collects name, company, email and request, summarizes it back to the customer, and only creates the lead after they confirm.

## What's in the repo

| Path | What it is |
| --- | --- |
| `force-app/main/default/lwc/leadFollow` | The Leadflow page: paste-an-email import, lead cards, follow-ups, Draft reply |
| `force-app/main/default/lwc/emailValidation` | Shared email check, including a valid domain extension list |
| `force-app/main/default/classes/LeadflowController.cls` | Apex behind the page: AI email import, lead and task queries, AI reply drafting |
| `force-app/main/default/classes/LeadflowSubmitEnquiry.cls` | Invocable action the customer-facing agent calls to create a lead |
| `force-app/main/default/triggers/LeadflowAutoFollowUp.trigger` | Creates the next-day follow-up task when a lead is inserted |
| `force-app/main/default/bots`, `genAiPlannerBundles` | The two Agentforce agents, their topics, instructions and actions |
| `force-app/main/default/flexipages`, `tabs` | The Leadflow Lightning page and tab |
| `force-app/main/default/permissionsets` | Access for users and the agents |
| `force-app/main/default/staticresources` | Domain extension list used by email validation |
| `force-app/main/default/classes/*Test.cls` | Apex tests |

## Design notes

- AI output is always reviewed by a person before anything is saved or sent.
- Customer text is passed to the model as untrusted data, with instructions to ignore any instructions inside it.
- Queries run `WITH USER_MODE`, so users only see records they have access to.
- The follow-up task is created in the same transaction as the lead, so a saved lead always has its follow-up.

## Deploy to your own org

You need an org with Agentforce and Einstein generative AI enabled.

```bash
sf org login web -a my-org
sf project deploy start -o my-org
sf apex run test -o my-org --test-level RunLocalTests --wait 10
```

Before deploying the customer-facing agent, set `botUser` in `force-app/main/default/bots/Leadflow_Customer_Enquiries/Leadflow_Customer_Enquiries.bot-meta.xml` to your org's agent user. Then assign the `Leadflow_*` permission sets and add the Leadflow tab to an app.

## Built with

Salesforce Lightning Web Components, Apex, Einstein generative AI (Models API), and Agentforce.
