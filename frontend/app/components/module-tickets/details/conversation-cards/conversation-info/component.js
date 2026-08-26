import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

import { SOURCE_TYPES, FEEDBACK_CONV_TYPE } from 'freshservice/constants/tickets/conversation';
import TimeUtil from 'freshservice/utils/time-util';
import { computed } from '@ember/object';
import { reads } from '@ember/object/computed';
import { parseEmailText } from 'freshservice/utils/common';

export default class ModuleTicketsDetailsConversationCardsConversationInfoComponent extends Component {
	@service moment;
	@service intl;
	@service dateTimeFormats;
	@service currentAccount;

	@reads('args.updateView') updateView;

	toEmailIds;
	ccEmailIds;
	bccEmailIds;

	@computed('updateView')
	get convTimeEmailInfoText() {
		let kind = SOURCE_TYPES(this.currentAccount)[this.args.conversation.source];
		let absoluteDateVal;

		if(this.args.conversation.source === FEEDBACK_CONV_TYPE){//For feedback
			absoluteDateVal = this.args.conversation.updatedAt;
		}else{
			absoluteDateVal = this.args.conversation.createdAt;
		}

		let absoluteDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(absoluteDateVal, this.moment, this.dateTimeFormats);
		let relativeDateText = TimeUtil.getRelativeDateFromNow(this.args.conversation.createdAt, this.moment);

		let text = this.intl.t(`fs.tickets.conversations.${kind}`, {
			relativeDate: relativeDateText,
			absoluteDate: absoluteDateText,
			emailIdsText: this.emailIdsText
		});

		return text;
	}

	//Special handling for type - note
	@computed('updateView')
	get noteTimeEmailInfoText() {
		let updatedDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(this.args.conversation.updatedAt, this.moment, this.dateTimeFormats);
		let createdDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(this.args.conversation.createdAt, this.moment, this.dateTimeFormats);
		let relativeDateText = TimeUtil.getRelativeDateFromNow(this.args.conversation.updatedAt, this.moment);
		let kind = this.args.isPrivateNote ? 'private-note' : 'public-note';
		let actionName = createdDateText == updatedDateText ? 'create' : 'update'

		let text = this.intl.t(`fs.tickets.conversations.${kind}.${actionName}`, {
			relativeDate: relativeDateText,
			absoluteDate: updatedDateText
		});

		if(this.emailIdsText.length){
			text += ' ' + this.intl.t(`fs.tickets.conversations.notified_to`, {
				emailIdsText: this.emailIdsText
			});
		}

		return text;
	}

	get emailIdsText(){
		let emailIdsText = '';
		if(this.toEmailIds?.length > 0){
			emailIdsText = `${this.toEmailIds}`;
		}
		if(this.ccEmailIds?.length > 0){
			emailIdsText += ` , ${this.intl.t('fs.tickets.conversations.email_cc')}: ${this.ccEmailIds}`;
		}
		if(this.bccEmailIds?.length > 0){
			emailIdsText += ` , ${this.intl.t('fs.tickets.conversations.email_bcc')}: ${this.bccEmailIds}`;
		}

		return emailIdsText;
	}

	constructor() {
		super(...arguments);

		this.toEmailIds = this.args.conversation.toEmails?.map(parseEmailText)?.join(', ');
		this.ccEmailIds = this.args.conversation.ccEmails?.map(parseEmailText)?.join(', ');
		this.bccEmailIds = this.args.conversation.bccEmails?.map(parseEmailText)?.join(', ');

		if(this.args.conversation.droppedCcEmails) {
			let droppedCcEmailIds = this.args.conversation.droppedCcEmails;
			droppedCcEmailIds = droppedCcEmailIds.map((email) => `<del>${parseEmailText(email)}</del>`).join(', ');

			if(this.ccEmailIds) {
				this.ccEmailIds =  `${this.ccEmailIds}, ${droppedCcEmailIds}`;
			} else {
				this.ccEmailIds = droppedCcEmailIds;
			}
		}
	}
}
