import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { mapBy } from 'macro-decorators';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';

import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

export default class ModuleTasksListBulkActionsDeleteComponent extends Component {
	@service intl;
	@service flashMessages;
	@service fetch;
	@service currentAccount;
	@tracked showDeleteWarning = false;

	module = this.intl.t(`fs.modules.${this.args.module}`);
	modules = this.intl.t(`fs.modules.${this.args.modulePlural}`);

	@mapBy('args.selectedRows', 'id') displayIds;

	async bulkDeleteAction() {
		await this.fetch.request(`${MODULE_CONFIG.urls.bulkDelete}${this.displayIds}`, {
			method: 'DELETE',
		}).then(response => {
			this.handleSuccessResponse({
				response, requestIds: this.displayIds.map(Number), successMessage: 'fs.bulk_actions.delete_success_message',
				failureMessage: 'fs.bulk_actions.delete_failure_message'
			});
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.args.resetSelectionCallback();
		});
	}

	@action
	onDeleteClick() {
		this.showDeleteWarning = true;
	}

	@(task(function* () {
		this.showDeleteWarning = false;
		yield this.bulkDeleteAction();
	}).drop())
	deleteAction;

	showFlashMessages(messagesList, isFailure) {
		//	Show toaster (flash message)
		this.flashMessages.clearMessages();
		this.flashMessages[isFailure ? 'danger' : 'success'](null, { messages: messagesList, sticky: true });
	}

	getFailedTaskIds(errorResponse) {
		return errorResponse.reduce((acc, item) => {
			acc = acc.concat(item.ids)
			return acc;
		}, []);
	}

	getModuleName(numberOfItems) {
		//	return singular or plural as required
		return numberOfItems === 1 ? this.module : this.modules;
	}

	getResponseIds(response, requestIds) {
		let successIds = [], failedIds = [];

		if (response?.success === 'partial') {
			failedIds = this.getFailedTaskIds(response.errors);
		}
		successIds = requestIds.filter((id) => !failedIds.includes(id));

		return { successIds, failedIds };
	}

	handleSuccessResponse({ response, requestIds, successMessage }) {
		let { successIds, failedIds } = this.getResponseIds(response, requestIds), messagesList = A([]);

		if (successIds.length) {
			messagesList.pushObject({ text: this.intl.t(successMessage, { count: successIds.length, module: this.getModuleName(successIds.length) }) });
		}

		const failedCount = failedIds.length;
		
		if(failedCount) {
			const isSingle = failedCount === 1;
			const isMultiple = failedCount > 1;

			if (isSingle) {
				// Single failure: show simple message
				messagesList.pushObject({
					text: this.intl.t('fs.tasks.bulk_actions.error_messages.single_task_delete')
				});
			} else if (isMultiple) {
				// Multiple failures: set modal data and show clickable link
				if (this.args.updateModalData && response?.errors) {
					this.args.updateModalData('bulkFailedItemsInfo', response.errors);
					this.args.updateModalData('bulkSelectedItems', this.args.selectedRows);
					this.args.updateModalData('bulkActionType', 'delete');
				}

				const failMsg = this.intl.t('fs.tickets.delete_failure_message');

				messagesList.pushObject({
					link: {
						text: `${failedIds.length} ${this.getModuleName(failedIds.length)}`,
						action: this.args.openFailureModal
					}
				});
				messagesList.pushObject({
					text: failMsg
				});
			}
		}
		this.showFlashMessages(messagesList, failedIds.length > 0);
		this.args.onSuccessCallback();
	}

}