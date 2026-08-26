import Component from '@glimmer/component';

import { action } from '@ember/object';
import { openUrl } from 'freshservice/utils/common';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
export default class ModuleTicketsDetailsConversationCardsFeedbackComponent extends Component {

	@service flashMessages;
	@service intl;
	@service store;
	@service conversation;
	@service currentUser;
	@service router;
	@service marketplaceAdapter;
	@service currentAccount;

	@tracked showForwardEditor;
	@tracked forwardModel;
	@tracked toggleConfirmSplitTicket;
	hasCsatSurveyServEnabled = this.currentAccount.hasTempFeature('csat_survey_serv');
	hasSSFeedbackOnBoard = this.hasCsatSurveyServEnabled && this.args.sourceLocation === 'ticketKanbanBoard';

	get convoActionsList() {
		return this.conversation.getConvoActionsList(this.args.conversation, this.args.ticketModel);
	}

	get showConvoActionBtn() {
		//Once the survey serv flag is enabled, the conversation card does not include any action buttons.
		return this.args.showConvoAction && !this.hasCsatSurveyServEnabled;
	}

	@action
	cancelAction() {
		this.showForwardEditor = false;
		this.forwardModel.unloadRecord();
	}

	@action
	convoCreateSuccessCallback({ type, responseData, isUserAtMentioned }) {
		this.cancelAction();
		this.flashMessages.success(this.intl.t(`fs.tickets.conversations.${type}_success_msg`));
		if(responseData.ticket) {
			delete responseData.ticket;
		}
		this.store.pushPayload({'conversation': responseData});
		if (type === "forward") {
			let recentConversation = this.store.peekRecord('conversation', responseData.id);
			this.args.onConversationCreate(recentConversation);
			this.args?.openGrantShareAccessModal({ recentConversation, isUserAtMentioned });
		}
	}

	@action
	forwardNote() {
		this.showForwardEditor = true;
		this.forwardModel = this.store.createRecord('conversation', {});
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['showForwardEditor'], data: {} });
	}

	@action
	splitNote() {
		this.toggleConfirmSplitTicket = true;
	}

	@action
	openConversationFeedback(convId, surveyId){
		const ticketId = this.args.conversation.ticketId;
		// This code redirects to legacy ticket details page and opens the feedback slider
		// once ember ticket details team completes the feedback slider component, 
		// need to reuse it here and show it in a inner slider from ticket summary modal
		const options = { queryParams: { open_feedback: surveyId }};
		const url = this.router.urlFor('tickets.show.index', ticketId, options);
		openUrl(url, null, true);
	}

	@action
	async splitTicketConfirmation() {
		await this.conversation.splitConversation(this.args.conversation, this.args.ticketModel, this.args.onConversationDelete);
		this.toggleConfirmSplitTicket = false;
	}
}
