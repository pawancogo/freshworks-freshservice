import Component from '@glimmer/component';
import { task, timeout } from 'ember-concurrency';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, computed } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";
import { A } from '@ember/array';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import { ORPHAN_TICKET, PARENT_TICKET, CHILD_TICKET, INCIDENT, RELATED_TICKETS_RADIO_OPTIONS  } from 'freshservice/constants/tickets/details';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import translatePaths from 'freshservice/utils/translate-path-value';
import { RESTORE_TIMEOUT } from 'freshservice/constants/common/tasks';
import { openUrl } from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const CT_STARTPAGE = 1;
const CT_PERPAGE = 30;
const CT_CUSTOM_MODEL = 'ember-infinity-custom-model/child-ticket';
const CT_CUSTOM_MODEL_ARCHIVED = 'ember-infinity-custom-model/archived-child-ticket';
const DEBOUNCE_DELAY = 500;
const EOB_TICKET_SOURCE_ID = 13;
const EOF_TICKET_SOURCE_ID = 18;
const FILTERS_OPTION = {
	DEFAULT: 'active',
	ARCHIVED: 'archived'
};
const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel() {
		this.canLoadMore = true;
	}
});

class BrAddChildTicket {
	@tracked hidden = null;
	@tracked editable = true;
}

/**
 * The `childTicketsList`, `loadMoreChildTickets` and `loadMoreChildTickets` member variables/methods in this
 * component will refer to parent ticket or child tickets depending on whether the current ticket is a parent
 * or a child (hierarchy).
 * In other words, some of the variable/functions named "child tickets" in this component simply means "related tickets".
 */
