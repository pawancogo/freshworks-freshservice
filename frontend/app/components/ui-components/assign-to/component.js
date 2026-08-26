import Component from '@glimmer/component';

import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { reads } from 'macro-decorators';
import { task, timeout } from 'ember-concurrency';
import { run } from '@ember/runloop';
import { A } from '@ember/array';
import { underscore } from '@ember/string';
import { assert } from '@ember/debug';

import { isEmpty, isPresent } from '@ember/utils';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import AllyUtils from 'freshservice/utils/ally-utils';
import { addIndexToCell, removeIndexToCell } from 'freshservice/utils/table-utils/add-remove-index-to-cells';
import { ARRAY_UTILS, navigateToModuleDetails, appendAddnKeyBasedOnFlag } from 'freshservice/utils/common';
import { filterAgentsByWorkspaceFuntion } from 'freshservice/utils/workspace';
import { handleLifecycleRulesError } from 'freshservice/utils/form-field-utils/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { TCPR_MODULES } from 'freshservice/constants/workload-admin-settings';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { filterPrivilegedAgentsFromGroups } from 'freshservice/utils/modules/ticket/common';

const DROPDOWN_WIDTH = 250;
const DROPDOWN_HEIGHT = 460;
const SIDEBAR_WIDTH	= 350;
const DEBOUNCE_TIMEOUT = 350;
const DROPDOWN_OFFSET = 250;
const POLICY_DROPDOWN_OFFSET = 280;
// TODO:
// class SelectedGroupAgent {
// 	@tracked group = { id: null, name: null };
// 	@tracked agent = { id: null, name: null };
// }

/*
	@canEdit = user have an ability to edit
	@container = specify container name to stop horizontal scrolling
	@agentOnlyAssignment = Can be passed to hide group tab and show agent tab alone
	@bulkAssignFailureFlashHandler = Callback to handle failures in the parent component
	@customAgentRecord = Can we used when current user need to be passed from parent component, for Project Management Current User Id should FR USER ID
*/
const PCRModules = ['problem']; //TODO: add change, release module to implement same
export default class AssignToComponent extends Component {
	inputRow = null;
	ellipsisWidth = 25;
	emptyObject = { id: null, name: null };
	setDefaultVerticalPosition = false;
	setDefaultNestedPosition = false;
	defaultVerticalPosition = 'below';// UP OR DOWN
	modulePlural = this.args.modulePlural || pluralize(this.module) || 'tickets'; // TODO: remove default to ticket
	includeBusinessAgents = this.args.options?.config?.includeBusinessAgentsForAssign ?? false;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includeAllGroups = false;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includeWorkspaceSpecificGroupAgents = false;

	@service intl;
	@service store;
	@service fetch;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service('agents-groups') agentsGroupsService;
	@service router;

	@reads('currentUser.isRtl') isRtl;
	@reads('args.showUpdateMultipleUrl') showUpdateMultipleUrl;
	@reads('args.horizontalPosition', 'left') assignToHorizontalPosition;
	@reads('args.options.module', 'ticket') module;
	@reads('args.actionsHandledInBG') actionsHandledInBG;
	@reads('args.workspaceIds') workspaceIds;

	containerElement = document.querySelector(this.args.container);
	menuSelector = '[role="menuitem"], .tabs__item__nav.active, .agent-group-search-input';
	menuNestedSelector = '[role="option"], .nested-agent-search';

	@tracked fetchedData = {
		groups: [], agents: []
	};
	@tracked groupList = [];
	@tracked agentList = [];
	@tracked nestedGroupAgent = {};
	@tracked selectedGroupAgent = {
		@tracked group: this.emptyObject,
		@tracked agent: this.emptyObject,
	};

	// TODO:
	// @tracked selectedGroupAgent = new SelectedGroupAgent();

	@tracked searchName = '';
	@tracked agentSearchName = '';
	@tracked previousGroupElement = null;
	@tracked initDropdown = false;
	@tracked defaultNestedPosition = this.isRtl? 'left': 'right';// LEFT OR RIGHT
	@tracked groupMarker = true;
	@tracked agentAvatarUrl = null;
	@tracked avatarUrlLoading = true;

	popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setTooltipPosition(data);
				}
			}
		}
	};

	constructor() {
		super(...arguments);

		this.assertParams();
		if(this.args.displayAvatars){
			this.getAvatarOfAgent();
		}

		this.assignChildRef();

		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
	}

	get showNoAgentSuggestedTooltip() {
		return this.args.options?.config?.showNoAgentAssignInfo && this.args.row?.routeIqAgentSuggestionNotApplied && this.selectedValue.agent === this.intl.t('fs.common.none');
	}

	get modules() {
		return this.intl.t(`fs.modules.${this.modulePlural}`);
	}

	get buttonLabel() {
		return this.args.buttonLabel ?? this.intl.t('fs.common.assign_to');
	}

	get isAgentsGroupsFetchPending() {
		return this.agentsGroupsService.isRunning;
	}

	get avatarSvg(){
		let avatarSvg = 'add-user';
		if(this.args.row?.groupId) {
			avatarSvg = 'group';
		}
		return avatarSvg;
	}

	get groupId(){
		if (this.args.defaultGroupId) {
			return this.args.defaultGroupId;
		}
		let groupKey = this.args.groupKey ? this.args.groupKey : 'groupId';
		return this.args.row ? this.args.row.get(groupKey) : null;
	}

	get defaultAgentKey() {
		return this.isTicketModule ? 'responderId' : 'agentId';
	}

	get agentKey() {
		let customAgentKey = this.args.agentKey || this.args.options?.config?.agentKey;

		return customAgentKey || this.defaultAgentKey;
	}

	get responderId() {
		if (this.args.defaultResponderId) {
			return this.args.defaultResponderId;
		}
		return this.args.row ? this.args.row.get(this.agentKey) : null;
	}

	get defaultSelectedValue() {
		// Make default responder and/or default group preselected in bulk/multiple assign,
		// similar to how the current selection is displayed in inline assign.
		if (this.args.defaultResponderId || this.args.defaultGroupId) {
			// Need to trigger `this.selectedValue` here since `this.selectedGroupAgent` is set inside that getter.
			return this.selectedValue;
		}
		return null;
	}

	// Auto focus agents tab by default for - none case & agent only case
	// Skip setting agents tab active - for bulk action button flow,  group only & group+agent flows
	get canSetAgentsTabActive() {
		const dropdownMode = !this.args.assignToButton;
		const isAgentOnlySet = isEmpty(this.selectedGroupAgent.group.id) && isPresent(this.selectedGroupAgent.agent?.id);

		return dropdownMode && (this.selectedNone || isAgentOnlySet);
	}

	get canRenderTrigger() {
		const canEdit = this.args.options?.canEdit;

		if(isPresent(this.args.row)) {
			return canEdit && this.args.row.isEditable;
		}
		return canEdit;
	}

	get selectedValue() {
		let group = this.emptyObject;
		let agent = this.emptyObject;

		// default values
		let assignToValue = {
			group: this.intl.t('fs.common.none'),
			agent: this.intl.t('fs.common.none'),
			none: true
		};

		// override default value if group present
		if (this.groupId) {
			group = this.agentsGroupsService.groups.findBy('id', String(this.groupId));
			if(group) {
				assignToValue.group = group.name;
				assignToValue.none = false;
			}
		}

		// override default value if agent present
		if (this.responderId) {
			agent = this.agentsGroupsService.agents.findBy('id', String(this.responderId));
			if(agent) {
				assignToValue.agent = agent.displayName;
				assignToValue.none = false;
			}
			if (this.args.customSearchTask && this.agentList.length) {
				agent = this.agentList.findBy('id', this.responderId);
				assignToValue.agent = agent?.name;
				assignToValue.none = false;
			}
		}

		this.selectedGroupAgent = { group, agent };
		return assignToValue;
	}

	get selectedNone() {
		return !(
			this.selectedGroupAgent.group.id || this.selectedGroupAgent.agent?.id
		);
	}

	get selectedNestedNone() {
		if (this.nestedGroupAgent.group) {
			return (
				this.selectedGroupAgent.group.id === this.nestedGroupAgent.group.id &&
				this.selectedGroupAgent.agent.id === null
			);
		}
		return false;
	}

	get currentAgent() {
		return this.args.customAgentRecord || this.store.peekRecord('agent', this.currentUser.userId);
	}

	get selectedCurrentUser() {
		if (this.selectedGroupAgent.agent.id) {
			return this.currentUser.userId === parseInt(this.selectedGroupAgent.agent.id);
		}
		return false;
	}

	get updatedGroupLength() {
		return this.checkLength(this.groupList.length);
	}

	get updatedAgentLength() {
		return this.checkLength(this.agentList.length);
	}

	get dropdownTriggerTooltipText() {
		return this.selectedValue.none
			? this.intl.t('fs.common.none')
			: `${this.selectedValue.group} / ${this.selectedValue.agent}`;
	}

	checkLength(agentGroupLength) {
		return agentGroupLength > 99 ? '99+' : agentGroupLength;
	}

	get showSearchBox() {
		return this.nestedGroupAgent.agents? this.nestedGroupAgent.agents.length > 10 : false;
	}

	get nestedPosition() {
		if (this.isRtl) {
			return this.defaultNestedPosition === 'right' ? 'left' : 'right';
		}
		return this.defaultNestedPosition;
	}

	get privilegedWorkspaceIds() {
		const permission = `${this.isTicketModule ? 'manage_' : 'edit_'}${underscore(this.modulePlural)}`;
		if(this.args.skipPrivilegeCheck && this.includeWorkspaceSpecificGroupAgents) {
			return this.currentUser.workspaceIds;
		}
		return this.args.skipPrivilegeCheck 
			? this.store.peekAll('workspace').map(ws => +ws.id)
			: this.currentUser.userData.privileged_workspaces[permission];
	}

	get isTicketModule() {
		return this.module === 'ticket';
	}

	get agentTabAriaLabelText() {
		return this.isTicketModule
			? this.intl.t('fs.tickets.assign_to.aria-labels.agent_tab') //TODO: [FS-132789] this can be removed once translations for problem is done 'fs.tcpr_common.assign_to.aria-labels.agent_tab'
			: this.intl.t('fs.tcpr_common.assign_to.aria-labels.agent_tab');
	}

	get groupTabAriaLabelText() {
		return this.isTicketModule
			? this.intl.t('fs.tickets.assign_to.aria-labels.group_tab') //TODO: [FS-132789] this can be removed once translations for problem is done 'fs.tcpr_common.assign_to.aria-labels.group_tab'
			: this.intl.t('fs.tcpr_common.assign_to.aria-labels.group_tab');
	}

	getConditionalTranslatedString(stringForTickets, stringForTcpr) {
		//TODO: [FS-132789] this function usage can be removed once translations for tcpr is done
	   return this.isTicketModule ? stringForTickets : stringForTcpr;
	}

	@(task(function* () {
		let agents = this.fetchedData.agents;
		let groups = this.fetchedData.groups;
		// perform custom suggestions and render in the place of agent list
		if (this.args.customSearchTask) {
			agents = A(yield this.args.customSearchTask.perform(this.searchName));
		}
		else{
			if (this.searchName.trim().length > 1) {

				yield timeout(DEBOUNCE_TIMEOUT);
				agents = this.searchData('agents', this.searchName);
				groups = this.searchData('groups', this.searchName);


				if (groups.length === 0 && agents.length !== 0) {
					document.querySelector('.agent-tab.tabs__item__nav').click();
				} else if (agents.length === 0 && groups.length !== 0) {
					document.querySelector('.group-tab.tabs__item__nav').click();
				}

				let srMsg = this.intl.t(this.getConditionalTranslatedString('fs.tickets.assign_to.aria-labels.search_result', 'fs.tcpr_common.assign_to.aria-labels.search_result'),
					{ groupLength: groups.length, agentLength: agents.length });
				this.updateLiveRegion(srMsg);
			}

			this.groupList = A([
				// show logged in agent groups first then show other groups sorted by name
				...groups.filter(group => this.currentUser.groups.includes(+group.id)).sort((x, y) => x.name.localeCompare(y.name)),
				...groups.filter(group => !this.currentUser.groups.includes(+group.id))
			]);
		}
		this.agentList = (agents.length === 1 && agents[0] === null) ? [] : agents;

	}).restartable())
	loadGroupAgentList;

	// @chandra.mouli - please convert this task into action, since there is no more remote calls
	@(task(function* (group, agentNestedDropdown, event) {
		if (!agentNestedDropdown.isOpen) {
			agentNestedDropdown.actions.open();
		}
		// filtering members of group
		let groupAgents = yield this.store.peekRecord('group', group.id)?.agents?.filter(agent => !agent.deleted && agent.memberOf?.includes(parseInt(group.id)));

		let workspaceId = this.workspaceIdForFilteringGroups;

		if (this.currentAccount.isMultiWorkspaceMode
			&& (Array.isArray(workspaceId) && workspaceId[0] === GLOBAL_WORKSPACE_DISPLAY_ID) || workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID){ // all workspaces as filter and multiple rows are selected
			workspaceId = this.privilegedWorkspaceIds;
		}

		// includeWorkspaceSpecificGroupAgents is true only for MSP as we are showing agents based on workspace privileges even inside the group dropdown
		if(this.includeWorkspaceSpecificGroupAgents) {
			groupAgents = filterPrivilegedAgentsFromGroups(groupAgents, workspaceId);
		}

		const shouldExcludeBusinessAgents = BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.module);
		if (shouldExcludeBusinessAgents) {
			groupAgents = filterAgentsByWorkspaceFuntion(groupAgents, workspaceId, this.currentAccount, this.store, this.module);
		}

		this.nestedGroupAgent = {
			group,
			agents: A([
				// show logged in agent first then show other agents sorted by name
				...groupAgents.filter(agent => +agent.id === +this.currentUser.userId),
				...groupAgents.filter(agent => +agent.id !== +this.currentUser.userId).sort((x, y) => x.name.localeCompare(y.name))
			])
		};

		this.previousGroupElement = event?.target;
	}).drop())
	loadNestedData;

	get searchNestedAgent() {
	 return this.agentSearchName.trim().length > 0;
	}

	get updatedNestedAgents() {
		if (this.searchNestedAgent) {
			const searchTerm = this.agentSearchName.trim().toLowerCase();
			const includesCheck = (s) => s.displayName.toLowerCase().includes(searchTerm);

			return this.nestedGroupAgent.agents.filter(includesCheck);
		}
		if (this.args.defaultResponderId) {
			// Default Responder should be the first item
			const defaultAgent = this.nestedGroupAgent.agents?.findBy('id', this.args.defaultResponderId.toString());
			if (defaultAgent) {
				this.nestedGroupAgent.agents.removeObject(defaultAgent);
				this.nestedGroupAgent.agents.insertAt(0, defaultAgent);
			}
		}

		return this.nestedGroupAgent.agents;
	}

	get workspaceIdForFilteringGroups() {
		// when workspace field in filter is multi-select
		if(Array.isArray(this.workspaceIds) && this.workspaceIds.length) {
			return this.workspaceIds.map(id => +id);
		}

		// Fall back to single select workspace logic
		const defaultWorkspaceId = this.currentAccount.isMultiWorkspaceMode ? GLOBAL_WORKSPACE_DISPLAY_ID : PRIMARY_WORKSPACE_DISPLAY_ID;
		return +(this.args.row ? (this.args.row.workspaceId || defaultWorkspaceId) : (this.args.workspaceId || defaultWorkspaceId));
	}

	getEndpoint(isPickupAction) {
		if (this.modulePlural === 'tickets') {
			return isPickupAction ? 'tickets/pick_up' : 'tickets/assign_multiple'
		}
		return isPickupAction ?  `${this.modulePlural}/pick-up` : `${this.modulePlural}/assign-multiple`
	}

	@(task(function* (group, agent, dropdown, agentNestedDropdown, isPickupAction, isPickupFromShortCut) {
		if (agentNestedDropdown) {
			agentNestedDropdown.actions.close();
		}

		// externalAssignmentTask is mainly for bulk assignment cases where the BULK API does not match with the ember convention, for EX: Bulk assignment of Project task in workload management.
		if(this.args.externalAssignmentTask){
			this.args.externalAssignmentTask.perform(group, agent, dropdown, this.args.selectedRows);
			return;
		}

		// This variable will be true when only highlightedRow needs to be taken for `pick-up` shortcut action
		const isPickupFromShortCutAndNoRowsSelected = isPickupFromShortCut && !isPresent(this.args.selectedRows);

		// Bulk update case
		if (isPickupFromShortCutAndNoRowsSelected || (this.args.assignToButton && isPresent(this.args.selectedRows))) {
			let payload = {};

			if (isPickupFromShortCutAndNoRowsSelected) {
				const entityId = this.args.highlightedRow?.displayId ?? Number(this.args.highlightedRow?.id);
				payload = { ids: [entityId] };
			} else {
				let entityIds = this.args.selectedRows.map((entity) => entity.displayId ?? Number(entity.id));
				payload = { ids: entityIds };
			}

			if (!isPickupAction) {
				// for pick up action we dont need to pass responder id
				payload[underscore(this.agentKey)] = parseInt(agent.id);
			}

			if (group.id) {
				payload.group_id = parseInt(group.id);
			}

			let endPoint;
			if(this.showUpdateMultipleUrl) {
				endPoint = `${this.modulePlural}/update_multiple`;
			} else {
				endPoint = this.getEndpoint(isPickupAction);
			}
			yield this.fetch
				.request(endPoint, { method: 'PUT', body: payload })
				.then((responseEntities) => {
					this.successBulkToAssign(responseEntities, agent, (group.id ? group : null), isPickupAction, isPickupFromShortCutAndNoRowsSelected);
				})
				.catch((errorResponse) => {
					let error = errorResponse?.errors?.[0];
					this.handleErrorResponse(error);
					this.args.resetSelectionCallback?.();
				});
		} else { // In-line update
			let displayToaster = false;

			if(isPresent(this.args.row)) {
				this.inputRow = this.args.row;
			} else {
				this.inputRow = this.args.highlightedRow;
				displayToaster = true;
			}
			yield this.inputRow
				.updateProperties({
					id: this.inputRow.displayId ?? Number(this.inputRow.id),
					assign: 'agent_group',
					value: group.id ? Number(group.id) : group.id,
					sub_value: agent.id ? Number(agent.id) : agent.id,
				})
				.then((response) => {
					this.store.pushPayload(response);
					this.onInlineUpdateSuccess(group, agent, displayToaster);
					this.args.agentAssignSuccessCallback?.(response.ticket, response);
				})
				.catch(this.onInlineUpdateFailure.bind(this));
		}
		dropdown?.actions.close();
	}).drop())
	updateSelectedGroupAgent;

	@action
	onInlineUpdateSuccess(group, agent, displayToaster) {
		this.selectedGroupAgent = { group, agent };

		// Handled for keyboard shortcuts:pickup
		if(displayToaster) {
			this.flashMessages.success(
				this.intl.t(`fs.common.${this.module}_assigned`, {
					length: 1,
					agent_group: agent.displayName,
				})
			);
		}
	}

	assertParams() {
		assert('only one of row.workspaceId or workspaceIds or workspaceId should be passed',
			[
				this.args.row?.workspaceId,
				this.args.workspaceIds,
				this.args.workspaceId
			].filter(Boolean).length <= 1
		);
	}

	onInlineUpdateFailure(errorResponse) {
		let error = errorResponse?.errors?.[0]?.detail;

		this.flashMessages.clearMessages();

		const showBackendErrorsForModules = ['journey-request'];

		if(showBackendErrorsForModules.includes(this.module)) {
			this.flashMessages.danger(error?.message || this.intl.t('fs.errors.something_went_wrong'));
			return;
		}

		if (error?.code === 'violated_business_rules') {
			let messageKey = constructBusinessRuleErrorMessage(errorResponse.errors[0].detail, this.intl);
			this.flashMessages.danger(messageKey);
			return;
		} if (errorResponse.errors[0]?.detail?.code === 'violated_change_lifecycle') {
			handleLifecycleRulesError(errorResponse, this.flashMessages, this.intl, null, this.module);
		} else if(error?.code === 'invalid_value' && error?.field === 'status_id') {
			this.flashMessages.danger(this.intl.t('fs.errors.deleted_status'));
		} else {
			if(errorResponse?.errors?.[0]?.status === HTTP_STATUS_CODES.Forbidden.toString()) {
				this.flashMessages.danger(this.intl.t(this.getConditionalTranslatedString('fs.tickets.errors.invalid_privilege', 'fs.errors.invalid_privilege')));
			} else if (errorResponse?.errors?.[0]?.status === HTTP_STATUS_CODES.NotFound) {
				this.flashMessages.danger(this.intl.t('fs.errors.not_found_error'));
			} else {
				this.handleErrorResponse(error);
			}
		}
	}

	@action
	handleErrorResponse(error) {
		let messageKey = null;
		if (error?.field === 'group') {
			messageKey = this.getConditionalTranslatedString('fs.tickets.errors.mandatory_group_field', 'fs.errors.mandatory_group_field');
		}
		else if (error?.field === 'agent') {
			messageKey = this.getConditionalTranslatedString('fs.tickets.errors.mandatory_agent_field', 'fs.errors.mandatory_agent_field');
		}
		else if (error?.field === 'agent_id') {
			messageKey = this.getConditionalTranslatedString('fs.tickets.errors.invalid_agent', 'fs.errors.invalid_agent');
		}
		else if (PCRModules.includes(this.module) && error?.field === 'owner_id') {
			messageKey = 'fs.errors.invalid_agent';
		}
		else if (error?.field === 'group_id') {
			messageKey = this.getConditionalTranslatedString('fs.tickets.errors.invalid_group', 'fs.errors.invalid_group');
		}
		else if (error?.field === 'agent_group') {
			messageKey = this.getConditionalTranslatedString('fs.tickets.errors.invalid_agent_group', 'fs.errors.invalid_agent_group');
		}
		else if (['closed_ticket', 'closed_problem', 'closed_change', 'closed_release', 'deleted_parent', 'owner_id'].includes(error?.field)) {
			//	Task list view inline errors
			messageKey = `fs.tasks.bulk_actions.error_codes.${error.field}`;
		}
		else {
			messageKey = 'fs.errors.something_went_wrong';
		}

		this.flashMessages.danger(this.intl.t(messageKey));
	}

	@action
	assignChildRef() {
		if (this.args.setAssignToChildReference) {
			this.args.setAssignToChildReference(this)
		}
	}

	@action
	loadModelData(dropdown) {
		let filteredAgents,
		workspaceId = this.workspaceIdForFilteringGroups,
		isArrayOfIdsAllowedForFilteringAgents = Array.isArray(workspaceId);

		if (this.currentAccount.isMultiWorkspaceMode){ // all workspaces as filter and multiple rows are selected
			if((isArrayOfIdsAllowedForFilteringAgents && workspaceId[0] === GLOBAL_WORKSPACE_DISPLAY_ID) || workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID){
				workspaceId = this.privilegedWorkspaceIds;
				isArrayOfIdsAllowedForFilteringAgents = this.includeWorkspaceSpecificGroupAgents; // not allowed in case of multiWorkspace mode default workspace is selected
			}
		}
		let isArrayofIds = Array.isArray(workspaceId),
			hasWorkspace;
		filteredAgents = this.agentsGroupsService.agents.filter(agent => {
			const agentFilterOperator = isArrayOfIdsAllowedForFilteringAgents ? ARRAY_UTILS.intersection : ARRAY_UTILS.union;
			hasWorkspace = (isArrayofIds && agent.workspaceIds) ? agentFilterOperator(workspaceId, agent.workspaceIds).length : false;
			return agent.id !== this.currentAgent.id && !agent.deleted && (hasWorkspace || agent.workspaceIds?.includes(workspaceId));
		});

		filteredAgents.unshiftObject(this.currentAgent);

		// includeAllGroups is true only for MSP as we are showing all groups irrespective of workspace privileges
		if(this.includeAllGroups) {
			this.fetchedData.groups = this.agentsGroupsService.groups.toArray();
		}
		else {
			this.fetchedData.groups = this.agentsGroupsService.groups.filter(group => (
				isArrayofIds ? workspaceId.includes(group.workspaceId) : group.workspaceId === +workspaceId
			));
		}
		const shouldExcludeBusinessAgents = (!this.includeBusinessAgents && (BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.module) || !isArrayofIds || isArrayOfIdsAllowedForFilteringAgents));
		if (shouldExcludeBusinessAgents) {
			filteredAgents = filterAgentsByWorkspaceFuntion(filteredAgents, workspaceId, this.currentAccount, this.store, this.module);
		}

		this.fetchedData.agents = filteredAgents;

		this.loadGroupAgentList.perform();
		let triggerElement = document.getElementById(dropdown?.uniqueId);
		addIndexToCell(triggerElement);
		this.setContainerUnScroll();
		if (this.moduleService) {
			this.moduleService.listDropdownValue = dropdown;
		}
		if(this.args.setAssignToState){
			this.args.setAssignToState(true);
		}
	}

	@action
	updateLiveRegion(content) {
		AllyUtils.announceInLiveRegion('#live-content-assignto-region', content);
	}

	@action
	setContainerUnScroll() {
		if (this.containerElement) {
			this.containerElement.style.overflowX = 'hidden';
		}
	}

	@action
	setContainerScroll() {
		if (this.containerElement) {
			this.containerElement.style.overflowX = 'visible';
		}
	}

	@action
	setTooltipPosition(tooltipAttr) {
		let trigger = tooltipAttr.instance.reference;
		let content = tooltipAttr.instance.popper;

		let { top, left, width} = trigger.getBoundingClientRect();
		let tooltipLeft = left;
		let tooltipTop = top - 34;
		let offset = width / 2;
		let tooltipWidth = Math.floor(content.getBoundingClientRect().width / 2);

		if (this.isRtl) {
			let tooltipRight = window.innerWidth - tooltipLeft;
			content.style.right = `${tooltipRight - tooltipWidth - offset}px`;
			content.style.top = `${tooltipTop}px`;
		} else {
			content.style.left = `${tooltipLeft - tooltipWidth + offset}px`;
			content.style.top = `${tooltipTop}px`;
		}
	}

	@action
	onShowTooltip(tooltipAttr) {
		if (tooltipAttr?.target?.className.includes('ember-tooltip-target')) {
			//Add zIndex to fixed column
			if (tooltipAttr.target.className.includes('group-agent-result')) {
				const closestTd = tooltipAttr.target.closest('td');
				const isFixedCell = closestTd?.classList.contains('is-fixed-left');
				if (isFixedCell) {
					closestTd.style.zIndex = '5';
				}
			}
		}
	}

	@action
	onHideTooltip(dropdown, tooltipAttr) {
		if (tooltipAttr?.target?.className.includes('ember-tooltip-target')) {
			//Remove zIndex to fixed column
			if (tooltipAttr.target.className.includes('group-agent-result')) {
				let triggerElement = document.getElementById(dropdown?.uniqueId);
				if (dropdown && !dropdown.isOpen) {
					const closestTd = triggerElement?.closest('td');
					const isFixedCell = closestTd?.classList.contains('is-fixed-left');
					if (isFixedCell) {
						closestTd.style.removeProperty('z-index');
					}
				}
			}
		}
	}

	@action
	transitionEntityDetailUrl(id) {
		navigateToModuleDetails({
			module: this.module,
			entity: { displayId: id },
			router: this.router,
			currentAccount: this.currentAccount
		});
	}

	//TODO: Below function to be moved inside entity list component
	@action
	entitySuccessBulkToAssign(responseEntities, agent, group, isPickupAction, selectedRows, isPickupFromShortCutAndNoRowsSelected) {
		let failedEntityIds = [];
		let messagesList = [];
		let failMsg;

		let agent_group = agent.displayName;
		if (group) {
			agent_group = `${group.name}/${agent.displayName}`;
		}

		// Response is passed to this callback incase we have to customize and handle the error notifications in the parent module where assign-to is being called.
		this.args.onBulkActionSuccessCallback({ response: responseEntities });

		this.flashMessages.clearMessages();
		if (responseEntities) {
			let failedEntitiesLength = 0;
			responseEntities.errors.forEach(item => {
				failedEntityIds = failedEntityIds.concat(item.ids)
			})
			failedEntitiesLength = failedEntityIds.length

			if (failedEntitiesLength === 1) {
				let failedEntityDisplayId = isPickupFromShortCutAndNoRowsSelected ? this.args.highlightedRow?.humanDisplayId
					: this.args.selectedRows.find((entity) =>
						failedEntityIds.includes(entity.displayId)).humanDisplayId;

				if (!this.isTicketModule && (responseEntities.errors[0].code === 'mandatory_field_missing' || responseEntities.errors[0].code === 'violated_closure_rules')) {
					failMsg = this.intl.t(`fs.bulk_actions.error_heading.${this.module}.${responseEntities.errors[0].code}`);
				} else {
					failMsg = this.intl.t(`fs.bulk_actions.error_heading.${responseEntities.errors[0].code}`);
				}
				messagesList = [
					{
						link: {
							text: `#${failedEntityDisplayId}`,
							action: () => this.args.bulkAssignFailureFlashHandler ? this.args.bulkAssignFailureFlashHandler(responseEntities, failedEntityIds) : this.transitionEntityDetailUrl(failedEntityIds[0])
						}
					},
					{
						text: failMsg
					}]
				this.flashMessages.danger(null, { messages: messagesList, sticky: true });

			} else { // this code not applicable for `isPickupFromShortCutAndNoRowsSelected` as shortcut works only on single entity
				this.args.updateModal('bulkFailedItemsInfo', responseEntities.errors);
				this.args.updateModal('bulkSelectedItems', this.args.selectedRows);
				failMsg = this.intl.t(this.getConditionalTranslatedString('fs.tickets.assign_failure_message', 'fs.tcpr_common.assign_failure_message'));
				messagesList = [
					{
						link: {
							text: `${failedEntityIds.length} ${this.modules}`,
							action: this.args.openFailureModel
						}
					},
					{
						text: failMsg
					}
				]
				this.flashMessages.danger(null, { messages: messagesList, sticky: true });
			}
		} else {
			let key;
			const singlePickupMsg = appendAddnKeyBasedOnFlag(`fs.common.${this.module}_assigned_to_you`, this.actionsHandledInBG, '_shortly');
			if (isPickupFromShortCutAndNoRowsSelected) {
				key = singlePickupMsg;
			} else {
				if (isPickupAction) {
					const bulkPickupMsg = appendAddnKeyBasedOnFlag(`fs.common.${this.modulePlural}_assigned_to_you`, this.actionsHandledInBG, '_shortly');
					key = this.args.selectedRows.length === 1
						? singlePickupMsg
						: bulkPickupMsg;
				} else {
					const bulkAssignToMsg = appendAddnKeyBasedOnFlag(`fs.common.${this.modulePlural}_assigned`, this.actionsHandledInBG, '_shortly');
					const singleAssignToMsg = appendAddnKeyBasedOnFlag(`fs.common.${this.module}_assigned`, this.actionsHandledInBG, '_shortly');

					key = this.args.selectedRows.length === 1
						? singleAssignToMsg
						: bulkAssignToMsg;
				}
			}

			const length = isPickupFromShortCutAndNoRowsSelected ? 1 : this.args.selectedRows.length;

			this.flashMessages.success(
				this.intl.t(key, {
					length: length,
					agent_group: agent_group,
				})
			);
		}
	}

	@action
	successBulkToAssign(responseEntities, agent, group, isPickupAction, isPickupFromShortCutAndNoRowsSelected) {
		let bulkAssignCallback = TCPR_MODULES.includes(this.module)
			? this.entitySuccessBulkToAssign
			: this.args.onBulkAssignSuccessCallback;

		bulkAssignCallback(responseEntities, agent, group, isPickupAction, this.args.selectedRows, isPickupFromShortCutAndNoRowsSelected);
		this.args.resetSelectionCallback?.();
	}

	@action
	searchData(type, searchTerm) {
		searchTerm = searchTerm.trim().toLowerCase();

		return this.fetchedData[type].filter((data) => {
			if (type === 'agents') {
				return data.displayName.toLowerCase().includes(searchTerm);
			}
			return data.name.toLowerCase().includes(searchTerm);
		});
	}

	@action
	openSelectedNestedDropdown(nestedDropdown) {
		if (!this.initDropdown && this.selectedGroupAgent.group) {
			this.loadNestedData.perform(this.selectedGroupAgent.group, nestedDropdown);
			this.initDropdown = true;
		}
	}

	@action
	calculatePosition(nestedDropdown, trigger) {
		let { top=0, left=0, right=0, height=0, width=0 } = trigger?.getBoundingClientRect();
		let style = {};
		let rightBoundary = left + DROPDOWN_WIDTH;

		if (this.assignToHorizontalPosition === 'right') { // No spaces left in left side
			let offset = Math.abs(right - (left + DROPDOWN_WIDTH));
			if (right < DROPDOWN_WIDTH) {
				style = {
					left: left + (DROPDOWN_WIDTH - right) - offset,
					top: top + height
				};
			}
			else {
				style = {
					left: left - offset,
					top: top + height
				};
			}
		} else {
			let remainingPosition = Math.abs(window.innerWidth - left);
			let isSideBarOpen = document.querySelector('.page-sidebar');
			let isModalOpen = isPresent(trigger.closest('.ember-modal-body'));
			if (isPresent(isSideBarOpen) && !isModalOpen) {
				if (this.isRtl) {
					if (left < SIDEBAR_WIDTH) {
						left = left + (SIDEBAR_WIDTH - left);
					}
				} else {
					let tableWidth = window.innerWidth - SIDEBAR_WIDTH;
					remainingPosition = Math.abs(tableWidth - left);
				}
			}
			if (remainingPosition < DROPDOWN_WIDTH) {
				style = {
					left: left - (DROPDOWN_WIDTH - remainingPosition),
					top: top + height
				};
			}
			else {
				style = {
					left: left,
					top: top + height
				};
			}
		}
		if (!this.setDefaultVerticalPosition) {
			let triggerClientTop = top + Math.abs(document.body.getBoundingClientRect().top); //get the top of trigger relative to scrolling parent
			let remainingBelowPosition = Math.abs(document.body.scrollHeight - (triggerClientTop + height));
			let remainingAbovePosition = triggerClientTop;
			if (remainingBelowPosition < DROPDOWN_HEIGHT && remainingAbovePosition >= DROPDOWN_HEIGHT) {
				this.defaultVerticalPosition = 'above';
			}
			this.setDefaultVerticalPosition = true;
		}

		if(this.defaultVerticalPosition === 'above') {
			style.top = top - DROPDOWN_HEIGHT - 5;
		}

		if(this.isRtl && width > DROPDOWN_WIDTH) {
			style.left = left + width - DROPDOWN_WIDTH
		}

		//Align Dropdown respect to trigger in RTL
		if (this.isRtl && rightBoundary > right) {
			let offset = rightBoundary - right;
			let outerBoundary = window.innerWidth - 64;
			if (right > outerBoundary) {
				offset = offset + (right - outerBoundary);
			}
			style.left = style.left - offset;
		}

		//make nested dropdown Scroll
		if (nestedDropdown.isOpen && event?.type === 'scroll' && event?.currentTarget !== window) {
			style.right = right;
			this.nestedDropdownScroll(style);
		}

    return { style };
  }

	@action
	nestedDropdownScroll(dropdownPosition) {
		let nestedDropdown = document.querySelector('.nested-agent-group-content');
		let style = this.calculateNestedPositionFromTrigger(dropdownPosition);
		nestedDropdown.style.left = style.left + 'px';
		nestedDropdown.style.top = style.top + 5 + 'px';
	}

	@action
	enableGroupTab() {
		this.groupMarker = true;
	}

	@action
	enableAgentTab() {
		this.groupMarker = false;
	}

	@action
	calculateNestedPosition() {
		let dropdowns = Array.from(document.querySelectorAll('.agent-group-content'));
		let groupAgentDropdown = dropdowns.find(dropdown => !dropdown.id.includes('clone'));
		let triggerPosition = groupAgentDropdown?.getBoundingClientRect();
		let style = this.calculateNestedPositionFromTrigger(triggerPosition);
		return { style };
	}

	@action
	calculateNestedPositionFromTrigger(triggerPosition) {
		let { top, left, right } = triggerPosition;
		let nestedDropdown = document.querySelector('.nested-agent-group-content');
		let isModalOpen = isPresent(nestedDropdown.closest('.ember-modal-body'));
		let remainingPosition = 0;
		let style = {};

		if (this.isRtl) {
			if (!this.setDefaultNestedPosition) {
				let dropdowns = Array.from(document.querySelectorAll('.agent-group-content'));
				let groupAgentDropdown = dropdowns.find(dropdown => !dropdown.id.includes('clone'));

				remainingPosition = left;
				let isSideBarOpen = document.querySelector('.page-sidebar');
				if(isPresent(isSideBarOpen) && !isModalOpen) {
					remainingPosition = Math.abs(remainingPosition - SIDEBAR_WIDTH);
				}
				if (remainingPosition < DROPDOWN_WIDTH) {
					this.defaultNestedPosition = 'right'
				}
				run.next(() => {
					let rtlPosition = this.defaultNestedPosition;
					rtlPosition = this.defaultNestedPosition === 'right'? 'left' : 'right';
					groupAgentDropdown?.classList.add(`trim-${rtlPosition}-border-radius`,
						`clip-${this.defaultNestedPosition}-box-shadow`);
				})
				this.setDefaultNestedPosition = true;
			}
		} else {
			if (!this.setDefaultNestedPosition) {
				let dropdowns = Array.from(document.querySelectorAll('.agent-group-content'));
				let groupAgentDropdown = dropdowns.find(dropdown => !dropdown.id.includes('clone'));

				remainingPosition = Math.abs(window.innerWidth - right);
				let isSideBarOpen = document.querySelector('.page-sidebar');
				if(isPresent(isSideBarOpen) && !isModalOpen) {
					let tableWidth = window.innerWidth - SIDEBAR_WIDTH;
					remainingPosition = Math.abs(tableWidth - right);
				}
				if (remainingPosition < DROPDOWN_WIDTH) {
					this.defaultNestedPosition = 'left';
				}
				run.next(() => {
					groupAgentDropdown?.classList.add(`trim-${this.defaultNestedPosition}-border-radius`,
						`clip-${this.defaultNestedPosition}-box-shadow`);
				})
				this.setDefaultNestedPosition = true;
			}
		}
		let offset = DROPDOWN_OFFSET;
		if(this.args.showAssignAgentUsingPolicy) {
			offset = POLICY_DROPDOWN_OFFSET;
		}
		if (this.defaultNestedPosition === 'left') {
			nestedDropdown?.classList.add('slide-left-fade');
			style = {
				left: left - offset,
				top: top - 5
			};
		} else {
			nestedDropdown?.classList.add('slide-right-fade');
			style = {
				left: left + offset,
				top: top - 5
			};
		}

		return style;
	}

	@action
	closeNestedDropdown() {
		this.agentSearchName = '';
		// Not closing nested dropdown when triggered on any other group triggers
		if (event?.type === 'mousedown' || event?.keyCode === keyStrokes.ENTER) { //check event is click or enter
			const target = event.target;
			if (target && (target.classList?.contains('group-trigger') || target.closest('.group-trigger') || target.closest('.selected-group-trigger'))) {
				return false;
			}
		}
		let dropdowns = Array.from(document.querySelectorAll('.agent-group-content'));
		let groupAgentDropdown = dropdowns.find(dropdown => !dropdown.id.includes('clone'));
		let nestedPosition = this.defaultNestedPosition;
		if (this.isRtl) {
			nestedPosition = this.defaultNestedPosition === 'right' ? 'left' : 'right';
		}
		groupAgentDropdown?.classList.remove(`trim-${nestedPosition}-border-radius`,
		`clip-${this.defaultNestedPosition}-box-shadow`);
		this.setDefaultNestedPosition = false;
		this.defaultNestedPosition = this.isRtl? 'left': 'right';
		this.previousGroupElement = null;
	}

	@action
	closeDropdown(agentNestedDropdown, dropdown, event) {
		let triggerElement = document.getElementById(dropdown?.uniqueId);
		agentNestedDropdown.actions.close();
		this.searchName = '';
		this.previousGroupElement = null;
		this.initDropdown = false;
		this.setDefaultVerticalPosition = false;
		this.defaultVerticalPosition = 'below';
		this.groupMarker = true;
		this.setContainerScroll();

		let triggerChildElement = triggerElement.querySelector('.group-agent-result');
		if (!(event?.target === triggerChildElement)) {
			removeIndexToCell(triggerElement);
		}

		if (this.moduleService) {
			this.moduleService.listDropdownValue = null;
		}
		if(this.args.setAssignToState){
			this.args.setAssignToState(false);
		}
	}

	@action
	updateAvatarUrl() {
		this.avatarUrlLoading	=	true;
		this.getAvatarOfAgent();
	}

	@action
	onAvatarUrlRefetch(updatedAvatarUrl) {
		let agent = this.agentsGroupsService.agents.findBy('id', this.responderId.toString());
		agent.avatarUrl = updatedAvatarUrl; // update new avatarUrl to the model
	}

	getAvatarOfAgent() {
		if(this.responderId){
			this.agentsGroupsService.getAvatarUrl.perform(this.responderId)
			.then((avatarUrl) => {
				this.agentAvatarUrl = (avatarUrl == '') ? null : avatarUrl; //Avatar url will be '' when user hasnt set picture
				this.avatarUrlLoading	=	false;
			})
			.catch((/*e*/) => {});
		}else {
			this.agentAvatarUrl = null;
		}
	}

	@(task(function* () {
		yield this.fetch.request(`${this.modulePlural}/intelligent-assign-multiple`, {
			method: 'PUT',
			body: { ids: this.args.selectedRows.map(row => +row.id)  }
		}).then((res) => {
			const failedTickets = res.errors?.[0]?.ids || [];
			if(failedTickets.length) {
				let partialMsg = `${this.intl.t('fs.tickets.similar_tickets.partial_failed_message')} - `;
				if(failedTickets.length > 1) {
					partialMsg = `${partialMsg}${this.intl.t('fs.tickets.similar_tickets.ticket_count', { count: failedTickets.length })}`
				}
				else {
					const failedTicket = this.args.selectedRows.find(row => +row.id === failedTickets[0]) || {};
					partialMsg = `${partialMsg}#${failedTicket.humanDisplayId} - ${this.intl.t(`fs.bulk_actions.error_heading.${res.errors[0].code}`, {count: failedTickets.length})}`;
				}
				this.flashMessages.danger(partialMsg);
				return;
			}
			const successMsg = this.args.selectedRows.length > 1
								? this.intl.t('fs.assignment_policies.suggest_agent_bulk_update_success_msg_multiple_tickets', { count: this.args.selectedRows.length })
								: this.intl.t('fs.assignment_policies.suggest_agent_bulk_update_success_msg');
			this.flashMessages.info(successMsg);
		}).catch((err) => {
			const errMsg = err.errors?.[0]?.message === 'sync_in_progress' ? 'fs.assignment_policies.policy_sync_in_progress_msg' : 'fs.errors.something_went_wrong'
			this.flashMessages.danger(this.intl.t(errMsg));
		});
	}).drop())
	assignAgentByPolicy;

}
