import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { A, isArray } from '@ember/array';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { mapBy } from 'macro-decorators';
import { CONFIRMATION_MODAL_CONFIGS, getApiConfigOnActionType, getModuleLabel, getResponseMessageOnActionType} from 'freshservice/constants/assets/asset-list-view';

const DEFAULT_POLL_TIME = 1000 * 2;

export default class DeleteComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;
	@service simplePoll;


	pollInstance = null;
	moduleConfig = this.args.config;
	@tracked deleteComponentActionType;
	@tracked showConfirmationModal;
	@tracked modalConfig;
	@tracked isLoadingFrame = false;
	@tracked activeJobId = null;

	@mapBy('selectedItems', 'id') assetIds;

	willDestroy() {
		super.willDestroy();
		if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
	}

	get selectedItems() {
		if (isPresent(this.args.selectedRows)) {
			let selectedInputRows = isArray(this.args.selectedRows)
				? A(this.args.selectedRows)
				: A([this.args.selectedRows]);
			return selectedInputRows;
		}
		return A([this.args.highlightedRow]);
	}

	responseAssetIds(assets) {
		return assets.reduce((result, { id, success }) => {
			result[success ? 'successIds' : 'failedIds'].push(id);
			return result;
		}, { failedIds: [], successIds: [] });
	}
	

	setModalConfig() {
		if(this.selectedItems.length === 1 || this.deleteComponentActionType === 'EMPTY_TRASH') {
			this.modalConfig = CONFIRMATION_MODAL_CONFIGS(this.deleteComponentActionType);
		} else {
			this.modalConfig = CONFIRMATION_MODAL_CONFIGS(`${this.deleteComponentActionType}_MULTIPLE`);
		}
	}

	get modalTitleText() {
		return this.intl.t(this.modalConfig.title, { module: this.intl.t(getModuleLabel(this.moduleConfig, this.selectedItems.length)) });
	}
	
	get modalContentText() {
		return this.intl.t(this.modalConfig?.content, { module: this.intl.t(getModuleLabel(this.moduleConfig, this.selectedItems.length)) });
	}

	@action
	handleClick(actionType, shouldShowConfirm) {
		this.deleteComponentActionType = actionType;
		this.showConfirmationModal = shouldShowConfirm;
		if (shouldShowConfirm) this.setModalConfig();
	}

	@action
	resetDeleteRelatedAttrs() {
		this.deleteComponentActionType = this.showConfirmationModal = null;
		this.showConfirmationModal = false;
	}

	@action 
	async performClickAction () {
		switch(this.deleteComponentActionType){
			case 'BULK_DELETE': 
				this.bulkDeleteAction();
				break;
			case 'BULK_RESTORE':
				await this.bulkRestoreAction();
				break;
			case 'BULK_DELETE_FOREVER':
			case 'EMPTY_TRASH':
				await this.bulkDeleteForeverAction();
				break;
		}
		this.resetDeleteRelatedAttrs();
	}
	
	@action
	confirmQuickAction() {
		this.performClickAction();
	}

	@task(function* () {
		const result = yield this.fetch.request(`jobs/${this.activeJobId}`, { method: 'GET' });
		return result;
	}).drop() fetchDeletionStatus;

	async bulkDeleteAction() {
		const deletionProgressMessage = this.intl.t('fs.bulk_actions.delete_progress_message',
			{ count: this.assetIds.length, module: this.intl.t(getModuleLabel(this.moduleConfig, this.assetIds.length)) }
		);
		this.flashMessages.success(deletionProgressMessage);
		const url = getApiConfigOnActionType(this.moduleConfig.moduleUrlNameSpace, this.deleteComponentActionType);
		
		try {
		  const response = await this.fetch.request(`${url}?ids=${this.assetIds}`, {
			method: 'DELETE',
		  });
			
			this.activeJobId = response?.job_id;
			if (response && isPresent(this.activeJobId)) {
			this.pollInstance = this.simplePoll.startPolling(async () => {
				let res =  await this.fetchDeletionStatus.perform();
				let status = res?.status;
				if(['success', 'partial', 'failed'].includes(status)){
					if(['success', 'partial'].includes(status)){
						this.bulkDeleteSuccessCallback(res);
					} else {
						this.failedMessageCallBack(res);
					}
					this.simplePoll.stopPolling(this.pollInstance);
				}
			
			}, DEFAULT_POLL_TIME, null);
		  } else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		  }
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	failedMessageCallBack(response){
		let failMsg, linkText;
		let messagesList = [];
		const {assets} = response;
		linkText = `${assets.length} ${this.modules}`;
		failMsg = this.intl.t(
			'fs.bulk_actions.delete_failure_message',
			{ count: assets.length, module: this.intl.t(getModuleLabel(this.moduleConfig, assets.length)) }
		);
		
		messagesList = [
			{
				link: {
					text: linkText
				},
			},
			{
				text: failMsg
			},
		];
		this.flashMessages.danger(null, { messages: messagesList, sticky: true, class: this.moduleConfig.module });
		this.args.resetSelectionCallback();
	}

	async bulkRestoreAction() {
		const url = getApiConfigOnActionType(this.moduleConfig.moduleUrlNameSpace, this.deleteComponentActionType);
		await this.fetch.request(`${url}?ids=${this.assetIds}`, {
			method: 'PUT',
		})
		.then((response) => {
			this.bulkRestoreSuccessCallback(response, this.deleteComponentActionType);
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.args.resetSelectionCallback?.();
		});
	}

	async bulkDeleteForeverAction() {
		let url = getApiConfigOnActionType(this.moduleConfig.moduleUrlNameSpace, this.deleteComponentActionType);
		if (this.deleteComponentActionType === 'BULK_DELETE_FOREVER') url = `${url}?ids=${this.assetIds}`;
		
		await this.fetch.request(url, {
			method: 'DELETE',
		})
		.then((response) => {
			this.bulkDeleteForeverSuccessCallback(response);
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.args.resetSelectionCallback?.();
		});
	}

	bulkDeleteForeverSuccessCallback() {
		const responseObj = {};
		if(this.deleteComponentActionType === 'EMPTY_TRASH')	{
			responseObj.succMsg = this.intl.t(getResponseMessageOnActionType(this.deleteComponentActionType).succMsg);
		}else {
			responseObj.succMsg = this.intl.t(
				getResponseMessageOnActionType(this.deleteComponentActionType).succMsg,
				{ count: this.selectedItems.length, module: this.intl.t(getModuleLabel(this.moduleConfig, this.selectedItems.length)) }
			)
		}
		this.handleSuccessResponse(responseObj);
	}

	bulkDeleteSuccessCallback(response) {
		if (!response) return;

		const responseObj = {};
		const { assets, status } = response;

		if (!assets || !Array.isArray(assets)) return;

		const { failedIds, successIds } = this.responseAssetIds(assets);

		if (status === 'partial') {
			responseObj.errorHash = assets.filter(asset => !asset.success);
			responseObj.failMsg = this.intl.t(
				'fs.bulk_actions.delete_failure_message',
				{ count: failedIds.length, module: this.intl.t(getModuleLabel(this.moduleConfig, failedIds.length)) }
			);
		}

		responseObj.succMsg = successIds.length ?
			this.intl.t('fs.bulk_actions.delete_success_message', {
				count: successIds.length,
				module: this.intl.t(getModuleLabel(this.moduleConfig, successIds.length))
			}) :
			null;

		this.handleSuccessResponse(responseObj);

	}

	bulkRestoreSuccessCallback(response) {
		if (!response) return;

		const responseObj = {};
		const { assets } = response;

		if (assets.failed.length && assets.succeeded) {
			responseObj.errorHash = [...assets.failed]
			responseObj.failMsg = this.intl.t(
				'fs.bulk_actions.restore_failure_message',
				{ count: assets.failed.length, module: this.intl.t(getModuleLabel(this.moduleConfig, assets.failed.length)) }
			);
		}

		responseObj.succMsg = assets.succeeded.length ?
			this.intl.t('fs.bulk_actions.restore_success_message', {
				count: assets.succeeded.length,
				module: this.intl.t(getModuleLabel(this.moduleConfig, assets.succeeded.length))
			}) :
			null;

		this.handleSuccessResponse(responseObj);
	}

	@action
	handleSuccessResponse(responseObj) {
		let messagesList = [];

		if (responseObj.errorHash) {
			let failureIdLength = responseObj.errorHash.length;
			messagesList = [
				{
					link: {
						text: `${failureIdLength} ${this.modules}`
					},
				},
				{
					text: responseObj.failMsg,
				},
			];
		}
		if (responseObj.succMsg) {
			messagesList.push({
				text: responseObj.succMsg,
			});
		}

		this.flashMessages.clearMessages();
		if (responseObj.errorHash) {
			this.flashMessages.danger(null, { messages: messagesList, sticky: true, class: this.moduleConfig.module });
		} else {
			this.flashMessages.success(null, { messages: messagesList, sticky: true, class: this.moduleConfig.module });
		}
		this.args.onBulkActionSuccessCallback();
	}
}