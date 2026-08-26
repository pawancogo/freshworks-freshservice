import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import {TABS, SYNCING_STATUS_CODES, LEARN_MORE_LINK } from 'freshservice/constants/federated/sharepoint';
import { SharepointLogs, SharepointLog } from 'freshservice/Class/federated-search/sharepoint-logs';

export default class FederatedSharepointComponent extends Component {
	@service intl;
	@service flashMessages;
	@service currentAccount;

	tabs = TABS;
	articleLink = LEARN_MORE_LINK;

	@tracked syncHistories;
	@tracked lastSyncInfo;

	@tracked fetchingAfterSave = false;

	@tracked showConfigPage = true;

	constructor(){
		super(...arguments);
		this.fetchSyncHistories.perform();
	}

	get isEnhancedSharepointSyncLogsEnabled(){
		return this.currentAccount.hasTempFeature('mee_sharepoint_sync_logs');
	}

	get isLoading(){
		return !this.fetchingAfterSave && this.fetchSyncHistories.isRunning;
	}

	@action
	updateSettingsPage(showConfigPage){
		this.showConfigPage = showConfigPage;
	}

	showSettingsPage(){
		this.updateSettingsPage(true);
	}

	showStatusPage(){
		this.updateSettingsPage(false);
	}

	fetchSyncHistoriesSafely() {
		return this.args.model.fetchSyncHistories().catch((error) => {
			console.error('error fetching histories model', error);
			this.fetchingAfterSave && this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	handleValidSyncHistoriesData(syncHistoriesData){
		this.syncHistories = new SharepointLogs(this, syncHistoriesData.sync_history);
		this.lastSyncInfo = this.isEnhancedSharepointSyncLogsEnabled ? new SharepointLog(this, syncHistoriesData?.meta?.last_sync) : this.syncHistories[0];
		const firstStatus = this.syncHistories[0].status;
		SYNCING_STATUS_CODES.includes(firstStatus) && this.flashMessages.info(this.intl.t('fs.federated.sharepoint.sync_in_progress_msg'));
	}

	prependSyncingStatusToLogs(){
		/**
		 * ISSUE:
		 * Sometimes, the sync-history API returns an empty response if the frontend makes the 
		 * request, because of a race condition caused by the background API calls to platform
		 *
		 * FIX:
		 * To handle this scenario gracefully in the UI, we add a mock "syncing" status
		 * at the beginning of the logs along with the toast message to let know user about it and 
		 * ask them to try reloading.
		 */
		const mockSyncingResponse = { status: SYNCING_STATUS_CODES[0] };
		const syncingStatusLog = new SharepointLogs(this, [mockSyncingResponse]);
		const existingHistories = this.syncHistories || [];
		this.syncHistories = [...syncingStatusLog, ...existingHistories];
		this.lastSyncInfo = this.syncHistories[0];
	}

	handleNoHistoryAfterSave(){
		this.prependSyncingStatusToLogs();

		this.flashMessages.info(this.intl.t('fs.federated.sharepoint.sync_started_try_reloading_msg'));
	}

	handleSuccessHistoriesResponse(response){
		if (response.sync_history?.length) {
			this.handleValidSyncHistoriesData(response);
		}
		else if(this.fetchingAfterSave){
			this.handleNoHistoryAfterSave();
		}
		else{
			return this.showSettingsPage();
		}

		this.showStatusPage();
		return response;
	}

	@(task(function *(isAfterSave=false) {

		this.fetchingAfterSave = Boolean(isAfterSave);

		const res = yield this.fetchSyncHistoriesSafely();

		if (!res) return this.showSettingsPage();

		return this.handleSuccessHistoriesResponse(res);

	})).drop() fetchSyncHistories;
}
