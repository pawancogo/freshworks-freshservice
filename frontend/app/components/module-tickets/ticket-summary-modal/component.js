import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { SR_TYPES } from 'freshservice/constants/ticket';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class AppComponentsTicketSummaryModalComponent extends Component {
	@service store;
	@service flashMessages;
	@service intl;
	@service conversation;
	@service currentAccount;
	@service currentUser;
	@service('sockets.ticket-details-modal-rts') ticketDetailsModalRts;

	@tracked ticketData;
	@tracked requestedItems = [];
	@tracked hasConversations = false;
	@tracked currentSiIndex = this.args.curentSiIndex;
	@tracked currentSiId = this.args.ticketConfig?.displayId;

	constructor() {
		super(...arguments)
		this.loadTicketData.perform();
	}

	get isFromTktDetailsFreddySuggestion() {
		return this.args.sourceLocation === "ticketFreddySimilarIncidents";
	}

	get similarIncidentsList() {
        return this.args.similarIncidentsList;
    }

	get showEmailDeliveryFailedAlert() {
		return this.args.ticketConfig.emailNotificationFailure;
	}

	handleError(e) {
		if(e.code === HTTP_STATUS_CODES.Forbidden || e.code === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		} else if (Number(e.errors?.[0]?.status) === HTTP_STATUS_CODES.Forbidden) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			this.args.backButtonClickHandler?.();	// Trigger the back button callback if it is defined
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@(task(function*(ticketId) {
		let currentTicketId = ticketId || this.args.ticketConfig.displayId;
		yield this.store.findRecord('ticket', currentTicketId, {
			reload: true,
			include: 'requester, phone, stats'
		}).then((ticketData) => {
			this.ticketData = ticketData;
			if (this.canShowSummary) {
				this.initRTS();
			}
			if (!this.isFromTktDetailsFreddySuggestion && SR_TYPES.includes(this.ticketData.type)) {
				this.fetchRequestedItems.perform()
			}
		}).catch(this.handleError.bind(this));

	})) loadTicketData

	@(task(function*() {
		let response = yield this.args.ticketConfig.getRequestedItems();
		this.requestedItems = response;
	})) fetchRequestedItems

	@action
	conversationsCallback(count){
		this.hasConversations = (count > 0);
	}

	@action
	gotoPrevIncident() {
		this.conversation.removeAnnotationEventListener();
		this.currentSiIndex -= 1;
		this.currentSiId = this.similarIncidentsList?.objectAt(this.currentSiIndex)?.displayId;
		this.loadTicketData.perform(this.currentSiId);
	}

	@action
	gotoNextIncident() {
		this.conversation.removeAnnotationEventListener();
		this.currentSiIndex += 1;
		this.currentSiId = this.similarIncidentsList?.objectAt(this.currentSiIndex)?.displayId;
		this.loadTicketData.perform(this.currentSiId);
	}

	@action
	onClickBackButton() {
		this.args.backButtonClickHandler();
	}

	initRTS() {
		this.ticketDetailsModalRts.initializeRTSConnection(this.ticketData.displayId);
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.ticketDetailsModalRts.closeRTSConnection(shouldCloseSocket);
			this.ticketDetailsModalRts.resetFreddyRtsInstance();
		} catch(error) {
			/* eslint-disable no-console */
			console.error("Destroy RTS ERROR:", error.message);
		}
	}

	get canShowSummary() {
		return !this.ticketData.isSharedWithoutModuleAccess && this.currentAccount.isTicketSummaryEnabled
			&& (this.currentAccount.skipFreddyAddonCheck || (this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasScopedAbilities(['ticket_summary_generator'], this.ticketData)))
			&& (this.ticketData.summary || this.canGenerateSummary);
	}

	get canGenerateSummary() {
		return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.ticketData)
			&& !this.ticketData.archived
			&& !this.ticketData.deleted
			&& !this.ticketData.spam;
	}

	get isFreddyEnabledForResolutionNotes() {
		return this.currentAccount.isTicketResolutionNotesEnabled
				&& (this.currentAccount.skipFreddyAddonCheck || (this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasScopedAbilities(['resolution_notes_generator'], this.ticketData)));
	}

	@action
	onModalClose() {
		this.args.closeModal?.();
		this.destroyRTS();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
	}
}
