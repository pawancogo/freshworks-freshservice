import Component from "@glimmer/component";

import { inject as service } from "@ember/service";
import { task } from "ember-concurrency";
import { action } from "@ember/object";
import { mapBy } from "macro-decorators";
import { A, isArray} from '@ember/array';
import { isPresent } from '@ember/utils';
import { loc } from '@ember/string';
import { getOwner } from '@ember/application';
import { openUrl, appendAddnKeyBasedOnFlag } from "freshservice/utils/common";
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import keyStrokes from "freshservice/constants/keyboard-code-enums";
import { DELETE_PARENT_TICKET, DELETE_TICKET, DELETE_ARCHIVED_TICKET, DELETE_STATUS_INCIDENT_TICKET, MAJOR_INCIDENT, DELETE_SR_WITH_CHILD_INCIDENTS } from 'freshservice/constants/tickets/details';
import { generateTktDeleteUrl } from "freshservice/utils/modules/ticket/common";

export default class DeleteComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;

	responseObj = {};
	finishedItems = A([]);
	undoAction = false;
	config = this.args.config;
	anchorTag = `<a href='%@' target='_blank' rel='noreferrer noreferrer'>%@</a>`;
	module = this.intl.t(`fs.modules.${this.args.module}`);
	modules = this.intl.t(`fs.modules.${this.args.modulePlural}`);

	@mapBy("selectedItems", "displayId") displayIds;

	// anything newly added in constructor, or direct computation when creating component instance variable, that needed to be added in withArguments also, after args assignment.
	constructor() {
		super(...arguments);
		this.setChildReference();
	}

	get selectedItems() {
		if (isPresent(this.args.selectedRows)) {
			let selectedInputRows = isArray(this.args.selectedRows)
				? A(this.args.selectedRows)
				: A([this.args.selectedRows]);
			// eslint-disable-next-line ember/no-side-effects
			this.finishedItems = selectedInputRows;
			return selectedInputRows;
		}
		if (isPresent(this.finishedItems) && this.undoAction) {
			return this.finishedItems;
		}
		// eslint-disable-next-line ember/no-side-effects
		this.finishedItems = A([this.args.highlightedRow]);
		return A([this.args.highlightedRow]);
	}

	@action
	transitionTicketDetail(id) {
		return this.router.transitionTo('tickets.show.index', id);
	}

	withArgument(args) {
		this.args = args;

		this.module = this.intl.t(`fs.modules.${this.args.module}`);
		this.modules = this.intl.t(`fs.modules.${this.args.modulePlural}`);
		this.setChildReference();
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

	targetLink(humanDisplayId, displayId) {
		let href = loc(this.config.showPageUrl, [displayId]);
		return loc(this.anchorTag, [href, humanDisplayId]);
	}

	async singleDeleteAction(params = {}) {
		const requestUrl = generateTktDeleteUrl(this.args.archived, this.displayIds, params, true);
		await this.fetch.request(requestUrl, {
			method: "DELETE",
		})
			.then(() => {
				let toasterKey = this.args.deleteToasterKey ? this.args.deleteToasterKey : "fs.tickets.delete_success_message";
				this.responseObj.succMsg = this.intl.t(toasterKey, { count: 1, module: this.module });
				if (!this.args.hideUndoAction) {
					this.responseObj.undoFunc = this.restoreAction;
					this.responseObj.undoIds = this.displayIds;
				}
				this.handleSuccessResponse();
			})
			.catch((errorResponse) => {
				this.handleFailureResponse(errorResponse, this.displayIds[0]);
				this.args.resetSelectionCallback?.();
			});
	}

	async bulkDeleteAction() {
		await this.fetch.request(`tickets/delete_multiple?ids=${this.displayIds}`, {
			method: "DELETE",
		})
			.then((response) => {
				const bulkDeleteSuccessMsg = appendAddnKeyBasedOnFlag('fs.tickets.delete_success_message', this.args.actionsHandledInBG, '_shortly');
				if (response?.success === 'partial') {
					this.responseObj.errorHash = response.errors;
					this.responseObj.failMsg = this.intl.t(
						"fs.tickets.delete_failure_message"
					);
					let failedIds = this.failedTicketIds(response.errors);
					let successIds = this.displayIds.filter(
						(id) => !failedIds.includes(id)
					);
					if (successIds.length) {
						this.responseObj.succMsg = this.intl.t(
							bulkDeleteSuccessMsg,
							{
								count: successIds.length,
								module: successIds.length === 1 ?
								this.module : this.modules
							}
						);
						if(!this.args.hideUndoAction) {
							this.responseObj.undoFunc = this.restoreAction;
							this.responseObj.undoIds = successIds;
						}
					}
					this.handleSuccessResponse();
				} else {
					this.responseObj.succMsg = this.intl.t(
						bulkDeleteSuccessMsg,
						{ count: this.displayIds.length, module: this.modules }
					);
					if(!this.args.hideUndoAction) {
						this.responseObj.undoFunc = this.restoreAction;
						this.responseObj.undoIds = this.displayIds;
					}
					this.handleSuccessResponse();
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
				this.args.resetSelectionCallback();
			});
	}

	async singleRestoreAction(deletedId) {
		const ticket = this.selectedItems[0]
		const canRestoreTicket = ticket.currentType !== MAJOR_INCIDENT || this.currentAccount.hasFeature('major_incident');
		if(canRestoreTicket){
			await this.selectedItems[0].restore()
				.then(() => {
					let toasterKey = this.args.restoreToasterKey ? this.args.restoreToasterKey : "fs.tickets.restore_success_message";
					this.flashMessages.success(this.intl.t(toasterKey, { count: 1, module: this.module }));
					// Ctrl in Windows / Cmd in Mac - key pressed by the user for new tab navigation
					if (event?.ctrlKey || event?.metaKey) {
						openUrl("tickets", deletedId, true);
					} else {
						if(this.args.isShowPage) {
							getOwner(this).lookup("route:tickets.show.index").refresh();
						} else {
							this.router.transitionTo('tickets.show.index', deletedId);
						}
					}
				})
				.catch((errorResponse) => {
					let humanDisplayId = errorResponse.errors?.[0].detail?.human_display_id;
					let displayId = errorResponse.errors?.[0].detail?.display_id;
					if(humanDisplayId && displayId) {
						this.flashMessages.danger(this.intl.t('fs.tickets.restore_single_failure', {
							parent_ticket_id: this.targetLink(`#${humanDisplayId}`, displayId)
						}), { sticky: true, htmlSafe: true });
					} else {
						this.handleFailureResponse(errorResponse, deletedId);
					}
					this.args.resetSelectionCallback?.();
				});
		} else {
			this.flashMessages.danger(this.intl.t("fs.tickets.restore_single_failure_message", {display_id: `#MI-${deletedId}`}))
		}
	}

	async bulkRestoreAction(deletedIds) {
		await this.selectedItems[0].bulkRestore({
			ids: deletedIds
		})
				.then((response) => {
					const bulkRestoreSuccessMsg = appendAddnKeyBasedOnFlag('fs.tickets.restore_success_message', this.args.actionsHandledInBG, '_shortly');
					if (response?.success === 'partial') {
						this.responseObj.failMsg = this.intl.t(
							"fs.tickets.restore_failure_message"
						);
						let failedIds = this.failedTicketIds(response.errors);
						let successIds = this.displayIds.filter(
							(id) => !failedIds.includes(id)
						);
						if (successIds.length) {
							this.responseObj.succMsg = this.intl.t(
								bulkRestoreSuccessMsg,
								{
									count: successIds.length,
									module: successIds.length === 1 ?
									this.module : this.modules
								}
							);
						}
						this.responseObj.errorHash = response.errors;
						this.handleSuccessResponse();
					} else {
							this.flashMessages.success(
							this.intl.t(bulkRestoreSuccessMsg, {
								count: deletedIds.length, module: this.modules
							})
						);
						this.args.onBulkActionSuccessCallback();
					}
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
					this.args.resetSelectionCallback();
				});
	}

	@(task(function* () {
		this.responseObj = {};
		let hasStatusPageIncident = this.args.selectedRows.some(entity => !!entity.statusPageRefId);
		if (this.selectedItems.length === 1) {
			if (this.args.toggleShowActionConfirmation) {
				const attributeActionMap = [{
					value: this.selectedItems[0].isParentSrTicket,
					name: DELETE_PARENT_TICKET
				}, {
					value: this.args.archived,
					name: DELETE_ARCHIVED_TICKET
				}, {
					value: hasStatusPageIncident,
					name: DELETE_STATUS_INCIDENT_TICKET
				}];
				// If the ticket is a parent SR ticket, checked when single delete action is triggered, 0th element will have the selected ticket for deletion
				if(this.selectedItems[0].isParentSrTicket) {
					let totalIncidents;
					try {
						const { incident = 0, major_incident = 0} = yield this.selectedItems[0].getChildTicketsCounts();
						totalIncidents = incident + major_incident;
					}
					catch(e) {
						this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
					}
					// if there are child incident/MI tickets show this delete modal
					if(totalIncidents > 0) {
						attributeActionMap.unshift({
							value: true,
							name: DELETE_SR_WITH_CHILD_INCIDENTS
						});
					}
				}

				let actionName = attributeActionMap.find((attributeObj) => attributeObj.value)?.name || DELETE_TICKET;
				const actionTriggerId = "[data-test-id='delete-button']";
				this.args.toggleShowActionConfirmation(actionName, actionTriggerId);
			} else if (hasStatusPageIncident && this.args.toggleShowActionConfirmationForStatusIncident) {
				this.args.toggleShowActionConfirmationForStatusIncident(DELETE_STATUS_INCIDENT_TICKET, this);
			} else {
				yield this.singleDeleteAction();
			}
		} else {
			if(hasStatusPageIncident && this.args.toggleShowActionConfirmationForStatusIncident) {
				this.args.toggleShowActionConfirmationForStatusIncident(DELETE_STATUS_INCIDENT_TICKET, this);
			} else {
				yield this.bulkDeleteAction();
			}
		}
		this.args.dropdownElement?.actions?.close?.();
	}).drop())
	deleteAction;

	@action
	async restoreAction(deletedIds) {
		this.responseObj = {};
		this.undoAction = true;
		if (deletedIds.length === 1) {
			await this.singleRestoreAction(deletedIds[0]);
			this.undoAction = false;
		} else {
			await this.bulkRestoreAction(deletedIds);
			this.undoAction = false;
		}
	}

	@action
	async deleteForever(deletedIds) {
		await this.fetch
			.request(`tickets/delete_forever?ids=${deletedIds}`, {
				method: "DELETE",
			})
			.then(() => {
				let toasterMsg;
				if(this.args.deleteForeverToasterKey) {
					toasterMsg = this.intl.t(this.args.deleteForeverToasterKey, { 'module': this.module })
				} else {
					const deleteForeverMsg = appendAddnKeyBasedOnFlag('fs.tickets.delete_forever_success', this.args.actionsHandledInBG, '_shortly');
					toasterMsg = this.intl.t(deleteForeverMsg, { 'module': this.modules });
				}
				this.flashMessages.success(toasterMsg, { htmlSafe: true });
				this.args.onBulkActionSuccessCallback();
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t("fs.errors.something_went_wrong")
				);
			});
	}

	@action
	async emptyTrash() {
		await this.fetch
			.request(`tickets/empty_trash`, {
				method: "DELETE",
			})
			.then(() => {
				const emptyTrashMsg = appendAddnKeyBasedOnFlag('fs.tickets.delete_forever_success', this.args.actionsHandledInBG, '_shortly');
				this.flashMessages.success(
					this.intl.t(emptyTrashMsg, { 'module': this.modules }),
					{ htmlSafe: true }
				);
				this.args.onBulkActionSuccessCallback();
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t("fs.errors.something_went_wrong")
				);
			});
	}

	@action
	handleSuccessResponse() {
		let messagesList = [];
		let failMsg;
		if (this.responseObj.errorHash) {
			let failureIdLength = this.failedTicketIds(this.responseObj.errorHash).length;
			if (failureIdLength === 1) {
				let errorCode = this.responseObj.errorHash[0].code;
				failMsg = this.intl.t(`fs.bulk_actions.error_heading.${errorCode}`);
				let ticketDisplayId = this.responseObj.errorHash[0].ids[0];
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
				this.args.updateModal("bulkFailedItemsInfo", this.responseObj.errorHash);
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
		if (this.responseObj.succMsg) {
			messagesList.push({
				text: this.responseObj.succMsg,
			});
		}
		if (this.responseObj.undoFunc) {
			messagesList.push({
				link: {
					text: this.intl.t("fs.common.undo"),
					action: this.responseObj.undoFunc,
					params: this.responseObj.undoIds
				},
			});
		}

		this.flashMessages.clearMessages();
		const uniqueClass = `flash-undo-action-${this.responseObj?.undoIds?.join('-')}`;
		if (this.responseObj.errorHash) {
			this.flashMessages.danger(null, { messages: messagesList, sticky: true, class: uniqueClass });
		} else {
			this.flashMessages.success(null, { messages: messagesList, sticky: true, class: uniqueClass });
		}
		if (this.responseObj.undoFunc) {
			const ids = this.responseObj.undoIds; // saving reference of ids before the function call resets it
			this.args.onBulkActionSuccessCallback({
				restoreAction: () => {
					this.responseObj.undoFunc.call(this, ids);
					return ids;
				}
			});
		} else {
			this.args.onBulkActionSuccessCallback();
		}
	}

	@action
	handleFailureResponse(errorMessage, ticketDisplayId) {
		this.flashMessages.clearMessages();
		if (errorMessage.errors?.[0].code === "access_denied" ||
			errorMessage.errors?.[0].status === HTTP_STATUS_CODES.Forbidden.toString()) {
			let failMsg = this.intl.t(`fs.bulk_actions.error_heading.access_denied`);
			let ticketHumanDisplayId = this.humanDisplayId(ticketDisplayId);
			let messagesList = [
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
			this.flashMessages.danger(null, { messages: messagesList, sticky: true });
		} else {
			this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
		}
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
