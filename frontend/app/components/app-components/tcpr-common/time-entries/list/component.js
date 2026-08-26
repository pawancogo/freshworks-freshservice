import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { singularize } from 'ember-inflector';
import { action, set, get } from '@ember/object';
import { inject as service } from '@ember/service';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import PeriodicExecutor from 'freshservice/Class/PeriodicExecutor';
import BaseComponent from 'freshservice/components/app-components/native-integrations/time-entry-apps/base/component';

import { RESTORE_TIMEOUT } from 'freshservice/constants/common/tasks';
import { MODULE_CONFIG } from 'freshservice/constants/common/time-entries';
import { MarketplaceConstants, isMkpSupported } from 'freshservice/constants/marketplace-util';
import { TIME_ENTRY_ACTIONS, TIMESHEET_APPS } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';

import TimeUtil from 'freshservice/utils/time-util';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';
import { SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT } from 'freshservice/utils/model-serializer-util';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(timeEntries) {
		let loadedAny = timeEntries.get('length') > 0;
		this.canLoadMore = loadedAny;
	},
	buildParams() {
		let params = this._super(...arguments);
		const offset = get(this, 'length');
		if (offset) {
			params['offset'] = offset;
		}
		params['page'] = 1;
		return params;
	}
})

const MODULE_ID = {
	'tickets': 1,
	'problems': 2
};

export default class AppComponentsTcprCommonTimeEntriesListComponent extends BaseComponent {
	@service store;
	@service intl;
	@service infinity;
	@service currentUser;
	@service flashMessages;
	@service marketplaceAdapter;
	@service marketplaceEventApi;
	@service('native-integration') nativeAppService;

	@tracked timerRunningPool = this.generateTimerPool(this.model.timerActiveAgents);
	@tracked timeEntryInfinityModel = null;
	@tracked totalTimerExec = null;
	@tracked timeEntryFields;
	@tracked totalTimeSpentInSecs = TimeUtil.getSecondsFromTimeString(this.model.totalTimeSpent);
	@tracked nativeApps = A([]);
	/*action type for will be null by default will be defined based on add,edit,delete operations */
	@tracked actionType = null;

	get model() {
		return this.args.model;
	}

	get disableActions() {
		return this.args.permissions.disableActions; // Ex: Ticket = model.archived
	}

	get parentModule() {
		return this.args.parentModule;
	}

	get isTimeEntryFormOpen() {
		return this.args.isTimeEntryFormOpen;
	}

	get allTimeEntries() {
		return this.model.timeEntries;
	}

	get getFormattedTotalTimeSpent() {
		let timeString = TimeUtil.getTimeStringFromSeconds(this.totalTimeSpentInSecs);
		return `${timeString}`.replace(':', 'h ').concat('m');
	}

	get timersRunningCount() {
		return Object.keys(this.timerRunningPool).length;
	}

	get isContentLoaded() {
		return this.args.isContentLoaded;
	}

	get isWormholedToList() {
		return this.args.accordionIsExpanded && this.hasTimeEntries && !this.loadTimeEntryListDependencies.isRunning;
	}

	get hasTimeEntries() {
		return this.allTimeEntries.length;
	}

	get archivedStateText() {
		let parentModuleTranslated = this.intl.moduleName(singularize(this.parentModule));

		return this.intl.t('fs.common.time_entries.archived_state_text', { module_name: parentModuleTranslated });
	}

	get isTimeEntryAppsSupported() {
		return ['tickets'].includes(this.parentModule);
	}

