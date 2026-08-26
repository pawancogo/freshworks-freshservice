import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { ALERT_SOURCE_ID, JOURNEY_SOURCE_ID } from 'freshservice/constants/ticket';
import { getClosureStatusValuesByModule } from 'freshservice/constants/property';
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import { ticketShowSuggestions } from 'freshservice/utils/tcpr/freddy-suggestions';

export default class DetailsTabContentComponent extends Component {
    @service currentAccount;
    @service currentUser;
    @service shareableEntity;
    @service workspaces;
    @service marketplaceAdapter;

    @tracked showConversationTitle = false;
    @tracked conversationsCount;

    @tracked recentlyAddedConversation = null;
    @tracked canRenderGrantShareModal = false;
    @tracked previewAttachmentContext = null;
    @tracked attachment = null;
    @tracked requestedItemsFetchSuccess = false;

    get ticketModel() {
        return this.args.model;
    }

    get isArchived() {
        return this.ticketModel.archived;
    }

    get isJourneySource() {
        return this.ticketModel.source === JOURNEY_SOURCE_ID;
    }

    get canLoadRequestedItems() {
        return this.ticketModel.isServiceRequest && this.currentAccount.hasFeature('service_catalog');
    }

    get canLoadAlerts() {
			const isAlertSource = this.ticketModel.currentSource === ALERT_SOURCE_ID;
			const hasAlertManagementFeature = this.currentAccount.hasFeature('alert_management');

			if (this.currentAccount.hasTempFeature('itom_dis_alert_inc')) {
				return !this.ticketModel.isSharedWithoutModuleAccess && hasAlertManagementFeature && (isAlertSource || this.ticketModel.isAlertsAttached);
			} else {
				return !this.ticketModel.isSharedWithoutModuleAccess && hasAlertManagementFeature && isAlertSource;
			}
    }

    get canShowDescription() {
        return (this.ticketModel.description || this.ticketModel.attachments.length || this.ticketModel.cloudFiles.length || this.ticketModel.phoneCallData || this.ticketModel.employeeOnboardingData || this.ticketModel.employeeOffboardingData) ? true : false;
    }

    get isITWorkspace() {
      return isITWorkspaceType(this.workspaces.getWorkspaceObjectById(this.ticketModel.workspaceId));
    }

    get canEditSummary() {
        return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.ticketModel)
            && !this.isArchived
            && !this.ticketModel.deleted
            && !this.ticketModel.spam;
    }

    get canShowSummary() {
        return !this.ticketModel.isSharedWithoutModuleAccess && this.currentAccount.isTicketSummaryEnabled
            && (this.currentAccount.skipFreddyAddonCheck || (this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasScopedAbilities(['ticket_summary_generator'], this.ticketModel)))
            && (this.ticketModel.summary || this.canEditSummary);
    }

    get showEmailDeliveryAlert() {
        return !this.ticketModel.isSharedWithoutModuleAccess && this.args.model.emailNotificationFailure;
    }

    get canDeleteAttachment() {
        return !this.isArchived && this.currentUser.hasScopedAbilities(["edit_ticket_properties"], this.ticketModel);
    }

    get closureStatuses() {
        return getClosureStatusValuesByModule('ticket');
    }

    get canAddNewSharer() {
        return this.shareableEntity.canAddNewSharer(this.ticketModel, 'ticket');
    }

    get isInvalidTicket() {
        return this.ticketModel.spam || this.ticketModel.deleted;
    }

    get canShowFreddySuggestions() {
      return (
        ticketShowSuggestions.call(this, this.ticketModel) &&
        Boolean(this.ticketModel.subject || this.ticketModel.description?.string)
      );
    }

    get mkpExpandsTktDesc() {
        return this.marketplaceAdapter.interfaceFormProperties.ticket['expandTicketDescription-click'];
    }

    get canShowMkpTicketAttachment() {
        return !this.marketplaceAdapter.interfaceFormProperties.ticket["attachments-hidden"];
    }

    get canShowAttachmentWidget() {
        return  this.canLoadRequestedItems &&
                this.requestedItemsFetchSuccess &&
                !this.isArchived &&
                !this.ticketModel.isSharedWithoutModuleAccess;
    }

    @action
    onDescCollapse() {
        this.marketplaceAdapter.setInterfaceProperties('ticket', 'expandTicketDescription-click', false);
    }

    @action
	conversationsCallback(count){
        this.conversationsCount = count;
        this.showConversationTitle = (count < 0);
	}

	/**
	 * Method to check and open the Modal to share the ticket to users.
	 * once conversation added, if some user added via @mention doesn't have access to ticket(not even share access)
	 * render the GrantEntityModal suggestion modal, to share ticket to them
	 * don't show this modal - if coversation created using closed status or for spam and deleted ticket
	 * @param {*} recentConversation - conversations
	 * @param {*} statusId - ticket status id
	 */

	@action
	openGrantShareAccessModal({ recentConversation, statusId, isUserAtMentioned }) {
		let isConversationCreatedWithClosedStatus = statusId && [this.closureStatuses.resolved, this.closureStatuses.closed].includes(statusId);
		if(!this.isInvalidTicket && isUserAtMentioned && !isConversationCreatedWithClosedStatus ) {
			this.recentlyAddedConversation = recentConversation;
			this.canRenderGrantShareModal = true;
		}
	}

	@action
	closeGrantShareAccessModal() {
		this.recentConversation = null;
		this.canRenderGrantShareModal = false;
	}

    @action
    onClickAttachment(context, attachment) {
        this.previewAttachmentContext = context;
        this.attachment = attachment;
    }

    @action
    afterRequestedItemsFetch() {
        this.requestedItemsFetchSuccess = true;
    }

}
