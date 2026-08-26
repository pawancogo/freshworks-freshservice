import Component from "@glimmer/component";

import { inject as service } from "@ember/service";
import { task } from "ember-concurrency";
import { action } from "@ember/object";
import { mapBy } from "macro-decorators";
import { A, isArray} from "@ember/array";
import { isPresent } from '@ember/utils';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import keyStrokes from "freshservice/constants/keyboard-code-enums";
import { appendAddnKeyBasedOnFlag } from "freshservice/utils/common";

const CLOSED = 5;

export default class CloseComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service moduleFields;

	@mapBy("selectedItems", "displayId") displayIds;
	
	responseObj = {};
	disableNotification = false;
	module = this.intl.t(`fs.modules.${this.args.module}`);
	modules = this.intl.t(`fs.modules.${this.args.modulePlural}`);

	constructor() {
		super(...arguments);
		this.setChildReference();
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

	get closedStatus() {
		let option = this.moduleFields.getStatusFieldLabel(this.args.module.toLowerCase(), CLOSED);
		return option.value.toLowerCase() || '';
	}

	@action
	transitionTicketDetail(id) {
		return this.router.transitionTo('tickets.show.index', id);
	}

	withArgument(args) {
		this.args = args;

		this.module = this.intl.t(`fs.modules.${this.args.module}`);
		this.modules = this.intl.t(`fs.modules.${this.args.modulePlural}`);
	}

	@action
	setChildReference() {
		if (this.args?.setReferenceToParent) {
			this.args?.setReferenceToParent(this);
		}
	}

	humanDisplayId(ticketDisplayId) {
		return this.selectedItems.findBy("displayId", ticketDisplayId)
			.humanDisplayId;
	}

	failedTicketIds(errorResponse) {
		return errorResponse.reduce((acc, item) => {  
		  acc = acc.concat(item.ids)
		  return acc;  
		}, []);
	}

	async singleCloseAction() {
		await this.selectedItems[0].close()
			.then(() => {
				this.flashMessages.success(
					this.intl.t("fs.tickets.close_success_message",
					{ count: 1, module: this.module })
				);
				this.args.onBulkActionSuccessCallback();
			})
			.catch((errorResponse) => {
				this.responseObj.errorHash = {
					errors: [{
						code: errorResponse.errors[0].detail.code,
						ids: errorResponse.errors[0].detail.ids,
						status: errorResponse.errors[0].status
					}]
				};
				this.handleFailureResponse(this.displayIds[0]);
				this.args.resetSelectionCallback?.();
			});
	}

	async bulkCloseAction() {	
		await this.selectedItems[0].bulkClose({
			ids: this.displayIds,
			disable_notification: this.disableNotification
		})
		.then((response) => {
			if (response) {
				this.responseObj.failMsg = this.intl.t(
					"fs.tickets.close_failure_message", { status: this.closedStatus }
				);
				this.responseObj.errorHash = response;
				this.handleFailureResponse();
			} else {
				const bulkCloseMsg = appendAddnKeyBasedOnFlag('fs.tickets.close_success_message', this.args.actionsHandledInBG, '_shortly');
				this.flashMessages.success(
					this.intl.t(bulkCloseMsg, {
						count: this.displayIds.length,
						module: this.modules
					})
				);
			}
			this.args.onBulkActionSuccessCallback();
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			this.args.resetSelectionCallback();
		});
	}

	@(task(function* (options, event=window.event) {
		this.responseObj = {};
		//This task will also get triggered from ticket list component 
		// via keyboard shortcuts (close, close without notification)
		if((event?.shiftKey && event?.key !== '~') || options?.disableNotification) {
			this.disableNotification = true;
		}
		if (this.selectedItems.length === 1 && !this.disableNotification) {
			yield	this.singleCloseAction();
		} else {
			yield this.bulkCloseAction();
			this.disableNotification = false;
		}
		this.args.dropdownElement?.actions.close();
	}).drop())
	closeAction;

	@action
	handleFailureResponse(ticketId = null) {
		let messagesList = [];
		let failMsg;
		let failedTicketErrors = this.responseObj.errorHash.errors;
		let ticketDisplayId = ticketId;

		if (failedTicketErrors) {
			let failureIdLength = this.failedTicketIds(failedTicketErrors).length;

			if (failureIdLength === 1) {
				if (failedTicketErrors[0].status === HTTP_STATUS_CODES.Forbidden.toString()) {
					failMsg = this.intl.t(`fs.bulk_actions.error_heading.access_denied`)
				} else {
					let errorCode = failedTicketErrors[0].code;
					ticketDisplayId = failedTicketErrors[0].ids[0];
					failMsg = `${this.intl.t('fs.tickets.close_failure_message', { status: this.closedStatus })} - `;
					failMsg += this.intl.t(`fs.bulk_actions.error_heading.${errorCode}`);
				}

				let ticketHumanDisplayId = this.humanDisplayId(ticketDisplayId);
				messagesList = [
					{
						link: {
							text: `#${ticketHumanDisplayId}`,
							action: () => this.transitionTicketDetail(ticketDisplayId),
						},
					},
					{
						text: failMsg,
					},
				];
			} else {
				this.args.updateModal("bulkFailedItemsInfo", failedTicketErrors);
				this.args.updateModal("bulkSelectedItems", this.selectedItems);
				messagesList = [
					{
						link: {
							text: `${failureIdLength} ${this.modules}`,
							action: this.args.openFailureModel,
						},
					},
					{
						text: this.responseObj.failMsg,
					},
				];
			}
		}
		this.flashMessages.clearMessages();
		this.flashMessages.danger(null, { messages: messagesList, sticky: true });
	}

	@action
	handleTabPress(event) {
		let listElements = document.querySelectorAll(`.${this.args.containerElement} button`);
		let lastIndex = listElements?.length - 1;
		let lastListElement = listElements[lastIndex];

		if(!event.shiftKey && event.keyCode === keyStrokes.TAB &&
			event.target === lastListElement) {
			this.args.dropdownElement?.actions.close();
		}
	}
}