	constructor() {
		super(...arguments);

		this.checkAndInitiateTotalTimer();
		this.setupParentKbShortcutsContext();

		// Restrict timer-start mkp event for archived tickets
		if(isMkpSupported(this.parentModule) && !this.disableActions) {
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.start, this, this.mkpStartTimer);
		}
	}

	setupParentKbShortcutsContext() {
		const serviceName = (this.parentModule === 'tickets') ? 'ticket-details' : 'pcr-details';
		let shortcutsService = getOwner(this).lookup(`service:keyboard-shortcuts.${serviceName}`);

		shortcutsService.context = {
			openAddTimeForm: (modalTriggerId) => this.openForm(modalTriggerId),
			closeAddTimeForm: () => this.closeCallback()
		};
		// Note: shortcutsService.resetContext() --> will be invoked in the parent module component in its willDestroy() hook
	}

	async mkpStartTimer(options) {
		if (options.field == 'timer' && this.marketplaceAdapter.interfaceFormProperties[this.args.page]['timer-start']) {
			let { agent, billable, note } = this.marketplaceAdapter.interfaceFormProperties[this.args.page]['timer-start'];

			// load time-entry fragment before creating time entry model
			await this.args.loadTimeEntryDependencies.perform();
			let timeEntryModel = this.store.createRecord('time-entry', {
				agentId: agent || this.currentUser.userId,
				executedAt: new Date(),
				billable: billable,
				note: note
			});

			try {
				await this.createTimeEntry(timeEntryModel);
			}
			finally {
				timeEntryModel.unloadRecord();
			}
		}
	}

	// type = 'timerStart' | 'timerDelete'
	@action
	getEventDataAndPublishMkpEvent(timeEntryModel, type, agentData) {
		if (isMkpSupported(this.parentModule) && isPresent(this.args.page)) {
			let eventData = this.getEventData(timeEntryModel, this.model.id, this.moment, agentData, singularize(this.parentModule));

			this.marketplaceAdapter.publishEvent({
				type: MarketplaceConstants.eventMap[this.args.page][type],
				data: eventData
			});
		}
	}

	@action
	async createTimeEntry(timeEntryModel){
		timeEntryModel.timerRunning = !timeEntryModel.timeSpent;
		let requestHash = timeEntryModel.serialize();
		let prevRunningTE = null;

		if (timeEntryModel.timerRunning) {
			prevRunningTE = this.getRunningTimerByAgent(timeEntryModel.agentId);
		}

		let { time_entry } = await this.model.addTimeEntry(requestHash);
		this.store.pushPayload({ timeEntry: time_entry });

		// Using member function to create a time entry
		// So after pushPayload taking the store reference of the created time entry to push it to parent module relationship
		const newlyCreated = this.store.peekRecord('time-entry', time_entry.id);

		if (this.isContentLoaded) {
			this.model.timeEntries.pushObject(newlyCreated);
		}

		const newlyCreatedTimeInSecs = TimeUtil.getSecondsFromTimeString(newlyCreated.timeSpent);
		this.formSuccessCallback(newlyCreatedTimeInSecs, newlyCreated, prevRunningTE);

		this.getEventDataAndPublishMkpEvent(newlyCreated, 'timerStart');

		return time_entry;
	}

	get formFieldsHash() {
		return this.timeEntryFields.reduce((result, field) => {
			result[field.name] = field;
			return result
		}, {});
	}

	@action
	getRunningTimerByAgent(agentId) {
		return get(this.timerRunningPool, agentId) || null;
	}

	@action
	loadListContent() {
		this.loadTimeEntryListDependencies.perform();
	}

	@action
	checkAndInitiateTotalTimer() {
		this.totalTimerExec = new PeriodicExecutor(this.updateTotalTimeTracked, 1000);
		if(this.timersRunningCount) {
			this.totalTimerExec.startTimer();
		}
	}

	@(task(function* () {
		let params = {
			parentModule: this.parentModule,
			parentModuleId: this.model.id,
			startingPage: 1,
			perPage: 30
		};

		yield this.args.loadTimeEntryDependencies.perform();

		this.timeEntryFields = this.store.peekAll(`${MODULE_CONFIG.module}FormField`);

		let timeEntryInfinityModel = yield this.infinity.model('time-entry', params, ExtendedInfinityModel);

		this.model.timeEntries.pushObjects(timeEntryInfinityModel);

		this.args.loadContent();

		const runningTimeEntryOnLoad = timeEntryInfinityModel.filterBy('timerRunning', true);
		runningTimeEntryOnLoad.length && this.loadTimeEntryToPool(runningTimeEntryOnLoad);
		this.timeEntryInfinityModel = timeEntryInfinityModel;

		if (this.isTimeEntryAppsSupported) {
			const apps = this.nativeAppService.installedApps;
			this.nativeApps = apps;

			apps.forEach(async (appName) => {
				if (TIMESHEET_APPS[appName]) {
					await this.nativeAppService.getIntegratedResourcesData(appName, MODULE_ID[this.parentModule], this.model.id)
				}
			});
		}
	}).drop()) loadTimeEntryListDependencies;

	@(task(function* (timeEntryModel, deletedTimeInSecs) {
		// relationships will be destroyed in time-entry object copy after destroyRecord.
		// so taking agent copy alone for mkp event api callback data
		let agentData = {
			name: timeEntryModel.agent.name,
			email: timeEntryModel.agent.email
		}
		let successMsg = this.intl.t('fs.common.time_entries.delete_success_msg');

		this.allTimeEntries.removeObject(timeEntryModel);
		this.timeEntryInfinityModel.removeObject(timeEntryModel);

		yield timeEntryModel.destroyRecord({
			adapterOptions: {
				parentModule: this.parentModule,
				parentModuleId: this.model.id,
			}
		}).catch((errorResponse) => {
			handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.formFieldsHash);
		});

		if(this.hasTimeEntries) {
			this.totalTimeSpentInSecs = Math.abs(this.totalTimeSpentInSecs - deletedTimeInSecs);
		}

		this.flashMessages.success(successMsg, { timeout: RESTORE_TIMEOUT });

		this.getEventDataAndPublishMkpEvent(timeEntryModel, 'timerDelete', agentData);

	}).drop()) triggerDelete;

	@(task(function* (timeEntryModel, prevRunningTE) {
		yield timeEntryModel.save({
			adapterOptions: {
				parentModule: this.parentModule,
				parentModuleId: this.model.id,
				action: TIME_ENTRY_ACTIONS.toggle
			}
		}).then(() => {
			this.stopPrevRunningManually(prevRunningTE);
		}).catch((errorResponse) => {
			handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.formFieldsHash);
		});

		if (timeEntryModel.timerRunning) {
			this.addToTimerPool(timeEntryModel);
			this.getEventDataAndPublishMkpEvent(timeEntryModel, 'timerStart');
		} else {
			this.removeFromTimerPool(timeEntryModel);
			this.getEventDataAndPublishMkpEvent(timeEntryModel, 'timerStop');
		}
	})) triggerToggle;

	@action
	getEventData(timeEntryModel, ticketId, moment, agentData, module){
		let timeEntryUnderscoredObj = SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT(timeEntryModel, moment);
		return this.marketplaceEventApi.getTimerEventData(timeEntryModel, timeEntryUnderscoredObj, ticketId, agentData, module);
	}

	@action
	loadMoreTimeEntries(timeEntryInfinityModel) {
		if (timeEntryInfinityModel.canLoadMore) {
			this.infinity.infinityLoad(timeEntryInfinityModel).then(nextPageResp => {
				this.model.timeEntries.pushObjects(nextPageResp);

				const runningTimeEntryOnLoad = nextPageResp.filterBy('timerRunning', true);
				runningTimeEntryOnLoad.length && this.loadTimeEntryToPool(runningTimeEntryOnLoad);
			});
		}
	}

	@action
	deleteCallback(timeEntryModel, timeSpentInSecs) {
		if(timeEntryModel.timerRunning) {
			this.removeFromTimerPool(timeEntryModel);
		}
		const moduleId = MODULE_ID[this.parentModule];
		this.actionType = TIME_ENTRY_ACTIONS.delete;

		this.triggerDelete.perform(timeEntryModel, timeSpentInSecs);

		this.isTimeEntryAppsSupported && this.handleToggleAndDelete(this.model, timeEntryModel, this.actionType, moduleId);
	}

	@(task(function* (timeEntryModel) {
		this.actionType = TIME_ENTRY_ACTIONS.toggle;
		const moduleId = MODULE_ID[this.parentModule];
		let currentTimeEntry = this.getRunningTimerByAgent(timeEntryModel.agentId);
		let prevRunningTE = null;

		if(currentTimeEntry && (currentTimeEntry.id != timeEntryModel.id)) {
			prevRunningTE = currentTimeEntry;
		}

		yield this.triggerToggle.perform(timeEntryModel, prevRunningTE);

		this.isTimeEntryAppsSupported && this.handleToggleAndDelete(this.model, timeEntryModel, this.actionType, moduleId);
	})) toggleTimerCallback;

	@action
	stopPrevRunningManually(timeEntryModel = null) {
		if(timeEntryModel) {
			this.store.pushPayload({
				timeEntry: {
					id: timeEntryModel.id,
					timer_running: false
				}
			});

			this.removeFromTimerPool(timeEntryModel);
		}
	}

	@action
	formSuccessCallback(diffInSecs, newlyCreatedTimeEntry = null, prevRunningTimeEntry = null) {
		this.stopPrevRunningManually(prevRunningTimeEntry);

		this.totalTimeSpentInSecs = Math.abs(this.totalTimeSpentInSecs + diffInSecs);

		if (newlyCreatedTimeEntry?.timerRunning) {
			this.addToTimerPool(newlyCreatedTimeEntry);
		}
	}

	@action
	openForm(modalTriggerId) {
		if(!this.disableActions) {
			this.actionType = TIME_ENTRY_ACTIONS.add;
			this.args.openTimeEntryFormCB(modalTriggerId);
		}
	}

	@action
	closeCallback() {
		this.actionType = null;
		this.args.closeTimeEntryFormCB();
	}

	@action
	updateTotalTimeTracked() {
		this.totalTimeSpentInSecs += this.timersRunningCount;
	}

	@action
	onDestroyElem() {
		this.totalTimerExec?.stopTimer();
		run.next(() => {
			if(!this.hasTimeEntries) {
				this.totalTimeSpentInSecs = 0;
			}
		});
	}

	@action
	generateTimerPool(agentsArr) {
		const poolingObj = {}
		agentsArr.forEach(agentId => { set(poolingObj, agentId, null) });
		return poolingObj;
	}

	@action
	loadTimeEntryToPool(runningTimersArr) {
		runningTimersArr.forEach(tEntry => { set(this.timerRunningPool, tEntry.agentId, tEntry) });
	}

	@action
	addToTimerPool(timeEntryModel) {
		const valueToPush = this.isContentLoaded ? timeEntryModel : null;

		set(this.timerRunningPool, timeEntryModel.agentId, valueToPush);
		this.timerRunningPool = {...this.timerRunningPool};

		if(this.timersRunningCount) {
			this.totalTimerExec.startTimer();
		}
	}

	@action
	removeFromTimerPool(timeEntryModel) {
		delete this.timerRunningPool[timeEntryModel.agentId];
		this.timerRunningPool = {...this.timerRunningPool};

		if(!this.timersRunningCount) {
			this.totalTimerExec?.stopTimer();
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);

		if(isMkpSupported(this.parentModule) && !this.disableActions) {
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.start, this, this.mkpStartTimer);
		}
	}
}
