import { isValidEmail } from 'c/emailValidation';
import importEnquiry from '@salesforce/apex/LeadflowController.importEnquiry';
import { LightningElement, wire } from 'lwc';
import getLeads from '@salesforce/apex/LeadflowController.getLeads';
import getFollowUps from '@salesforce/apex/LeadflowController.getFollowUps';
import getArchivedFollowUps from '@salesforce/apex/LeadflowController.getArchivedFollowUps';
import draftReply from '@salesforce/apex/LeadflowController.draftReply';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';

export default class LeadFollow extends NavigationMixin(LightningElement) {
    leads = [];
    loading = true;
    saving = false;
    error;
    wiredResult;
    successMessage;
    importing = false;
    importError;
    importNotice;
    get formDisabled() { return this.saving || this.importing; }
    get importDisabled() { return this.formDisabled || !this.importMessage.trim(); }
    async fillFormWithAI() {
        if (this.importDisabled) { return; }
        this.importing = true;
        this.importError = undefined;
        this.importNotice = undefined;
        this.successMessage = undefined;
        try {
            const details = await importEnquiry({ message: this.importMessage });
            this.template.querySelector('[data-create-form]')
                .querySelectorAll('lightning-input-field').forEach(field => {
                    field.value = details[field.fieldName] || '';
                });
            this.importNotice = 'Details filled. Description summarizes the customer request. Review the summary and complete missing required details before saving.';
        } catch (error) {
            this.importError = error.body?.message || 'Import failed. Please try again.';
        } finally { this.importing = false; }
    }
    showImport = false;
    importMessage = '';
    handleImportEnquiry() { this.showImport = !this.showImport; }
    handleImportMessage(event) { this.importMessage = event.target.value; }
    draftLeadName;
    draftText = '';
    draftError;
    drafting = false;
    showDraft = false;
    async generateDraft(event) {
        const lead = this.leads.find(item => item.Id === event.currentTarget.dataset.id);
        if (!lead || this.drafting) { return; }
        this.draftLeadName = lead.Name;
        this.draftText = '';
        this.draftError = undefined;
        this.showDraft = true;
        this.drafting = true;
        try { this.draftText = await draftReply({ leadId: lead.Id }); }
        catch (error) { this.draftError = error.body?.message || 'Could not draft a reply. Please try again.'; }
        finally {
            this.drafting = false;
            requestAnimationFrame(() => this.template.querySelector('[data-draft-editor]')?.focus());
        }
    }
    get hasDraftText() { return this.showDraft && !this.drafting && !this.draftError; }
    editDraft(event) { this.draftText = event.target.value; }
    closeDraft() { this.showDraft = false; this.draftText = ''; this.draftError = undefined; }

    showArchive = false;
    archivedFollowUps = [];
    archiveLoading = false;
    archiveError;
    get archiveButtonLabel() { return this.showArchive ? 'Hide archived follow-ups' : 'Show archived follow-ups'; }
    get archiveCards() { return this.archivedFollowUps.map(task => ({ ...task, leadName: task.Who?.Name || 'Lead' })); }
    get noArchivedFollowUps() { return !this.archiveLoading && !this.archiveError && !this.archivedFollowUps.length; }
    async toggleArchive() {
        this.showArchive = !this.showArchive;
        if (this.showArchive) { await this.loadArchive(); }
    }
    async loadArchive() {
        this.archiveLoading = true;
        this.archiveError = undefined;
        try { this.archivedFollowUps = await getArchivedFollowUps(); }
        catch (error) { this.archiveError = error.body?.message || 'Could not load archived follow-ups.'; }
        finally { this.archiveLoading = false; }
    }
    followUps = [];
    followUpsLoading = true;
    followUpsError;
    wiredFollowUps;

