import Component from "@glimmer/component";

import { inject as service } from "@ember/service";
import { task } from "ember-concurrency";
import { action } from "@ember/object";
import { mapBy } from "macro-decorators";
import { A, isArray} from '@ember/array';
import { isPresent } from '@ember/utils';
import { getOwner } from '@ember/application';
import { openUrl, openUrlInPjax } from "freshservice/utils/common";
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import keyStrokes from "freshservice/constants/keyboard-code-enums";

export default class SpamComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;

	deactivatedRequesters = "";
	responseObj = {};
	finishedItems = A([]);
	undoAction = false;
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

	get showMarkasSpamTooltip() {
		return this.intl.t('fs.tickets.mark_as_spam').length > 20;
	}

	get showNotSpamTooltip() {
		return this.intl.t('fs.tickets.not_spam').length > 20;
	}

	get unspamButtonText() {
		let transKey = this.args.isShowPage ? "fs.tickets.details.report_not_spam" : "fs.tickets.not_spam"
		return this.intl.t(transKey);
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
			acc = acc.concat(item.ids);
			return acc;
		}, []);
	}

	checkAndDeactivateRequesters(spamResponse) {
		this.deactivatedRequesters = "";
		const canDeleteContact = this.currentUser.hasAbility("delete_contact");
		const hasSpamRequesters = spamResponse.meta.requester_ids.length > 0;
		if (canDeleteContact && hasSpamRequesters) {
			// Block Requester check
			let requesterIds = [...new Set(spamResponse.meta.requester_ids)]; // removing duplicates
			this.deactivatedRequesters = requesterIds
				.map((requesterId) => this.store.peekRecord("requester", requesterId)?.name)
				.join(", ");
			this.responseObj.requesterItem = [
				{
					text: this.intl.t("fs.tickets.spam_deactivate_requester"),
				},
				{
					link: {
						text: this.intl.t("fs.common.yes"),
						action: this.deactivateRequester,
						params: spamResponse.meta.requester_ids,
					},
				},
			];
		}
	}

	async singleSpamAction(params = {}) {
		await this.selectedItems[0].markAsSpam(params)
			.then(() => {
				this.responseObj.succMsg = this.intl.t(
					"fs.tickets.spam_success_message",
					{ count: 1 , module: this.module}
				);
				if(!this.args.hideUndoAction) {
					this.responseObj.undoFunc = this.unSpamAction;
					this.responseObj.undoIds = this.displayIds;
				}
				this.handleSuccessResponse();
			})
			.catch((errorResponse) => {
				this.handleFailureResponse(errorResponse, this.displayIds[0]);
				this.args.resetSelectionCallback?.();
			});
	}

	async bulkSpamAction() {
		await this.selectedItems[0].bulkSpam({
			ids: this.displayIds,
			})
			.then((response) => {
				if (response.success.ids.length) {
					const bulkSpamMsg = this.args.actionsHandledInBG ? 'fs.tickets.spam_shortly_success_message' :  'fs.tickets.spam_success_message';
					this.responseObj.succMsg = this.intl.t(
						bulkSpamMsg,
						{
							count: response.success.ids.length,
							module: response.success.ids.length === 1 ?
							this.module : this.modules
						}
					);
					if(!this.args.hideUndoAction) {
						this.responseObj.undoFunc = this.unSpamAction;
						this.responseObj.undoIds = response.success.ids;
					}
				}

				this.checkAndDeactivateRequesters(response);

				if (response.errors) {
					this.responseObj.failMsg = this.intl.t(
						"fs.tickets.spam_failure_message"
					);
					this.responseObj.errorHash = response.errors;
				}
				this.handleSuccessResponse();
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
				this.args.resetSelectionCallback?.();
			});
	}

	async singleUnSpamAction(spamId) {
		await this.selectedItems[0].markAsUnSpam()
			.then(() => {
				this.flashMessages.success(
					this.intl.t("fs.tickets.unspam_success_message",
						{ count: 1, module: this.module })
				);
				// Ctrl in Windows / Cmd in Mac - key pressed by the user for new tab navigation
				if (event?.ctrlKey || event?.metaKey) {
					openUrl("tickets", spamId, true);
				} else {
					if(this.args.isShowPage) {
						getOwner(this).lookup("route:tickets.show.index").refresh();
					} else {
						this.router.transitionTo('tickets.show.index', spamId);
					}
				}
			})
			.catch((errorResponse) => {
				this.handleFailureResponse(errorResponse, spamId);
				this.args.resetSelectionCallback?.();
			});
	}

	async bulkUnSpamAction(spamIds) {
		await this.selectedItems[0].bulkUnSpam({
				ids: this.displayIds,
			})
			.then((response) => {
				const bulkUnSpamMsg = this.args.actionsHandledInBG ? 'fs.tickets.unspam_shortly_success_message' :  'fs.tickets.unspam_success_message';
				if (response) {
					let failedIds = this.failedTicketIds(response.errors);
					if (failedIds.length) {
						this.responseObj.failMsg = this.intl.t(
							"fs.tickets.unspam_failure_message"
						);
						this.responseObj.errorHash = response.errors;
					}
					let successIds = spamIds.filter(
						(value) => !failedIds.includes(value)
					);
					if (successIds.length) {
						let restoredSpamIds = spamIds.length - failedIds.length;
						this.responseObj.succMsg = this.intl.t(
							bulkUnSpamMsg,
							{
								count: restoredSpamIds,
								module: restoredSpamIds === 1?
								this.module : this.modules
							}
						);
					}
					this.handleSuccessResponse();
				} else {
					this.flashMessages.success(
						this.intl.t(bulkUnSpamMsg, {
							count: spamIds.length,
							module: this.modules
						})
					);
					this.args.onBulkActionSuccessCallback();
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
				this.args.resetSelectionCallback?.();
			});
	}

	@(task(function* () {
		this.responseObj = {};
		let hasStatusPageIncident = this.args.selectedRows.some(entity => !!entity.statusPageRefId);
		if (this.selectedItems.length === 1) {
			// Show confirmation before spam if needed.
			if(hasStatusPageIncident && this.args.toggleShowActionConfirmation) {
				let confirmationKey = this.args.showSpamConfirmation ? 'spam_with_status_incident' : 'status_incident_spam'
				this.args.toggleShowActionConfirmation(confirmationKey, this);
			}
			else if(hasStatusPageIncident && this.args.toggleShowActionConfirmationForStatusIncident) {
				this.args.toggleShowActionConfirmationForStatusIncident('status_incident_spam', this);
			}
			else if(this.args.showSpamConfirmation) {
				if(this.selectedItems?.[0]?.isParentSrTicket) {
					let totalIncidents;
					try {
						const { incident = 0, major_incident = 0} = yield this.selectedItems[0].getChildTicketsCounts();
						totalIncidents = incident + major_incident;
					}
					catch(e) {
						this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
					}
					const spamModalKey = totalIncidents > 0 ? 'spam_sr_with_child_incidents' : 'spam';
					this.args.toggleShowActionConfirmation(spamModalKey, "#spam-button");
				}
				else {
					this.args.toggleShowActionConfirmation('spam', "#spam-button");
				}
			}
			else {
				let isUserAgent = this.agentsGroupsService.agents.findBy('id', this.selectedItems[0].requester.id);
				// if the used of single ticket being spammed is requester, will use bulk spam call -> to get deactivate requester link
				if (isUserAgent) {
					yield this.singleSpamAction();
				} else {
					yield this.bulkSpamAction();
				}
			}
		} else {
			if(hasStatusPageIncident && this.args.toggleShowActionConfirmationForStatusIncident) {
				this.args.toggleShowActionConfirmationForStatusIncident('status_incident_spam', this);
			}
			else {
				yield this.bulkSpamAction();
			}
		}
		this.args.dropdownElement?.actions.close();
	}).drop())
	spamAction;

	@action
	async unSpamAction(spamIds) {
		this.responseObj = {};
		this.undoAction = true;
		if (spamIds.length === 1) {
			await this.singleUnSpamAction(spamIds[0]);
			this.undoAction = false;
		} else {
			await this.bulkUnSpamAction(spamIds);
			this.undoAction = false;
		}
	}

	@action //pending API V2 change from backend
	async deactivateRequester(requesterIds) {
		await this.fetch
			.request(`requesters/delete_multiple?ids=${requesterIds}`, {
				method: "DELETE",
			})
			.then(() => {
				this.flashMessages.success(
					this.intl.t("fs.tickets.deactivate_requester_success", {
						names: this.deactivatedRequesters,
					})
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
			let failureIdLength = this.failedTicketIds(this.responseObj.errorHash)
				.length;
			if (failureIdLength === 1) {
				let errorCode = this.responseObj.errorHash[0].code;
				failMsg = this.intl.t(
					`fs.bulk_actions.error_heading.${errorCode}`
				);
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
				this.args.updateModal(
					"bulkFailedItemsInfo",
					this.responseObj.errorHash
				);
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

		if (this.responseObj.requesterItem) {
			messagesList = messagesList.concat(this.responseObj.requesterItem);
		}
		this.flashMessages.clearMessages();
		let uniqueClass = '';
		if(this.responseObj.undoIds && Array.isArray(this.responseObj.undoIds)) {
			uniqueClass = `flash-undo-action-${this.responseObj.undoIds.join('-')}`;
		}
		if (this.responseObj.errorHash) {
			this.flashMessages.danger(null, { messages: messagesList, sticky: true, class: uniqueClass });
		} else {
			this.flashMessages.success(null, { messages: messagesList, sticky: true, class: uniqueClass });
		}
		this.args.onBulkActionSuccessCallback({
			restoreAction: () => {
				const ids = this.responseObj.undoIds; // saving reference of ids before below function call rest it.
				this.responseObj?.undoFunc?.call?.(this, this.responseObj.undoIds);
				return ids
			}
		});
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

	// ToDo: Coverage in quickActions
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
