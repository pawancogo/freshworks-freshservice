import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { singularize } from 'ember-inflector';
export default class ConversationPreview extends Component {
	@service currentUser;
	@service dateTimeFormats;
	@service currentAccount;
	@service store;

	get dateFormat() {
			return this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
	}

	get isTicketSummarySupported() {
		let canUserAddSummary = this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasScopedAbilities(['ticket_summary_generator'], this.contextObj);
		return this.currentAccount.isTicketSummaryEnabled  && (this.currentAccount.skipFreddyAddonCheck || canUserAddSummary)
	}

	get contextObj() {
		return this.store.peekRecord(singularize(this.args.context), this.args.contextId);
	}

	@action
	startImportSummary() {
		this.args.startImportSummary()
	}

	@action
	startImportThread() {
		this.args.startImportThread()
	}

	@action
	firstReached() {
		this.args.triggerMoreThreadReplies();
	}
}
