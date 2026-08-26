import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { setNotifiers, setUser, getAllRequesters, getRequesterIds } from 'freshservice/utils/collab-widget';

import { inject as service } from '@ember/service';
const InitialPageCount = 3;
export default class EmailCommunication extends Component {
    @service store;
    @service intl;
    @service('agents-groups') agentsGroups;

	@tracked showEmailCommunicationForm = false;
	@tracked communicationsList = [];
	@tracked showCommunicationDetails = false;
	@tracked showAllEmails = false;
	@tracked showAllEmailsToggle = false;
	@tracked isShowAllCommunicationBtn = false;
	@tracked communicationId = null;

	constructor() {
		super(...arguments);
		this.communications.perform();
	}

	get showMoreEmails() {
		return this.communicationsList.length > InitialPageCount;
	}

	get visibleCommunications() {
		return this.communicationsList.slice(0, InitialPageCount)
	}

	get remainingEmailsLength() {
		return `+ ${this.communicationsList.length - 3}`;
	}

	get adapterOptions() {
		return {
			channelType: this.args.channel,
			displayId: this.args.source.displayId
		}
	}

	get classNameForDefaultState() {
		let classNameObj = {};
		if (!this.communicationsList.length)
			classNameObj = {
				activeCollabClass: 'grey-bg no-active-collab email-collab start-btn-container',
				newBtnClass: 'email-new-btn'
			}
		return classNameObj;
	}

  @(task(function* () {
		yield this.agentsGroups.taskInstance;
		this.communicationsList = yield this.store.query('email-communication', {
				adapter_options: this.adapterOptions
		});
		if (this.communicationsList.length) {
			let allRequesters = yield getAllRequesters(this.store, getRequesterIds(this.communicationsList));
			this.communicationsList.forEach((communication) => {
					set(communication, 'notifiers', []);
					setNotifiers(communication, this.agentsGroups, allRequesters, this.intl);
					setUser(communication, this.agentsGroups, this.intl);
			});
		}
	}).restartable()) communications;

	@action
	onCommunicationSave() {
		this.showEmailCommunicationForm = false;
		this.communications.perform();
	}

	@action
	toggleEmailCommunication(value) {
		this.showEmailCommunicationForm = value;
	}

	@action
	closeCommunicationDetails() {
		this.showCommunicationDetails = false;
		this.args.showCollabCommunication('email', null);
	}

	@action
	displayCommunicationDetails(id, showAllCommunicationBtn) {
		if(id){
			this.showAllEmails = false;
			this.showCommunicationDetails = true;
			this.isShowAllCommunicationBtn = showAllCommunicationBtn;
			this.communicationId = id;
		}
	}

	@action
	showCommunicationsList() {
		this.showAllEmails = true;
		this.showAllEmailsToggle = true;
		this.closeCommunicationDetails();
	}

	@action
	notifiersList(notifiers) {
		if (notifiers) {
			let notifierJoinStr = notifiers.length === 2 ? ` ${this.intl.t('collab_widget.email.and')} ` : ', ';
			let notifiersText = notifiers.slice(0, 2).map((notifier) => notifier.displayName).join(notifierJoinStr),
				moreText = '';
			if (notifiers.length > 2) {
				moreText = this.intl.t('collab_widget.email.more_notifiers', { count: notifiers.length - 2 });
			}
			return `${notifiersText} ${moreText}`;
		}
	}
}

