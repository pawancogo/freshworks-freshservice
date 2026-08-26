import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { reads } from "macro-decorators";
import { task } from 'ember-concurrency';
import { inject as service } from "@ember/service";
import { openUrl } from 'freshservice/utils/common';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, set, computed } from '@ember/object';
import { A } from '@ember/array';

import { deepCloneNestedObject } from 'freshservice/utils/common';
import { CLOSURE_RULE_CONFIGS, MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import { MERGE_SEARCH_ENTITIES } from 'freshservice/constants/tickets/merge-tickets';
import { MODULE_CONFIG } from "freshservice/constants/tickets/module-config";
import { MarketplaceConstants } from "freshservice/constants/marketplace-util";
import { TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';
import BrActionState from 'freshservice/utils/br-action-state-util';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

import CloseComponent from "./close/component";
import DeleteComponent from "../../common/delete/component";
import SpamComponent from "../../common/spam/component";

const GROWTHPLAN = ['Starter', 'Growth', 'Blossom', 'Garden', 'BlossomFeb2018', 'GardenFeb2018', 'BusinessTeamPro']; //ToDo: @narendran : To be handled when essentials signup.
const ASSOCIATION_ACCESSIBLE_PLANS = ['Enterprise', 'Pro', 'BusinessTeamPro'];

const KEYBOARD_USER_CLASS = 'keyboard-user';
export default class ModuleTicketsDetailsQuickActionsComponent extends Component {
	moduleConfig = MODULE_CONFIG;

	module = this.moduleConfig.module;
	modulePlural = this.moduleConfig.modulePlural;

	@tracked mergeEntitiesModal = false;
	@tracked executeScenarioModal = false;
	@tracked moveTicketModal = false;
	@tracked bRmoveEntityWsStates = new BrActionState();
	@tracked isPickupAllowed = false;
	selectedMoveEntity = [this.model];

	@service store;
	@service intl;
	@service fetch;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service marketplaceAdapter;
	@service marketplaceAppsFilter;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service closureRuleConfigs;
	@service('tickets') ticketsService;
	@service propertyForm;
	@service('freddy.translations') freddyTranslations;
	@reads('ticketsService.findOldestSREntity') findOldestSREntity;

	@reads("currentUser.isRtl") isRtl;


	constructor() {
		super(...arguments);
		this.setChildReference();
		this.context = arguments;
		this.ticketDetailsShortcutsService.context = {
			// TODO: call opeCollaboration function
			openCollaboration: () => {},
			openScenarioModel: () => {
				if (!(this.model.spam || this.model.deleted) && this.canExecuteScenario) {
					this.toggleExecuteScenarioModal()
				}
			},
			closeScenarioModel: () => {
				if (!(this.model.spam || this.model.deleted) && this.canEditTicketProperties) {
					this.executeScenarioModal = false;
				}
			},
			isScenarioModelVisible: () => this.executeScenarioModal,
			silentTicketClose: () => this.markTicketClose({disableNotification: true}),
			markTicketClose: () => this.markTicketClose({disableNotification: false}),
			deleteTicket: () => this.deleteTicket(),
			pickupEntity: () => this.isPickupAllowed ? this.pickupEntity.perform() : null,
			spamTicket: () => this.markTicketSpam()
		};
		this.applyBrStates();
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get canMoveWorkspace(){
		return !this.model.isSharedWithoutModuleAccess && !this.args.restrictBusinessAgentAccess && this.currentAccount.isMultiWorkspaceMode && !this.model.isMajorIncident && !this.bRmoveEntityWsStates.hidden;
	}

	get isMoveDisabled() {
		return !this.currentUser.hasScopedAbilities(["move_tickets"], this.model) || this.bRmoveEntityWsStates.editable === false;
	}

	get deleteShowHide(){
		return !this.model.isSharedWithoutModuleAccess && ! this.marketplaceAdapter.interfaceFormProperties.ticket[
			'ticketDelete-hidden'
		];
	}

	get model() {
		return this.args.model;
	}

	get showSpamConfirmation() {
		return this.model.isParentSrTicket;
	}

	get restrictActions() {
		return this.args.invalidEntity || this.model.archived;
	}

	get isParentSpam() {
		return this.args.parentModel?.spam;
	}

	/**
	 * Used to show only Delete Forever button. If this is false, we will show both
	 * Delete and Restore buttons.
	 *
	 * Show only Delete Forever button if:
	 * 1. If the parent ticket is Deleted OR
	 * 2. The current ticket is a Major Incident and Deleted and the account doesn't have Major Incident feature.
	 */
	get canDeleteForever(){
		return this.args.parentModel?.deleted ||
			(this.model.deleted &&
			this.model.currentType === MAJOR_INCIDENT &&
			!this.currentAccount.hasFeature('major_incident'));
	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('args.isFormFieldsLoading')
	get closeActionRuleEnabled() {
		return this.closureRuleConfigs.isClosureRuleEnabled(
			'ticket', this.args.ticketType,
			CLOSURE_RULE_CONFIGS.closed.status,
			CLOSURE_RULE_CONFIGS.closed.options
		);
	}

	// If growth plan, enable the association dropdown only for purchase order. It should not enbale for INC.
	get isGrowthPlanSR() {
		return (this.args.ticketType === 'service_request') && this.isGrowthPlan;
	}

	get canDeleteTicket() {
		return !this.model.archived && this.hasDeleteTicketPropertiesScope;
	}

	get hasDeleteTicketPropertiesScope() {
		return this.currentUser.hasScopedAbilities(["delete_ticket"], this.model);
	}

	get canEditTicketProperties() {
		return !this.model.archived && this.hasEditTicketPropertiesScope;
	}

	get hasEditTicketPropertiesScope() {
		return this.currentUser.hasScopedAbilities(["edit_ticket_properties"], this.model);
	}

	get canMergeOrSplitTicket() {
		return !this.model.archived && this.currentUser.hasScopedAbilities(["merge_or_split_ticket"], this.model);
	}

	// Sending as ember array of single ticket as it's the expected format in quick action components.
	get currentModel() {
		return A([this.model]);
	}

	get accessTimeSheets() {
		return !this.args.restrictBusinessAgentAccess && this.currentAccount.hasFeature("timesheets") && this.currentUser.hasScopedAbilities(["view_time_entries"], this.model);
	}

	get canTranslateTicket() {
		return this.currentAccount.isTranslationImprovedUXEnabled;
	}

	get showAlertNotificationToggler() {
		let status = parseInt(this.args.awsNotificationStatus);
		return status === 0 || status === 1;
	}

	get showEditTicketBtn() {
		return this.canEditTicketProperties && !this.marketplaceAdapter.interfaceFormProperties.ticket["editTicket-hidden"];
	}

	get showCloseTicketBtn() {
		return !this.args.closedEntity
			&& this.canEditTicketProperties
			&& !this.marketplaceAdapter.interfaceFormProperties.ticket["ticketClose-hidden"]
			// after BR execution from the propertyForm, if the 'Status' field doesn't have the 'Closed' option
			// then we can hide this close button as well
			&& (
				!this.propertyForm.brExcludedStatusFieldChoices.some(choice => choice.id === TICKET_STATUS_KEY_BY_VALUE.CLOSED)
			);
	}

	get mkpTopNavAppsInfoResolved() {
		return this.marketplaceAppsFilter.getTicketTopNavAppsInfo(
			this.marketplaceAdapter.ticketTopNavAppList,
			this.model.workspaceId
		);
	}

	get showMkpAppsInTopNav() {
		return this.mkpTopNavAppsInfoResolved.show;
	}

	get canShowMoreBtn() {
		const conditions = [
				this.canDeleteTicket,
				this.canEditTicketProperties,
				this.accessTimeSheets,
				this.canMergeOrSplitTicket,
				this.canMoveWorkspace,
				this.canTranslateTicket
		];
		return conditions.some(Boolean);
	}

	get isGrowthPlan() {
		let currentPlan = this.currentAccount.subscription.subscription_plan;
		return GROWTHPLAN.includes(currentPlan);
	}

	get isProPlan() {
		return ASSOCIATION_ACCESSIBLE_PLANS.includes(this.currentAccount.subscription.subscription_plan);
	}

	get isMajorIncidentEnabled() {
		return !this.model.isSharedWithoutModuleAccess && this.currentAccount.hasFeature('major_incident');
	}

	get canShowWatchers() {
		return !this.model.isSharedWithoutModuleAccess;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.model);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get canExecuteScenario() {
		return this.canEditTicketProperties;
	}

	@action
	onTranslateQuickAction() {
		this.freddyTranslations.triggerTranslationFromQuickAction();
	}

	@action
	setChildReference() {
		if (this.args?.setReferenceToParent) {
			this.args?.setReferenceToParent(this);
		}
	}

	@action
	onUpdateSuccessCallback(options) {
		if (options?.restoreAction) {
			this.ticketsService.restoreRecentTicket = () => {
				const ids = options.restoreAction();
				this.ticketsService.restoreRecentTicket = null;
				return ids;
			}
		}
		// Transition to Tickets List view.
		return this.router.transitionTo('tickets.view');
	}

	@action
	mergeSuccessCallback(primaryEntityId) {
		if(primaryEntityId !== this.model.displayId) {
			this.args.reRouteModel(primaryEntityId);
		} else {
			this.args.refreshModel();
		}
	}

	@action
	applyBrStates() {
		let updatedState = this.args.model.brFieldStates?.move_entity_ws || {};
		this.bRmoveEntityWsStates.hidden = updatedState.hidden;
		this.bRmoveEntityWsStates.editable = updatedState.editable;
	}

	@action
	navigateTicket(navigateToId, navigateType) {
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page][navigateType] });
		this.args.reRouteModel(navigateToId);
	}

	@action
	updateModal(...params) { // [attr, value]
		set(this, params[0], params[1]);
	}

	@action
	getSearchEntities() {
		let mergeSearchEntities = deepCloneNestedObject(MERGE_SEARCH_ENTITIES);
		// For keyboard/voice over user, default search is not applied due to A11 issues.
		if(!document.getElementsByTagName('body')[0]?.classList?.contains(KEYBOARD_USER_CLASS)) {
			mergeSearchEntities[0].searchTerm = this.model.requester.name;
		}
		return mergeSearchEntities;
	}

	@(task(function* (dropdownElement) {
		yield openUrl(`/a/tickets/${this.model.id}/print`, '', true);
		dropdownElement?.actions.close();
	}).drop()) printTicket;

	@action
	toggleExecuteScenarioModal() {
		this.executeScenarioModal = !this.executeScenarioModal;
	}

	@action
	toggleMergeEntitiesModal() {
		this.mergeEntitiesModal = !this.mergeEntitiesModal;
	}

	@action
	toggleMoveTicketModalModal() {
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['moveWorkspaceClick'], data: {} });
		this.moveTicketModal = !this.moveTicketModal;
	}

	@action
	moveWorkspaceSuccessCallback() {
		this.args.refreshModel();
	}

	@action
	addTimeEntryCallback() {
		const triggerModalId = "[data-test-id='add-time-btn']"
		// using the callback from keyboard shortcuts to add time
		this.ticketDetailsShortcutsService.quickActionAddTimeCB(triggerModalId);
	}

	@action
	execScenarioCompletionCB() {
		this.toggleExecuteScenarioModal();
		this.args.refreshModel();
	}

	@(task(function* () {
		let payload = { responder_id: this.currentUser.userId };
		yield this.fetch
			.request(`tickets/${this.model.id}`, { method: 'PUT', body: payload })
			.then(() => {
				this.flashMessages.success(this.intl.t('fs.tickets.details.quick_actions.agent_assignment_success'));
				this.args.refreshModel();
			})
			.catch((errorResponse) => {
				let error = errorResponse?.errors?.[0];
				let errorMsg = '';
				if(error?.code === 'violated_business_rules') {
					errorMsg = this.intl.t('fs.bulk_actions.error_heading.violated_business_rules');
				} else if (error?.code === 'invalid_value' && error?.field === 'agent_group_id') {
					errorMsg = this.intl.t('fs.bulk_actions.error_heading.violated_agent_groups_items');
				} else {
					errorMsg = this.intl.t('fs.errors.something_went_wrong');
				}
				this.flashMessages.danger(errorMsg);
			});
	}).drop()) pickupEntity;

	markTicketClose(options) {
		if (!this.args.closedEntity && this.canEditTicketProperties && !(this.model.spam || this.model.deleted)) {
			const service = new CloseComponent(...this.context);

			service.withArgument({
				canClose: true,
				model: this.model,
				isFormFieldsLoading: this.args.isFormFieldsLoading,
				closureRuleNavigation: this.args.closureRuleNavigation,
				module: this.module,
				modulePlural: this.modulePlural,
				setReferenceToParent: () => this.args.setChildReference("close", service),
				showCloseConfirmation: this.model.isParentTicket && !this.closeActionRuleEnabled,
				toggleShowActionConfirmation: this.args.toggleShowActionConfirmation,
				onCloseActionSuccessCallback: this.onUpdateSuccessCallback,
			})
			service.closeAction.perform(options);
		}
	}

	deleteTicket() {
		if (this.hasDeleteTicketPropertiesScope && !(this.model.spam || this.model.deleted)) {
			const service = new DeleteComponent(...this.context);

			service.withArgument({
				canDelete: this.canDeleteTicket,
				selectedRows: this.currentModel,
				archived: this.model.archived,
				containerElement: "bulk-more-content",
				module: this.module,
				modulePlural: this.modulePlural,
				deleteToasterKey: this.model.archived ? "fs.tickets.details.quick_actions.delete_ticket_success_message" : "fs.tickets.delete_success_message_show",
				onBulkActionSuccessCallback: this.onUpdateSuccessCallback,
				setReferenceToParent: () => this.args.setChildReference("delete", service),
				dropdownElement: {},
				toggleShowActionConfirmation: this.args.toggleShowActionConfirmation,
			})
			service.deleteAction.perform();
		}
	}

	markTicketSpam() {
		if (this.canEditTicketProperties && !(this.model.spam || this.model.deleted)) {
			const service = new SpamComponent(...this.context);

			service.withArgument({
				canSpam: true,
				selectedRows: this.currentModel,
				containerElement: "bulk-more-content",
				module: this.module,
				modulePlural: this.modulePlural,
				onBulkActionSuccessCallback: this.onUpdateSuccessCallback,
				setReferenceToParent: () => this.args.setChildReference("spam", service),
				dropdownElement: {},
				showSpamConfirmation: this.model.isParentSrTicket,
				toggleShowActionConfirmation: this.args.toggleShowActionConfirmation
			})
			service.spamAction.perform();
		}
	}

	setAgentFieldState() {
		let agentFieldApplicable = false;

		if (this.model.brExecutor) {
			// This is the case when BR is configured and the agent field is present
			const agentField = this.model.brExecutor?.formFields?.findBy(
				'name',
				'responder_id',
			);
			agentFieldApplicable = !agentField?.hidden && agentField?.editable;
		} else {
			// This is the case when BR is not configured
			agentFieldApplicable = this.model.isBRExecuted;
		}

		this.isPickupAllowed =
			agentFieldApplicable &&
			this.currentUser.hasAbility(
				'edit_ticket_properties',
				this.model.workspaceId,
			) &&
			this.model.responderId !== this.currentUser.userId;
	}

	getAdjacentItems(resp) {
		return {
		  nextItem: resp.next_ticket,
		  previousItem: resp.previous_ticket
		};
	  }
}
