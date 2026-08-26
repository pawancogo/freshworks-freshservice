import Component from '@glimmer/component';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';

import { RESOLVED_STATUSES, TICKET_CREATED_DATE_CHECKER } from 'freshservice/constants/tickets/summary-constants';
import { SUMMARY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

export default class ModuleTicketsDetailsSummaryComponent extends Component {
	@service currentUser;
	@service currentAccount;
	@service('tickets') ticketsService;

	get summaryWidgetId() {
		return WIDGET_ID_BY_NAME[SUMMARY];
	}

	get model() {
		return this.args.model;
	}

	get showResolutionHours() {
		return RESOLVED_STATUSES.includes(this.model.currentStatus) && this.model.createdAt > new Date(TICKET_CREATED_DATE_CHECKER) && !this.model.importId;
	}

	get showAlertNotificationToggler() {
		let status = parseInt(this.args.awsNotificationStatus);
		return status === 0 || status === 1;
	}

	get viewRequesterFeedback() {
		return this.currentUser.hasAbility("csat_response_view");
	}

	get isCompletedItem() {
		return RESOLVED_STATUSES.includes(this.model.currentStatus);
	}

	get showResolutionCTA(){
		let brHidesResolutionNotes = this.ticketsService?.dynamicNFSFields?.fields?.resolution_notes_data?.fieldState?.hidden;
		return this.isCompletedItem && !brHidesResolutionNotes;
	}

	get showAddResolutionBtn() {
		const resolutionNoteEditableByBR = (this.ticketsService?.dynamicNFSFields?.fields?.resolution_notes_data?.fieldState?.editable !== false);
		return this.args.editable && resolutionNoteEditableByBR;
	}

	@action
	clickResolutionCTA() {
		if (this.model.resolutionNotes) {
			// perform View Resolution
			this.args.resolutionCtaCallback?.({ editorOpen: false});
			return;
		}
		// perform Add Resolution
		this.args.resolutionCtaCallback?.({ editorOpen: true});
	}
}
