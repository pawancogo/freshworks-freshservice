import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { guidFor } from '@ember/object/internals';
import { inject as service } from '@ember/service';

import { task } from 'ember-concurrency';

import TimeUtil from 'freshservice/utils/time-util';
import PeriodicExecutor from 'freshservice/Class/PeriodicExecutor';
import { TIME_ENTRY_ACTIONS } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

export default class AppComponentsTcprCommonTimeEntriesCardComponent extends Component {
	@service store;
	@service intl;
	@service dateTimeFormats;
	@service moment;
	@service currentUser;
	@service marketplaceAdapter;
	@service currentAccount;

	@tracked isTimeEntryFormOpen = false;
	@tracked isDeleteModalOpen = false;
	@tracked isDeleted = false;
	@tracked newRunningTimeInSecs = null;
	@tracked actionType= null;
	@tracked timerExec = null;

	elementId = guidFor({});

	get timeEntryModel() {
		return this.args.timeEntryModel;
	}

	get isTimerRunning() {
		return this.timeEntryModel.timerRunning;
	}

	get currentRunningTE() {
		return this.args.currentRunningTE;
	}

	get model() {
		return this.args.model;
	}

	get parentModule() {
		return this.args.parentModule;
	}

	get containerId() {
		return `time-entry-${this.elementId}`;
	}
	
	get getFormattedNewTimeSpent() {
		let timeString = TimeUtil.getTimeStringFromSeconds(this.newRunningTimeInSecs);
		return `${timeString}`.replace(':', 'h ').concat('m');
	}

	get getFormattedTimeSpent() {
		let timeString = TimeUtil.getTimeStringFromSeconds(this.timeEntryModel.timeSpentInSecs);
		return `${timeString}`.replace(':', 'h ').concat('m')
	}

	get getFormattedExecutedAt() {
		let dateTimeObj = this.timeEntryModel.executedAt;
		let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
		let startedAt = this.intl.t('fs.common.started_at');
		return `${startedAt} ${TimeUtil.formatDate(dateTimeObj, format, this.moment)}`
	}

	get canEdit() {
		const editPermission = this.args.permissions.edit;	

		if(typeof editPermission === 'function') {
			return editPermission(this.args.timeEntryModel); // To support time entry model level attr(agentId) check 
		} else if (typeof editPermission === 'boolean') {
			return editPermission;
		}

		return false;
	}

	constructor() {
		super(...arguments);
		this.checkAndInitiateTimer();

		// Restrict time-entry toggle mkp event for archived tickets
		if(!this.model.archived) {
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.toggle, this, this.initMarketplaceActions);
		}
	}

	initMarketplaceActions(options) {
		if(options.field == 'timer') {
			let timerId = options.fieldValue;
			if(timerId == this.timeEntryModel.id)
				this.triggerToggleCallback.perform();
		}
	}

	updateTimeSpent() {
		this.newRunningTimeInSecs += 10;
	}
	
	checkAndInitiateTimer() {
		this.newRunningTimeInSecs = this.timeEntryModel.timeSpentInSecs;
		this.timerExec = new PeriodicExecutor(this.updateTimeSpent.bind(this), 10000);
		this.updateTimer();
	}

	@action
	openEditForm() {
		this.isTimeEntryFormOpen = true;
		this.actionType = TIME_ENTRY_ACTIONS.edit;
	}

	@(task(function * () {
		
		yield this.args.toggleCallback.perform(this.timeEntryModel);
		this.newRunningTimeInSecs = this.timeEntryModel.timeSpentInSecs;

	}).drop()) triggerToggleCallback;

	@action
	updateTimer() {
		if(this.isTimerRunning) {
			this.timerExec?.startTimer();
		} else {
			this.timerExec?.stopTimer();
		}
	}

	@action
	triggerDeleteCallback() {
		this.isDeleted = true;
		this.closeCallback();
		this.args.deleteCallback(this.timeEntryModel, this.newRunningTimeInSecs);
	}

	@action
	onDeleteClick() {
		this.isDeleteModalOpen = true;
	}

	@action
	closeCallback() {
		this.isTimeEntryFormOpen = false;
		this.isDeleteModalOpen = false;
	}

	@action
	onDestroyElem() {
		this.timerExec?.stopTimer();
		this.timerExec = null;
	}

	willDestroy() {
		super.willDestroy(...arguments);

		if(!this.model.archived) {
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.toggle, this, this.initMarketplaceActions);
		}
	}

}
