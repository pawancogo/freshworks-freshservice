import Component from '@glimmer/component';

import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { SOURCE_TYPES } from 'freshservice/constants/tickets/conversation';

export default class ModuleTicketsDetailsConversationCardsEmailDeliveryFailedAlertComponent extends Component {

	@service intl;
	@service flashMessages;
	@service('outgoing-email-failures') outgoingEmailsFailed;

	@tracked toggleEmailFailureSlider = false;

	alertTitle = this.args.alertTitle || `${this.intl.t(`fs.tickets.conv_source_type_failure.${SOURCE_TYPES()[this.args.conversation.source]}`)}`;

	get canDismiss() {
		return this.args.ticketModel.isEditable && !(this.args.ticketModel.spam || this.args.ticketModel.archived || this.args.ticketModel.deleted);
	}

	get moduleAndNoteId() {
		let moduleId, noteId;
		moduleId = this.args.ticketModel.id;
		noteId = this.args.conversation ? this.args.conversation.id : null;
		return { moduleId, noteId };
	}


	@(task(function* () {
		this.toggleEmailFailureSlider = true;
		let emailFailuresList = yield this.outgoingEmailsFailed.getEmailFailures(this.moduleAndNoteId).catch(() => {
			this.toggleEmailFailureSlider = false;
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})
		return emailFailuresList;

	}).restartable()) loadEmailErrorList;


	@(task(function* (failure, failureType) {
		let recipientList = Object.keys(failure[failureType]);
		let failureIdList = A([]);
		recipientList.forEach(type => {
			failureIdList.pushObjects(failure[failureType][type].map(failedItem => failedItem.id));
		});
		yield this.outgoingEmailsFailed.dismissFailures({...this.moduleAndNoteId, failureIdList}).then(()=> {
			this.loadEmailErrorList.perform();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})

	}).restartable()) dismissEmailFailure;

}