export default class ModuleTicketDetailsRelatedTicketsComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service infinity;
	@service flashMessages;
	@service emberInfinityCustomStore;
	@service currentAccount;
	@service currentUser;
	@service marketplaceAdapter;
	@service('tickets') ticketsService;
	@service workspaces;
	@service similarTickets;
	@service('freddy/freddy-feedback') freddyFeedback;

	/* 
        This param {shouldShowIncidentFormAsDefault} has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	shouldShowIncidentFormAsDefault = false
	isParentTicketAssociationEnabled = this.currentAccount.hasTempFeature('itsm_parent_association');
	@tracked isParentTicketFlow;
	@tracked childTicketAddToggle = false;
	@tracked childTicketsList = [];
	@tracked childTicketsArchivedList = [];
	@tracked childTicketsCount = 0;
	@tracked archivedChildTicketsCount = 0;
	@tracked newChild = true;
	@tracked associatedTicketsInfinityModel = null;
	@tracked currentChildPage = 1;
	@tracked currentArchivedChildPage = 1;
	@tracked endOfChildTickets = false;
	@tracked endOfArchivedChildTickets = false;
	@tracked associatedChildTickets = new Map();
	@tracked modalSubmitDisabled = true;
	@tracked childTicket = true;
	@tracked saveButton = this.intl.t('fs.common.save');
	// generic modal can be used to add new Incident, SR or existing case/query/incident/Major incident
	@tracked showAddChildModal = false;
	@tracked showAddParentModal = false;
	@tracked newFormSchema = null;
	@tracked showIncidentForm = this.shouldShowIncidentFormAsDefault;
	@tracked brAddChildTicket = new BrAddChildTicket();
	@tracked successorPredecessorTicketsResponse;
	@tracked archivedSuccessorTicketsResponse;
	@tracked moduleConfig = {
		module: MODULE_CONFIG.module,
		excludedFields: TICKET_EXCLUDED_FIELDS,
		defaultSelectedOptions: this.currentAccount.isMultiWorkspaceMode ? { ...TICKET_DEFAULT_SELECTED_OPTIONS, workspaceId: this.defaultWsIdForChildTicket } : TICKET_DEFAULT_SELECTED_OPTIONS,
		fieldsMap: NEW_TICKET_FIELDS_MAP,
		filterWorkspaceChoices: false,
		workspacesToShow: this.workspacesToShow,
		fieldConfig: NEW_TICKET_FILED_CONFIG,
		uniqueId: 'related-tickets'
	};
	@tracked srWorkspaceFilter = {};
	@tracked successorPredecessorTicketsConfig;
	@tracked triggerchildTicketsCountChange;
	@tracked linkedTicketModel;
	@tracked linkedTicketAssociations;
	@tracked linkedTicketDefaultTab;

	// Flag to rerender the multitab Nav since it doesn't update the tabs dynamically when the tabs list is changed
	@tracked isTicketAddDeleteToList = false;
	@tracked showFailedTicketsSlider = false;
	@tracked failedTicketsListData = {};
	@tracked similarTicketsCount = 0;
	@tracked similarTicketSuggestions;

	isEOBTicket = this.currentAccount.hasFeature('employee_onboarding') && this.ticketModel.source === EOB_TICKET_SOURCE_ID;
	isEOFTicket = this.currentAccount.hasFeature('offboarding') && this.ticketModel.source === EOF_TICKET_SOURCE_ID;
	updateTabCount = this.args.updateTabCount;
	isSR = this.ticketModel.isServiceRequest;
	hasEditPermission = this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.ticketModel);
	addChildRadioOptions = translatePaths(RELATED_TICKETS_RADIO_OPTIONS, this.intl);

	get workspaceOptions() {
		return this.workspaces.getCurrentUserWorkspaces(false);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showWorkspaceFilter() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	@tracked showLinkedAssociations = false;

	get showAddChildTktBtn() {
		// Show add button only if the user has edit permision and no BR is configured to hide
		let showAddBtn = this.hasEditPermission && !this.ticketModel.archived && !this.brAddChildTicket.hidden;

		if(this.isSR) {
			showAddBtn = showAddBtn
				&& this.currentAccount.hasFeature('service_catalog')
				// BR configured to show "add-child" can only override restrictions due to approval status
				&& (this.ticketModel.isActiveSR || this.brShowAddChildExecutable);
		}

		return showAddBtn;
	}

	get showAddParentTktBtn() {
		// Show add parent only when parent-ticket feature is enabled, user has edit permission,
		// ticket is not archived, and ticket is not already a child (a ticket can have only one parent)
		let showAddBtn = this.hasEditPermission && !this.ticketModel.archived;

		if (this.isSR) {
			showAddBtn = showAddBtn
				&& this.currentAccount.hasFeature('service_catalog')
				&& this.ticketModel.isActiveSR;
		}

		return showAddBtn;
	}

	get showAddRelatedTktBtn() {
		return this.showAddParentTktBtn || this.showAddChildTktBtn;
	}

	get isNonITChildTicket() {
		return this.currentAccount.isMultiWorkspaceMode && this.ticketModel.isServiceRequest;
	}

	get currentTab() {
		return this.args.currentTab;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.ticketModel);
	}

	/* 
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showSwitcher() {
		return this.newChild;
	}

	get hasTicketArchivalFeature() {
		return this.currentAccount.hasTempFeature('ticket_archival');
	}

	get workspacesToShow() {
		let allWorkspaces = this.workspaces.allWorkspaces;
		let workspacesToShow = this.currentAccount.incidentEnabledWorkspaces;

		if(this.isNonITChildTicket) {
			workspacesToShow = allWorkspaces.filter(ws => !workspacesToShow.includes(+ws.id)).map(ws => +ws.id);
		}

		return workspacesToShow;
	}

	/* 
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	// this is used to return the default selected ws id for child forms
	get defaultWsIdForChildTicket() {
		// make the first workspace in list as default i.e IT workspace
		return this.workspaceOptions?.[0]?.id;
	}

	get brShowAddChildExecutable() {
		// Execute show "add-child" BR only on active tickets
		return this.ticketModel.isActive && this.brAddChildTicket.hidden === false;
	}

	get ticketModel() {
		return this.args.model;
	}

	constructor() {
		super(...arguments);
		this.fetchChildTickets.perform();
		this.fetchPredecessorSuccessorTickets.perform();
		this.applyBrStates();
		this.childTicketsCount = this.currentTab.child_tickets_count || 0;
		this.archivedChildTicketsCount = this.currentTab.archived_child_tickets_count || 0;
		if (this.canShowFreddySuggestions) this.fetchSimilarTicketSuggestions.perform();
	}

	transformRelatedTicketsData(childTickets, needTransform = true){
		if(needTransform) {
			return childTickets.map((childTicket) => {
				let responderName = "";
				if (childTicket.responder_id) {
					responderName = this.store.peekRecord('agent', childTicket.responder_id)?.name;
				} else if (childTicket.responder) {
          responderName = childTicket.responder.name
				}
				return {
					id: childTicket.id,
					archived: childTicket.archived,
					humanDisplayId: childTicket.human_display_id,
					subject: childTicket.subject,
					dueBy: childTicket.due_by,
					requester:childTicket.requester,
					status: childTicket.status,
					priority: childTicket.priority,
					state: childTicket.state,
					createdAt: childTicket.created_at,
					workspaceId: childTicket.workspace_id,
					responderName: responderName,
					slaPaused: childTicket.status_stop_sla_timer
				}
			});
		}
		return childTickets;
	}

	async addChildTicketToList(childTicket, needTransform = true, isParentFlow = false) {
		// Update hierarchy based on flow type
		if (isParentFlow) {
			// When adding a parent ticket, current ticket becomes a child
			this.childTicket = false;
			if(this.ticketModel.hierarchy !== CHILD_TICKET.hierarchy) {
				this.store.pushPayload({
					tickets: {
						id: this.ticketModel.id,
						hierarchy: CHILD_TICKET.hierarchy
					}
				});
			}
		} else {
			// When adding a child ticket, current ticket becomes a parent
			if(this.ticketModel.hierarchy !== PARENT_TICKET.hierarchy) {
				this.store.pushPayload({
					tickets: {
						id: this.ticketModel.id,
						hierarchy: PARENT_TICKET.hierarchy
					}
				});
			}
			this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page]["childTicketAssociated"] });
		}
		this.updateTabCount(1);
		this.updateChildTicketCount(1);

		childTicket = this.transformRelatedTicketsData([childTicket], needTransform)[0];

		await this.emberInfinityCustomStore.unshift(CT_CUSTOM_MODEL, childTicket);
		await this.infinity.unshiftObjects(this.childTicketsList, [childTicket]);

		const flashMessageKey = isParentFlow ? 'fs.tickets.similar_tickets.parent_ticket_added' : 'fs.tickets.child_tickets.child_tickets_associated';
		this.flashMessages.success(this.intl.t(flashMessageKey));
	}

	@(task(function* () {
		let response =  [];
		let archivedResponse =  [];
		this.currentChildPage = 1;
		this.currentArchivedChildPage = 1;
		try {
			if(this.ticketModel.hierarchy == 1) {
				this.childTicket = false;
				response = yield this.ticketModel.parentTicket();
				if (response.parent_ticket?.archived) {
					// To handle when parent ticket is archived.
					archivedResponse = [response.parent_ticket];
					response = [];
				} else {
					response = [response.parent_ticket];
				}
			}
			else if (this.ticketModel.hierarchy == 2) {
				if (this.currentTab.child_tickets_count) {
					response = yield this.ticketModel.childTickets({ page: 1, per_page: CT_PERPAGE, type: FILTERS_OPTION.DEFAULT });
					response = response.child_tickets;
				}
				if (this.currentTab.archived_child_tickets_count) {
					archivedResponse = yield this.ticketModel.childTickets({ page: 1, per_page: CT_PERPAGE, type: FILTERS_OPTION.ARCHIVED });
					archivedResponse = archivedResponse.child_tickets;
				}
			}
			else {
				response = []
			}
			yield this.pushToStore.perform(response, CT_CUSTOM_MODEL, false);
			yield this.pushToStore.perform(archivedResponse, CT_CUSTOM_MODEL_ARCHIVED, true);
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchChildTickets;

	@(task(function* (response, model, archived) {
		let associatedChildTickets = this.transformRelatedTicketsData(response);
		if (archived) {
			this.endOfArchivedChildTickets = associatedChildTickets.length === 0;
		} else {
			this.endOfChildTickets = associatedChildTickets.length === 0;
		}
		this.emberInfinityCustomStore.flushRecords(model);
		yield this.emberInfinityCustomStore.pushRecords(model, associatedChildTickets);
		yield this.updateList.perform(model, archived);
	}).drop()) pushToStore;

	@(task(function* (model, archived) {
		let childTicketsList = yield this.infinity.model(
			model, {
				perPage: CT_PERPAGE,
				startingPage: CT_STARTPAGE,
				store: this.emberInfinityCustomStore,
			}, ExtendedInfinityModel);
		if (archived) {
			this.childTicketsArchivedList = childTicketsList;
		} else {
			this.childTicketsList = childTicketsList;
		}
	}).drop()) updateList;

	@(task(function*() {
		try {
			this.successorPredecessorTicketsResponse = yield this.ticketModel.predecessorAndSuccessorTickets({ successor_type: FILTERS_OPTION.DEFAULT });
			//	The above response will have active successor tickets and active/archived predecessor ticket
			if (this.currentTab.archived_successor_tickets_count) {
				this.archivedSuccessorTicketsResponse = yield this.ticketModel.predecessorAndSuccessorTickets({ successor_type: FILTERS_OPTION.ARCHIVED });
			}
			this.successorPredecessorTicketsConfig = {
				transformRelatedTicketsData: this.transformRelatedTicketsData,
				successorPredecessorTicketsList: this.successorPredecessorTicketsResponse,
				archivedSuccessorTicketsList: this.archivedSuccessorTicketsResponse
			}
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchPredecessorSuccessorTickets;

	@(task(function*(childTicketId) {
		let record = yield this.emberInfinityCustomStore.peekRecord(CT_CUSTOM_MODEL, childTicketId);
		if( record == undefined){
			return;
		}
		yield this.emberInfinityCustomStore.unloadRecord(CT_CUSTOM_MODEL, record);
		let cTicketsArray = yield this.emberInfinityCustomStore.queryAll(CT_CUSTOM_MODEL);
		// tickeModel's hierarchy should be updated when child association is 0
		if(cTicketsArray.length === 0) {
			this.store.pushPayload({
				tickets: {
					id: this.ticketModel.id,
					hierarchy: ORPHAN_TICKET.hierarchy
				}
			});
		}
		yield this.infinity.replace(this.childTicketsList, cTicketsArray);
	}).drop()) removeChildTicketFromList;

	@(task(function*() {
		this.toggleChildModal(false);
		this.toggleParentModal(false);
		yield this.modalSubmitDisabled = true;
	}).drop()) closeModelAndResetProperty;

	@computed
	get noChildTicketsMessage() {
		return this.intl.t('fs.tickets.child_tickets.no_child_ticket')
	}

	@computed
	get addChildTicketMessage() {
		return this.intl.t('fs.tickets.child_tickets.add_child_ticket')
	}

	get childTicketsRemainingCount() {
		return (this.childTicketsCount - this.childTicketsList.length);
	}

	get archivedChildTicketsRemainingCount() {
		return (this.archivedChildTicketsCount - this.childTicketsArchivedList.length);
	}

	get hasChildTicketsRemaining() {
		return this.hasTicketArchivalFeature && this.ticketModel.hierarchy === 2 && this.childTicketsRemainingCount > 0;
	}

	@action
	updateChildTicketCount(countChange) {
		this.triggerchildTicketsCountChange = countChange;
		this.childTicketsCount = Math.max(0, this.childTicketsCount + countChange);
		this.isTicketAddDeleteToList = false;
	}

	@action
	setNewChild(bool){
		this.newChild = bool;
		if( this.newChild == true ){
			// Need to disable this.modalSubmitDisabled
			this.saveButton = this.intl.t('fs.common.save');
		}
		else {
			this.modalSubmitDisabled = (this.associatedChildTickets.size > 0) ? false : true;
			this.saveButton = this.intl.t('fs.common.add');
		}
	}

	@action
	clearChildTickets() {
		this.associatedChildTickets.clear(); //clear the existing values.
	}

	@action
	onClickTicketCheckbox(childTicket, targetElm) {
		if(targetElm.target.checked) {
			// For parent ticket flow, only one ticket can be selected (radio button behavior)
			if (this.isParentTicketFlow) {
				this.associatedChildTickets.clear();
			}
			this.associatedChildTickets.set(childTicket.id, childTicket);
		} else {
			// For radio buttons, unchecking shouldn't happen, but handle it just in case
			if (!this.isParentTicketFlow) {
				this.associatedChildTickets.delete(childTicket.id);
			}
		}
		this.modalSubmitDisabled = (this.associatedChildTickets.size > 0) ? false : true;
	}

	@action
	async onChildTicketCreate(childCreateResp) {
		// For parent ticket flow, API returns parent_ticket, for child ticket flow, it returns child_ticket
		const ticket = childCreateResp.parent_ticket || childCreateResp.child_ticket;
		this.childTicketAddToggle = false;
		this.resetChildAddModal();
		this.addChildTicketToList(ticket, true, this.isParentTicketFlow);
	}

	/** When a ticket is downvoted, remove it from the suggestions list & update count in service */
	@action
	onDownvoteTicket() {
		this.similarTicketSuggestions.unresolved =
			this.similarTicketSuggestions.unresolved.filter(
				(id) => !this.freddyFeedback.downvotedTicketList.includes(id)
			);
		this.similarTicketSuggestions.resolved =
			this.similarTicketSuggestions.resolved.filter(
				(id) => !this.freddyFeedback.downvotedTicketList.includes(id)
			);

		this.similarTicketsCount =
			this.similarTicketSuggestions.resolved.length +
			this.similarTicketSuggestions.unresolved.length;
		this.freddyFeedback.similarTicketsCountOnDownvote =
			this.similarTicketsCount;
	}

	@action
	beforeSaveChildTicketCb() {
		if (!this.childTicketsList.length) this.isTicketAddDeleteToList = true;
	}

	@action
	saveChildTicketErrorCb() {
		this.isTicketAddDeleteToList = false;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	async resetChildAddModal() {
		if (this.isParentTicketFlow) {
			this.showAddParentModal = false;
		} else {
			this.showAddChildModal = false;
		}
		this.showIncidentForm = this.shouldShowIncidentFormAsDefault;
		this.newChild = true;
			/** temp fix for parent property form impact, more information and doc in ticket
			*** on close of modal, reset the moduleFields to parent module fields
			*** This is necessary because the change of type in child ticket form was changing the type of parent model. */
		if(this.currentAccount.isMultiWorkspaceMode) {
			await this.ticketModel?.moduleFields.fetchModuleFields.perform(this.moduleConfig.module, null, this.ticketModel.workspaceId);
		}
		this.srWorkspaceFilter = {};
	}

	@action
	onChildTicketModalClose(modelSchema, modal) {
		if (modelSchema) this.newFormSchema = modelSchema;
		this.resetChildAddModal();
		this.childTicketAddToggle = false;
		modal?.actions?.closeModal();
	}

	@action
	async closeModal() {
		this.newFormSchema?.rollbackAttributes();
		this.associatedChildTickets.clear();
		await this.closeModelAndResetProperty.perform();
	}

	@action
  applyBrStates() {
		let updatedState = this.ticketModel.brFieldStates?.add_child_ticket || {};

		this.brAddChildTicket.hidden = updatedState.hidden;
		this.brAddChildTicket.editable = updatedState.editable;
  }

	@action
	async associateChildTickets(needTransform = true) {
		const successCb = (res) => {
			if (res?.success === true) {
				const flashMessageKey = this.isParentTicketFlow ? 'fs.tickets.similar_tickets.parent_ticket_added' : 'fs.tickets.child_tickets.child_tickets_associated';
				this.flashMessages.success(this.intl.t(flashMessageKey));
			} else if(res?.success === 'partial') {
				const selectedTicketsList = Array.from(this.associatedChildTickets.values());
				this.handlePartialSuccess(res.errors, res.failed_count, selectedTicketsList, true);
				res.errors.forEach(errorInfo => {
					// Remove the failed tickets from the list so that it doesn't get added to the child list
					errorInfo.ids.forEach(ticketId => this.associatedChildTickets.delete(ticketId))
				});
			}
			this.updateTicketCountAndList(this.associatedChildTickets, needTransform);
		};
		await this.submitAssociatedChildTickets(this.associatedChildTickets, successCb, false, this.isParentTicketFlow);
		this.associatedChildTickets.clear();
		await this.closeModelAndResetProperty.perform();
	}

	@action
	openFailedTicketsSlider(failedTicketsListData) {
		this.failedTicketsListData = failedTicketsListData;
		this.showFailedTicketsSlider = true;
	}

	@action
	handlePartialSuccess(failedTicketsErrors, failedCount, selectedTicketsList, needTransform = false) {
		let errorMessages = [];
		this.failedTicketsListData = {};
		selectedTicketsList = this.transformRelatedTicketsData(selectedTicketsList, needTransform);
		if (failedCount > 1) {
			let partialErrorMessage = this.intl.t('fs.tickets.similar_tickets.ticket_count', { count: failedCount });
			errorMessages = [
				{ text: `${this.intl.t('fs.tickets.similar_tickets.partial_failed_message')} - ` },
				{
					link: {
						text: partialErrorMessage,
						action: () => { this.showFailedTicketsSlider = true },
						class: "similar-tickets-failed-count"
					}
				}
			];
			failedTicketsErrors.forEach(errorInfo => {
				const errorHeading = this.intl.t(`fs.bulk_actions.error_heading.${errorInfo.code}`, {count: errorInfo.ids.length});
				const ticketsList = selectedTicketsList.filter((ticket) => errorInfo.ids.includes(+ticket.id));
				this.failedTicketsListData[errorHeading] = ticketsList;
			})
		} else {
			let failedTicket = selectedTicketsList.find(ticket => +ticket.id === failedTicketsErrors[0].ids[0]);
			const errorHeading = this.intl.t(`fs.bulk_actions.error_heading.${failedTicketsErrors[0].code}`, {count: failedTicketsErrors[0].ids.length});
			errorMessages = [
				{ text: `${this.intl.t('fs.tickets.similar_tickets.partial_failed_message')} - ` },
				{
					link: {
						text: `#${failedTicket.humanDisplayId} - `,
						params: failedTicket,
						action: this.openTicketDetailsPage
					}
				},
				{
					text: errorHeading,
					class: 'similar-tickets-failed-modal-text'
				}
			];
		}
		this.flashMessages.danger(null, { messages: errorMessages, sticky: true, class: `flash-failed-tickets-list` });
	}

	async updateTicketCountAndList(ticketList, needTransform) {
		this.updateTabCount(ticketList.size);
		this.updateChildTicketCount(ticketList.size);
		let newlyAssociated = Array.from(ticketList.values());

		newlyAssociated = this.transformRelatedTicketsData(newlyAssociated, needTransform);
		await this.emberInfinityCustomStore.unshiftRecords(CT_CUSTOM_MODEL, newlyAssociated);
		await this.infinity.unshiftObjects(this.childTicketsList, newlyAssociated);
	}

	async submitAssociatedChildTickets(ticketList, successCb, errorCb = false, isParentFlow = false) {
		if(ticketList.size < 1) {
			return;
		}
		this.childTicket = !isParentFlow;
		if (!this.childTicketsList.length) this.isTicketAddDeleteToList = true;
		try {
			let response;
			if (isParentFlow) {
				// For parent tickets, call associate-parent-ticket on current ticket with parent ticket ID
				// Only one ticket can be selected in parent flow (radio button)
				const parentTicketId = Array.from(ticketList.keys())[0];
				response = await this.ticketModel.associateParentTicket({ticket_id: parentTicketId});
				// Update hierarchy: current ticket becomes a child
				if(this.ticketModel.hierarchy !== CHILD_TICKET.hierarchy) {
					this.store.pushPayload({
						tickets: {
							id: this.ticketModel.id,
							hierarchy: CHILD_TICKET.hierarchy
						}
					});
				}
				// Update hierarchy for associated parent ticket(s) in the store
				ticketList.forEach((_ticket, ticketId) => {
					const parentTicket = this.store.peekRecord('ticket', ticketId);
					if (parentTicket?.hierarchy !== PARENT_TICKET.hierarchy) {
						this.store.pushPayload({
							tickets: {
								id: ticketId,
								hierarchy: PARENT_TICKET.hierarchy
							}
						});
					}
				});
			} else {
				// For child tickets, call associate-child-tickets on current ticket with child ticket IDs
				response = await this.ticketModel.associateChildTickets({ticket_ids: Array.from(ticketList.keys())});
				// Update hierarchy: current ticket becomes a parent
				if(this.ticketModel.hierarchy !== PARENT_TICKET.hierarchy) {
					this.store.pushPayload({
						tickets: {
							id: this.ticketModel.id,
							hierarchy: PARENT_TICKET.hierarchy
						}
					});
				}
				this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page]["childTicketAssociated"] });
			}
			successCb(response);
		}
		catch(err) {
			const errorObj = err?.errors && err.errors[0];
			this.isTicketAddDeleteToList = false;
			if (errorObj?.detail?.field === 'business_rules') { // to display BR system errors
				this.flashMessages.danger(errorObj?.detail.message, { timeout: 10000 });
			} else if (errorObj?.status == HTTP_STATUS_CODES.InternalServerError) {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			} else if (['parent_ticket', 'assoc_ticket'].includes(errorObj?.detail?.field)) {
				let errorMessage = this.intl.t('fs.errors.not_allowed_to_perform_action');
				
				if (errorObj.detail?.code) {
					const translationKey = `fs.bulk_actions.error_heading.${errorObj.detail.code}`;
					if (this.intl.exists(translationKey)) {
					  errorMessage = this.intl.t(translationKey);
					}
				}
				this.flashMessages.danger(errorMessage);
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.not_allowed_to_perform_action'));
			}
			errorCb && errorCb();
		}
	}

	@action
	toggleChildModal(value){
		this.showAddChildModal = value;
		this.isParentTicketFlow = false;
	}

	@action
	toggleParentModal(value){
		this.showAddParentModal = value;
		this.isParentTicketFlow = value;
	}


	@action
	onChildSRCreate(childSR) {
		let ticket = childSR.toJSON({includeId: true});
		this.addChildTicketToList(ticket, false, this.isParentTicketFlow);
		this.closeAddChildSrModal();
	}


	@action
	openChildIncidentForm() {
		this.showIncidentForm = true;
	}

	@action
	openChildRequestForm() {
		this.showIncidentForm = false;
	}

	@action
	closeAddChildSrModal(modal) {
		if (this.isParentTicketFlow) {
			this.showAddParentModal = false;
		} else {
			this.showAddChildModal = false;
		}
		modal?.actions?.closeModal();
	}

	@action
	async loadMoreChildTickets(childTicket, archived = false, perPage = CT_PERPAGE){
		let type = archived ? FILTERS_OPTION.ARCHIVED : FILTERS_OPTION.DEFAULT;
		let list = archived ? this.childTicketsArchivedList : this.childTicketsList;
		let model = archived ? CT_CUSTOM_MODEL_ARCHIVED : CT_CUSTOM_MODEL;
		let end = archived ? this.endOfArchivedChildTickets : this.endOfChildTickets;

		let childTicketModalIsOpen = this.showAddChildModal;

		// this.childTicketAddToggle will make sure child tickets are not loaded when modal is open
		if ( end == true || childTicketModalIsOpen ) return;
		let response = "";
		try {
			response =  await this.ticketModel.childTickets({
				page: 1, // using offset to get next page tickets
				per_page: perPage,
				offset: list.length ?? 0,
				type
			});
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		let associatedChildTickets = this.transformRelatedTicketsData(response.child_tickets);
		if (associatedChildTickets.length == 0){
			if (archived) {
				this.endOfArchivedChildTickets = true;
			} else {
				this.endOfChildTickets = true;
			}
			return;
		}
		this.infinity.infinityLoad(childTicket);
		if (archived) {
			this.currentArchivedChildPage = this.currentArchivedChildPage + 1;
		} else {
			this.currentChildPage = this.currentChildPage + 1;
		}
		await this.emberInfinityCustomStore.pushRecords(model, associatedChildTickets);
		let cTicketsArray = await this.emberInfinityCustomStore.queryAll(model);
		await this.infinity.replace(list, cTicketsArray);
	}

	@action
	async showMore() {
		await this.loadMoreChildTickets(this.childTicketsList);
	}

	@action
	async showMoreArchived() {
		await this.loadMoreChildTickets(this.childTicketsArchivedList, true);
	}

	@action
	async onClickTicketDelete(childTicket){
		let options = {
			method: 'DELETE',
		};
		let isPublicUrl = false;
		let endPoint = 'remove_child'
		if (!this.childTicket) {
			endPoint = 'remove_parent'
		}
		const url = `tickets/${this.ticketModel.id}/${endPoint}?ticket_id=${childTicket.id}`;
		try {
			await this.fetch.request(url, options, isPublicUrl);
			document.querySelector(`.ct-${childTicket.id}`).classList.add('transform-delete');
			if (this.childTicketsList.length === 1) this.isTicketAddDeleteToList = true;
			await timeout(DEBOUNCE_DELAY);
			await this.removeChildTicketFromList.perform(childTicket.id);
			this.updateTabCount(-1);
			this.updateChildTicketCount(-1);
			let showUndo = {
				link:{
					text: this.intl.t('fs.common.modules.tasks.undo'),
					action: this.undoDelete.bind(this, childTicket)
				},
				timeout: RESTORE_TIMEOUT,
				class: `flash-undo-action-${childTicket?.humanDisplayId}`
			}
			let message = this.intl.t('fs.tickets.child_tickets.child_ticket_deleted');
			if (!this.childTicket){
				showUndo = {}
				message = this.intl.t('fs.tickets.child_tickets.parent_ticket_deleted');
				this.childTicket = true;
			} else { // if childTicket exist then showing undo button, so adding undo shortcut
				this.ticketsService.updateRestoreCallback(() => {
					this.undoDelete.call(this, childTicket)
					return childTicket.humanDisplayId;
			})
			}
			this.flashMessages.success(message, showUndo);
			//	Load one more child ticket from the "view more" if the child tickets in view becomes less than CT_PERPAGE size
			if (this.hasChildTicketsRemaining && (this.childTicketsList.length < CT_PERPAGE)) {
				await this.loadMoreChildTickets(this.childTicketsList, false, 1);
			}
		} catch(err) {
			this.isTicketAddDeleteToList = false
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	get canDelete(){
		if(this.ticketModel.hierarchy == 1 && this.isNotIncident){
			return false;
		}
		return this.ticketModel.isIncident ? true : this.ticketModel.isActiveSR;
	}

	get isNotIncident() {
		return this.ticketModel.currentType !== INCIDENT;
	}

	@action
	async undoDelete(childTicket){
		this.associatedChildTickets.set(childTicket.id, childTicket);
		this.associateChildTickets(false);
	}

	@(task(function* () {
		try {
			const response = yield this.similarTickets.getSimilarTicketSuggestions(this.ticketModel, true);
			if (response) {
				this.similarTicketSuggestions = response;
				this.similarTicketsCount = this.similarTicketSuggestions.resolved.length + this.similarTicketSuggestions.unresolved.length;
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchSimilarTicketSuggestions;

	/**
	 * Return the number of tabs to render and the associated config data
	 */
	get tabs() {
		const predecessorTicket = this.successorPredecessorTicketsResponse?.predecessor_ticket;
		const successorTickets = this.successorPredecessorTicketsResponse?.successor_tickets;
		const archivedSuccessorTickets = this.archivedSuccessorTicketsResponse?.successor_tickets;
		let tabs = [];
		(this.childTicketsList.length) && tabs.push({
			name: this.ticketModel.hierarchy === CHILD_TICKET.hierarchy ? 'parent_ticket' : 'child_ticket',
			count: this.ticketModel.hierarchy === CHILD_TICKET.hierarchy ? this.childTicketsList.length : this.childTicketsCount,
			config: {
				ticketsList: this.childTicketsList,
				canDeleteTicket: this.canDelete,
				onClickTicketDelete: this.onClickTicketDelete,
				totalTicketsCount: this.childTicketsCount,
				loadMoreTickets: this.showMore
			}
		});
		(this.childTicketsArchivedList.length) && tabs.push({
			name: this.ticketModel.hierarchy === CHILD_TICKET.hierarchy ? 'parent_ticket_archived' : 'child_ticket_archived',
			count: this.ticketModel.hierarchy === CHILD_TICKET.hierarchy ? this.childTicketsArchivedList.length : this.archivedChildTicketsCount,
			config: {
				ticketsList: this.childTicketsArchivedList,
				canDeleteTicket: false,
				totalTicketsCount: this.archivedChildTicketsCount,
				loadMoreTickets: this.showMoreArchived
			}
		});
		if ((this.isEOBTicket || this.isEOFTicket) && this.ticketModel.hierarchy === CHILD_TICKET.hierarchy) {
			if (predecessorTicket) {
				tabs.push({
					name: predecessorTicket.archived ? 'predecessor_tickets_archived' : 'predecessor_tickets',
					count: 1,
					config: {
						transformRelatedTicketsData: this.transformRelatedTicketsData,
						ticketsList: [predecessorTicket]
					}
				});
			}
			if (successorTickets?.length) {
				tabs.push({
					name: 'successor_tickets',
					count: this.currentTab.successor_tickets_count,
					config: {
						transformRelatedTicketsData: this.transformRelatedTicketsData,
						ticketsList: successorTickets
					}
				});
			}
			if (archivedSuccessorTickets?.length) {
				tabs.push({
					name: 'successor_tickets_archived',
					count: this.currentTab.archived_successor_tickets_count,
					config: {
						transformRelatedTicketsData: this.transformRelatedTicketsData,
						ticketsList: archivedSuccessorTickets
					}
				});
			}
		}
		return tabs;
	}

	@action
	async associateSimilarTickets(ticketsList, isParentFlow = false) {
		return new Promise((resolve) => {
			const associatedsimilarTickets = new Map();
			A(ticketsList).forEach(ticket => associatedsimilarTickets.set(+ticket.id, ticket));

			const successCb = async (res) => {
				if (res?.success === 'partial') {
					res.errors.forEach(errorInfo => {
						// Remove the failed tickets from the list so that it doesn't get added to the child list
						errorInfo.ids.forEach(ticketId => associatedsimilarTickets.delete(ticketId))
					})
				}
				associatedsimilarTickets.size && this.updateTicketCountAndList(associatedsimilarTickets, false)
				resolve(res);
			}

			// Pass isParentFlow flag to use appropriate API (associateParentTicket or associateChildTickets)
			this.submitAssociatedChildTickets(associatedsimilarTickets, successCb, false, isParentFlow);
		})
	}

	openTicketDetailsPage(ticket) {
		openUrl(`/a/tickets`, ticket.id, true);
	}

	get canShowFreddySuggestions() {
		return this.currentAccount.hasFeature('predictive_intelligence') &&
			!this.ticketModel.isSharedWithoutModuleAccess &&
			!this.ticketModel.deleted &&
			!this.ticketModel.spam &&
			!this.ticketModel.archived &&
			!(this.isITWorkspace && this.currentUser.isBusinessAgent) &&
			this.currentAccount.isSimilarIncidentSuggesterEnabled &&
			(this.currentAccount.skipFreddyAddonCheck || ((this.currentAccount.isFreddyCopilotEnabled || this.currentAccount.hasFreddyMigrationEnterpriseAddon) && this.currentUser.hasScopedAbilities(['similar_incident_suggester'], this.ticketModel)))
	}

	get isITWorkspace() {
		return isITWorkspaceType(this.workspaces.getWorkspaceObjectById(this.ticketModel.workspaceId));
	}

	@action
	openLinkedAssociations(ticket, tab) {
		let ticketModel = this.store.peekRecord('ticket', ticket.displayId);
		this.linkedTicketModel = ticketModel;
		this.linkedTicketAssociations = {
			relatedTicketsCount: ticket.relatedTicketsCount,
			problemsCount: ticket.problemsCount
		};
		this.linkedTicketDefaultTab = tab;
		this.showLinkedAssociations = true;
	}

	@action
	closeLinkedAssociations() {
		this.showLinkedAssociations = false;
	}

	/** Reset downvoted count on moving away from current tickets page, say to new tickets page */
	willDestroy() {
		super.willDestroy(...arguments);
		this.freddyFeedback.similarTicketsCountOnDownvote = null;
		this.freddyFeedback.downvotedTicketList = [];
	}
}
