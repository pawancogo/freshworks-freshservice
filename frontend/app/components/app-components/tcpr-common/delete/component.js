import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { A, isArray } from '@ember/array';
import { inject as service } from '@ember/service';

import { mapBy } from 'macro-decorators';

import { navigateToModuleDetails, getShowPageRoute, appendAddnKeyBasedOnFlag } from 'freshservice/utils/common';
import { handleAPIFailureResponse } from 'freshservice/utils/tcpr/common';
import { DELETE, DELETE_MULTIPLE, PCR_CONFIRMATION_MODAL_CONFIGS } from 'freshservice/constants/tcpr/details/common';

/**
	@class AppComponentsTcprCommonDeleteComponent
  @description Single and Bulk Delete/Restore  related functionality component for TCPR

	@param {String} module - module name ('ticket', 'problem', 'change', 'release')
	@param {String} modulePlural - plurasied module name ('tickets', 'problems', 'changes', 'releases')
 	@param {Array} selectedItems - All selected items array for bulk actions
	@param {Object} highlightedItem - Highlighed row for bulk actions
	@param {String} actionType - action type to indicate the functionality
	@param {Function} successCallback - success return callback
	@param {Function} closeCallback - cleanup callback after operation
	@param {Boolean} showConfirmation - open confirmation modal before operation
	@param {String} deleteForeverToasterKey - custom message for delete forever succes
	@param {Function} resetSelectionCallback - reset selection of all selected items after operation
	@param {Boolean} isShowPage - show details page after operation
	@param {Function} refreshModel - refresh callback after operation
	@param {Function} updateModal - update callback bulk actions failure information
	@param {Function} openFailureModel - open failure modal on bulk action failure
*/
export default class AppComponentsTcprCommonDeleteComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service router;
	@service tcprCommon;
	@service currentUser;
	@service flashMessages;

	@tracked modalConfig;
	@tracked showModal = false;
	@tracked confirmModalActionName;

	undoAction = false;
	finishedItems = A([]);
	translatedModule = this.intl.t(`fs.modules.${this.args.module}`);
	translatedModulePlural = this.intl.t(`fs.modules.${this.args.modulePlural}`);

	constructor() {
		super(...arguments);

		this.checkTypeAndPerformAction();
	}

	get selectedItems() {
		if(isPresent(this.args.selectedItems)) {
			let selectedInputItems = isArray(this.args.selectedItems) ? A(this.args.selectedItems) : A([this.args.selectedItems]);
			this.finishedItems = selectedInputItems;
			return selectedInputItems;
		}

		if (isPresent(this.finishedItems) && this.undoAction) {
			return this.finishedItems;
		}

		this.finishedItems = A([this.args.highlightedItem]);

		return A([this.args.highlightedItem]);
	}

	get modalTitleText() {
		if(this.selectedItems.length === 1) {
			return this.intl.t(this.modalConfig?.title, { module: this.translatedModule })
		} else {
			return this.intl.t(this.modalConfig?.title, { entities: this.translatedModulePlural })
		}
	}

	get modalContentText() {
		if(this.selectedItems.length === 1) {
			return this.intl.t(this.modalConfig?.content, { module: this.translatedModule })
		} else {
			return this.intl.t(this.modalConfig?.content, { entities: this.translatedModulePlural })
		}
	}

	@mapBy('selectedItems', 'displayId') displayIds;

	@action
	transitionEntityDetailUrl(id) {
		navigateToModuleDetails({
			module: this.args.module,
			entity: { displayId: id },
			router: this.router
		});
	}

	humanDisplayId(displayId) {
		return this.selectedItems.findBy('displayId', displayId).humanDisplayId;
	}

	failedEntityIds(errorResponse) {
		return errorResponse.reduce((acc, item) => {
		  acc = acc.concat(item.ids);
		  return acc;
		}, []);
	}

	@action
	async checkTypeAndPerformAction() {
		// this next line will transform into deleteAction, restoreAction, deleteForeverAction dynamically based on @actionType passed
		await this[`${this.args.actionType}Action`]?.();
	}

	@action
	showActionConfirmModal(actionType) {
		this.confirmModalActionName = actionType;
		this.showModal = true;
		this.modalConfig = PCR_CONFIRMATION_MODAL_CONFIGS(this.args.modulePlural)[actionType];
	}

	@action
	closeModal() {
		this.showModal = false;
		this.modalConfig = null;
	}

	@action
	async confirmQuickAction() {
		switch(this.confirmModalActionName) {
			case DELETE:
				await this.singleDeleteAction();
				break;
			case DELETE_MULTIPLE:
				await this.bulkDeleteAction();
				break;
		}
		this.args.closeCallback?.();
	}

	@action
	async emptyTrashAction() {
		await this.fetch.request(`${this.args.modulePlural}/empty-trash`, {
				method: 'DELETE',
			}).then(() => {
				this.deleteForeverSuccessCb();
			}).catch(() => this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong')));

		this.args.closeCallback?.();
	}

	@action
	async deleteAction() {
		if(this.selectedItems.length === 1) {
			if(this.args.showConfirmation) {
				this.showActionConfirmModal(this.args.actionType);
			} else {
				await this.singleDeleteAction();
				this.args.closeCallback?.();
			}
		} else {
			if(this.args.showConfirmation) {
				this.showActionConfirmModal(`${this.args.actionType}-multiple`);
			} else {
				await this.bulkDeleteAction();
				this.args.closeCallback?.();
			}
		}
	}

	@action
	async restoreAction(displayIds = this.displayIds) {
		this.undoAction = true;
		if (displayIds.length === 1) {
			await this.singleRestoreAction(displayIds[0]);
		} else {
			await this.bulkRestoreAction(displayIds);
		}
		this.undoAction = false;
		this.args.closeCallback?.();
	}

	@action
	async deleteForeverAction() {
		await this.fetch.request(`${this.args.modulePlural}/delete-forever?ids=${this.displayIds}`, { method: 'DELETE' }) // Ex: '/problems/delete-forever?ids='
			.then(this.deleteForeverSuccessCb)
			.catch(() => this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong')));

		this.args.closeCallback?.();
	}

	@action
	deleteForeverSuccessCb() {
		let toasterMsg;
		if(this.args.deleteForeverToasterKey) {
			toasterMsg = this.intl.t(this.args.deleteForeverToasterKey)
		} else {
			toasterMsg = this.intl.t('fs.tcpr_common.details.single_delete_forever_success_message', { module: this.translatedModule });
		}

		this.flashMessages.success(toasterMsg, { htmlSafe: true });
		this.args.successCallback?.();
	}

	async bulkDeleteAction() {
		await this.fetch.request(`${this.args.modulePlural}/delete-multiple?ids=${this.displayIds}`, {
			method: 'DELETE',
		})
			.then((response) => {
				this.bulkDeleteRestoreSuccessCB(response, false);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.args.resetSelectionCallback?.();
			});
	}

	@action
	async singleDeleteAction() {
		await this.selectedItems[0].delete()
			.then(this.singleDeleteSuccessCb)
			.catch((errResp) => this.singleDeleteFailureCb(errResp));
	}

	@action
	singleDeleteSuccessCb() {
		let deleteResponseObj = {};

		deleteResponseObj.successMsg = this.intl.t('fs.tcpr_common.details.single_delete_success_message', { count: 1, module: this.translatedModule });
		if(!this.args.actionsHandledInBG) {
			deleteResponseObj.undoFunc = this.restoreAction;
			deleteResponseObj.undoIds = this.displayIds;
		}

		this.handleDeleteRestoreSuccessResponse(deleteResponseObj);
	}

	@action
	singleDeleteFailureCb(errResp) {
		const humanDisplayId = this.humanDisplayId(this.displayIds[0]);
		const failMsgKey = 'fs.bulk_actions.error_heading.access_denied';

		const customMsg = {
			link: {
				text: `#${humanDisplayId}`,
				action: () => this.tcprCommon.transitionToModuleDetail(this.displayIds[0], this.args.module, this.args.modulePlural),
			},
		}

		handleAPIFailureResponse(errResp, {
			shouldClearMsg: true,
			failMsgKey,
			customMsg,
			flashMessages: this.flashMessages,
			intl: this.intl
		});

		this.args.resetSelectionCallback?.();
	}

	@action
	async singleRestoreAction(deletedId) {
		await this.selectedItems[0].restore()
			.then(() => this.singleRestoreSuccessCb(deletedId))
			.catch(this.singleRestoreFailureCb);
	}

	@action
	singleRestoreSuccessCb(deletedId) {
		this.flashMessages.success(this.intl.t('fs.tcpr_common.details.single_restore_success_message', { count: 1, module: this.translatedModule }));
		if(this.args.isShowPage) {
			this.args.refreshModel();
		} else {
			this.router.transitionTo(getShowPageRoute(this.args.modulePlural), deletedId);
		}
	}

	@action
	singleRestoreFailureCb() {
		this.flashMessages.danger(this.intl.t('fs.tcpr_common.details.single_restore_failure_message', {
			module: this.translatedModule
		}), { sticky: true, htmlSafe: true });
	}

	async bulkRestoreAction(deletedIds) {
		await this.selectedItems[0]?.bulkRestore({ ids: deletedIds })
			.then((response) => {
				this.bulkDeleteRestoreSuccessCB(response, true, deletedIds);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.args.resetSelectionCallback?.();
			});
	}

	@action
	bulkDeleteRestoreSuccessCB(response, isBulkRestore = false, deletedIds = A([])) {
		let responseObj = {};

		if (response?.success === 'partial') {
			responseObj.errorHash = response.errors;
			responseObj.failMsg = this.intl.t(
				isBulkRestore
					? 'fs.tcpr_common.bulk_actions.restore_failure_message'
					: 'fs.tcpr_common.bulk_actions.delete_failure_message'
			);

			let failedIds = this.failedEntityIds(response.errors);
			let successIds = this.displayIds.filter(
				(id) => !failedIds.includes(id)
			);

			if (successIds.length) {
				let key = isBulkRestore ? `fs.${this.args.modulePlural}.errors.restore_success_message` : `fs.${this.args.modulePlural}.errors.delete_success_message`;
				key += (successIds.length > 1) ? '_plural' : '';
				key = appendAddnKeyBasedOnFlag(key, this.args.actionsHandledInBG, '_shortly');

				responseObj.successMsg = this.intl.t(key, { count: successIds.length });

				if (!isBulkRestore && !this.args.actionsHandledInBG) { // undo callbacks are for bulk_delete only
					responseObj.undoFunc = this.restoreAction;
					responseObj.undoIds = successIds;
				}
			}
			this.handleDeleteRestoreSuccessResponse(responseObj);
		} else {
			let key = isBulkRestore
			? `fs.${this.args.modulePlural}.errors.restore_success_message_plural`
			: `fs.${this.args.modulePlural}.errors.delete_success_message_plural`;
			key = appendAddnKeyBasedOnFlag(key, this.args.actionsHandledInBG, '_shortly');

			let successMsg = this.intl.t(key, { count: isBulkRestore ? deletedIds.length : this.displayIds.length });

			if (isBulkRestore) {
				this.flashMessages.success(successMsg);
				this.args.successCallback?.();
			} else {
				responseObj.successMsg = successMsg;
				if(!this.args.actionsHandledInBG) {
					responseObj.undoFunc = this.restoreAction;
					responseObj.undoIds = this.displayIds;
				}
				this.handleDeleteRestoreSuccessResponse(responseObj);
			}
		}
	}

	@action
	handleDeleteRestoreSuccessResponse(response) {
		let messagesList = [];
		let failMsg;
		let { errorHash } = response;

		if (errorHash) {
			let failureIdLength = this.failedEntityIds(errorHash).length;
			if (failureIdLength === 1) {
				let errorCode = errorHash[0].code;
				failMsg = this.intl.t(`fs.bulk_actions.error_heading.${errorCode}`);
				let entityDisplayId = errorHash[0].ids[0];
				let entityHumanDisplayId = this.humanDisplayId(entityDisplayId);
				messagesList = [
					{
						link: {
							text: `#${entityHumanDisplayId}`,
							action: () => this.transitionEntityDetailUrl(entityDisplayId),
						},
					},
					{
						text: failMsg,
					},
				];
			} else {
				this.args.updateModal?.('bulkFailedItemsInfo', errorHash);
				this.args.updateModal?.('bulkSelectedItems', this.selectedItems);
				messagesList = [
					{
						link: {
							text: `${failureIdLength} ${this.translatedModulePlural}`,
							action: this.args.openFailureModel,
						},
					},
					{
						text: response.failMsg,
					},
				];
			}
		}

		if(response.successMsg) {
			messagesList.push({
				text: response.successMsg
			});
		}

		if(response.undoFunc) {
			messagesList.push({
				link: {
					text: this.intl.t('fs.common.undo'),
					action: response.undoFunc,
					params: response.undoIds
				}
			})
		}

		this.flashMessages.clearMessages();
		const uniqueClass = 'flash-undo-action';

		if (errorHash) {
			this.flashMessages.danger(null, { messages: messagesList, sticky: true, class: uniqueClass });
		} else {
			this.flashMessages.success(null, { messages: messagesList, sticky: true, class: uniqueClass});
		}

		this.args.successCallback?.();
	}
}