    @wire(getFollowUps)
    loadFollowUps(result) {
        this.wiredFollowUps = result;
        if (result.data) {
            this.followUps = result.data;
            this.followUpsError = undefined;
            this.followUpsLoading = false;
        } else if (result.error) {
            this.followUpsError = result.error.body?.message || 'Could not load follow-ups.';
            this.followUpsLoading = false;
        }
    }
    get followUpCards() {
        const now = new Date();
        const today = [now.getFullYear(), String(now.getMonth() + 1).padStart(2, '0'), String(now.getDate()).padStart(2, '0')].join('-');
        return this.followUps.map(task => {
            let timing = 'No due date';
            let badgeClass = 'timing timing-neutral';
            if (task.ActivityDate) {
                timing = task.ActivityDate < today ? 'Overdue' : task.ActivityDate === today ? 'Due today' : 'Upcoming';
                badgeClass = timing === 'Overdue' ? 'timing timing-overdue' : 'timing timing-upcoming';
            }
            const dueDateFormatted = task.ActivityDate ? task.ActivityDate.split('-').reverse().join('/') : '';
            return { ...task, leadName: task.Who?.Name || 'Lead', timing, badgeClass, dueDateFormatted };
        });
    }
    get followUpCount() { return this.followUps.length; }
    get noFollowUps() { return !this.followUpsLoading && !this.followUpsError && this.followUps.length === 0; }
    get refreshDisabled() { return this.loading || this.followUpsLoading; }
    async refreshFollowUps() {
        this.followUpsLoading = true;
        try {
            await refreshApex(this.wiredFollowUps);
            if (this.showArchive) { await this.loadArchive(); }
        }
        catch (error) { this.followUpsError = error.body?.message || 'Could not refresh follow-ups.'; }
        finally { this.followUpsLoading = false; }
    }
    openTask(event) {
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: event.currentTarget.dataset.id, objectApiName: 'Task', actionName: 'view'
        }});
    }

    @wire(getLeads)
    loadLeads(result) {
        this.wiredResult = result;
        if (result.data) {
            this.leads = result.data;
            this.error = undefined;
            this.loading = false;
        } else if (result.error) {
            this.error = result.error.body?.message || 'Could not load enquiries. Please refresh.';
            this.loading = false;
        }
    }
    get leadCount() { return this.leads.length; }
    get hasLeads() { return this.leads.length > 0; }
    get isEmpty() { return !this.loading && !this.error && !this.hasLeads; }
    emailValidationError;
    editEmailValidationError;
    validateEmail(event) {
        return isValidEmail(event.detail.fields.Email || '');
    }
    handleSubmit(event) {
        this.emailValidationError = undefined;
        this.successMessage = undefined;
        if (!this.validateEmail(event)) {
            event.preventDefault();
            this.emailValidationError = 'Please enter a valid email address and check the domain extension, for example test@test.com.';
            return;
        }
        this.saving = true;
    }
    handleError() { this.saving = false; }
    async handleSuccess() {
        this.saving = false;
        this.importMessage = '';
        this.importNotice = undefined;
        this.importError = undefined;
        this.showImport = false;
        this.successMessage = 'Enquiry saved. Follow-up automatically scheduled for tomorrow.';
        this.template.querySelector('[data-create-form]').querySelectorAll('lightning-input-field').forEach(field => field.reset());
        this.dispatchEvent(new ShowToastEvent({ title: 'Enquiry saved', message: 'A follow-up task has been scheduled for tomorrow.', variant: 'success' }));
        await this.refresh();
    }
    async refresh() {
        this.loading = true;
        try {
            await refreshApex(this.wiredResult);
            await this.refreshFollowUps();
        } catch (error) {
            this.error = error.body?.message || 'Could not refresh enquiries. Please try again.';
        } finally {
            this.loading = false;
        }
    }
    scheduleFollowUp(event) {
        const leadId = event.currentTarget.dataset.id;
        if (!this.leads.some(lead => lead.Id === leadId)) { return; }
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: { objectApiName: 'Task', actionName: 'new' },
            state: { defaultFieldValues: encodeDefaultFieldValues({
                WhoId: leadId,
                Subject: 'Follow up on enquiry'
            }) }
        });
    }
    editLeadId;
    editLeadName;
    editSaving = false;
    editLead(event) {
        const lead = this.leads.find(item => item.Id === event.currentTarget.dataset.id);
        if (!lead || this.editSaving) { return; }
        this.editEmailValidationError = undefined;
        this.editLeadId = lead.Id;
        this.editLeadName = lead.Name;
    }
    cancelEdit() { this.editLeadId = undefined; }
    handleEditSubmit(event) {
        this.editEmailValidationError = undefined;
        if (!this.validateEmail(event)) {
            event.preventDefault();
            this.editEmailValidationError = 'Please enter a valid email address and check the domain extension, for example test@test.com.';
            return;
        }
        this.editSaving = true;
    }
    handleEditError() { this.editSaving = false; }
    async handleEditSuccess() {
        this.editSaving = false;
        this.editLeadId = undefined;
        this.dispatchEvent(new ShowToastEvent({ title: 'Enquiry updated', message: 'Your changes were saved.', variant: 'success' }));
        await this.refresh();
    }
    openLead(event) {
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: event.currentTarget.dataset.id, objectApiName: 'Lead', actionName: 'view'
        }});
    }
}