import Tooltip from 'tooltip.js';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import CoreCalendarComponent from '../core-calendar/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { A, isArray } from '@ember/array';
import { underscore } from '@ember/string';
import { tracked } from '@glimmer/tracking';
import { didCancel } from 'ember-concurrency';
import { storageFor } from 'ember-local-storage';
import { scheduleOnce, run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { action, set, computed } from '@ember/object';
import { task } from 'ember-concurrency';
import { isObjectEmpty } from 'freshservice/utils/common';
import { ENTITY_TYPE } from 'freshservice/constants/workload';
import { conditionalLogger, jsonStringify } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { getEntityTypes, transformLegacyQueryHash, transformEmberQueryHashWithAdvFilters } from 'freshservice/utils/workload';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { DEFAULT_CHANGE_FILTER_USER, DEFAULT_CREATED_AT_COND, ITIL_CHANGE_FILTERS, MAX_LIMIT, PLOT_DATES_OPTIONS, VIEW_OPTIONS, DUE_DATE_MODULES, ME_USER_ID, MY_GROUP, UNASSIGNED_USER_ID, UNASSIGNED_GROUP, getChangeScheduleOptions, getChangeExportOptions, getChangeCalendarAdditionalFields, getChangeCalendarAdditionalFieldNames, getItilChangeFilters } from 'freshservice/constants/work-calender';

const CLOSED_STATUS = 6;

const QUICK_INFO_CONTENT = {
	MAX_HEIGHT: 210,
	MAX_WIDTH: 292
};
class WorkCalendarFilterView {
	id = 1;
	@tracked queryHash = [];
	@tracked advancedQueryHash = null;
	changedAttributes = () => { return {} }
}

const UNRESOLVED_ASSIGNMENT = 'unresolved';

const calendarTopSpacing = 16;

export default class ModuleCalendarWorkCalendarComponent extends CoreCalendarComponent {
	@service intl;
	@service store;
	@service fetch;
	@service moment;
	@service router;
	@service workspaces;
	@service currentUser;
	@service moduleFields;
	@service flashMessages;
	@service currentAccount;
	@service('workload') workloadService;
	@service('locations') locationsService;
	@service('work-calendar') workCalendarService;
	@service('agents-groups') agentsGroupsService;
	@service('changes') changesService;

	@storageFor('calendar') calendarLocalStorage;

	@tracked agentGroupParams = null;
	@tracked selectedEntityType = null;
	@tracked selectedLimitEntityType = null;
	@tracked selectedAssignement = null;
	@tracked showEditAssignmentSlider = false;
	@tracked currentEventForQuickInfo = null;
	@tracked exportErrorFields = A([]);
	@tracked pmRequestersResult = { requesters: [] };
	@tracked selectedChoice = 'planned_end_date';
	@tracked selectedViewChoice = 'timeGridDay';
	@tracked selectedView = new WorkCalendarFilterView();
	@tracked showLimitExceededPopup = false;
	@tracked calendarCache  = false;
	@tracked redirectedFromEmber = false;
	@tracked emberQueryHash = null;
	@tracked emberAdvQueryHash = null;
	@tracked currentWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
	@tracked changeFormFieldsLoadInstance = null;
	@tracked hideFilterForm = false;

	dateFieldOptions = {
		dateFormat: this.currentAccount.accountDateFormat,
		allowClear: true,
		required: false,
		utc: false,
		triggerUpdate: true
	};
	formType = 'commonList';
	formCallback = FORM_CALLBACKS[this.formType]
	modelSchema = {};
	modelParams = {};
	limitFilterHash = {};
	exportModelSchema = { export_type: 'ics', maintenance_window: true, cab_meeting: true, blackout_window: true, itil_changes: true };
	moduleConfig = MODULE_CONFIG;
	datePlaceholder = this.intl.t('fs.common.placeholders.date');
	viewOptions = A(VIEW_OPTIONS);
	maxLimit = MAX_LIMIT;
	associationEntitiesFormFields = {};
	hasItilModuleFeature = this.currentAccount.hasFeature('itil_modules');

	get breadcrumbs() {
		return [{
			title: this.intl.t("fs.common.calendar"),
			testId: 'common-calendar-title'
		}]
	}

	get isChangeFieldsFetchPending() {
		return this.changeFormFieldsLoadInstance?.isRunning;
	}

	get filterDependenciesLoaded() {
		return !(this.isChangeFieldsFetchPending || this.isAssociationEntitiesFieldsFetchPending);
	}

	get isAssociationEntitiesFieldsFetchPending() {
		return this.fetchAssociationEntitiesFormFields.isRunning;
	}

	get plottingDateOptions() {
		if (this.dueDateModules.includes(this.selectedEntityType)) {
			return A(PLOT_DATES_OPTIONS);
		}
		else {
			return A(PLOT_DATES_OPTIONS.filter(dateOption => dateOption.id !== 'due_by'));
		}
	}

	get selectedPlottingOption() {
		return this.plottingDateOptions.findBy('id', this.selectedChoice);
	}

	get selectedViewOption() {
		return this.viewOptions.findBy('id', this.selectedViewChoice);
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get shouldShowAllInLimitFilters() {
		if (this.agentGroupParams.agent_group_tab === 'agent') {
			if (this.agentGroupParams.user_id === ME_USER_ID && this.selectedEntityType !== ENTITY_TYPE.CHANGE) {
				return false;
			}
			if (this.selectedEntityType === ENTITY_TYPE.CHANGE && this.agentGroupParams.user_id === UNASSIGNED_USER_ID) {
				return false;
			}
		}
		else {
			if (this.agentGroupParams.group_id === UNASSIGNED_GROUP) {
				return false;
			}
			if (this.agentGroupParams.group_id === MY_GROUP && this.selectedEntityType === ENTITY_TYPE.CHANGE) {
				return false;
			}
		}
		return true;
	}

	get allWorkspace() {
		translatePaths(ALL_WORKSPACES_OPTION, this.intl);
		return ALL_WORKSPACES_OPTION;
	}

	get isLoadingData() {
		return this.workCalendarService.fetchCalendarData.isRunning;
	}

	get showFilter() {
		return this.filterState && this.selectedEntityType === ENTITY_TYPE.CHANGE && !this.workCalendarService.isSearchServiceDown;
	}

	get agentGroupServiceIsLoading() {
		return this.currentUser.isAgent ? this.agentsGroupsService.isRunning : false;
	}

	get exportCalendarOptions() {
		return [{
			id: 'ics',
			label: this.intl.t("fs.calendar_view.change_calendar.export_calendar_window.field_label.export_as.options.ics_file"),
			url: '/itil_export/export_ics'
		},
		{
			id: 'pdf',
			label: this.intl.t("fs.calendar_view.change_calendar.export_calendar_window.field_label.export_as.options.pdf"),
			url: '/itil/calendar/generate_pdf'
		}]
	}

	get dueDateModules() {
		return ['all', ...DUE_DATE_MODULES];
	}

	get changeScheduleTypes() {
		return getChangeScheduleOptions(this.currentAccount);
	}

	get changeExportOptions() {
		return getChangeExportOptions(this.currentAccount);
	}

	get changeModuleRelatedEntitiesConfig() {
		return getChangeCalendarAdditionalFields(this.currentAccount);
	}

	get extendedCalendarOptions() {
		return {
			eventClassNames: ({ event }) => {
				return `calendar-wrap-event calendar-wrap-event-${event.extendedProps.entityName}`
			},

			eventContent: ({ event }) => {
				return this.workCalendarService.getEventTemplate(event);
			},
			eventDidMount: ({ event, el }) => {

				let tooltip = new Tooltip(el, {
					title: '<span></span>',
					html: true,
					placement: 'auto',
					trigger: 'manual',
					container: '.ember-application',
					template: `<div class="calendar-tooltip">
            <div class="calendar-tooltip-arrow"> </div>
            <div class="calendar-tooltip-content"></div>
          </div>`,
					arrowSelector: '.calendar-tooltip-arrow',
					innerSelector: '.calendar-tooltip-content',
					popperOptions: {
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
						},
						onCreate: () => {
							run(() => {
								scheduleOnce('afterRender', this.workCalendarService, this.workCalendarService.renderTooltipContent, tooltip, event)
							})
						}
					}
				});
				
				 let isHovered = false;
				 let mouseLeaveTimeout;
				 let tooltipElement;

				 const handleMouseEnter = () => {
					clearTimeout(mouseLeaveTimeout); 
					tooltip.show(); 
					tooltipElement = tooltip._tooltipNode; 
					if (tooltipElement) {
						tooltipElement.addEventListener('mouseenter', handleTooltipMouseEnter);
						tooltipElement.addEventListener('mouseleave', handleTooltipMouseLeave);
					}
				 };

				 const handleMouseLeave = () => {
					clearTimeout(mouseLeaveTimeout);
					 mouseLeaveTimeout = setTimeout(() => {
						 if (!isHovered) {
							 tooltip.hide(); 
						 }
					 }, 300);
				 };
	 
				 const handleTooltipMouseEnter = () => {
					 clearTimeout(mouseLeaveTimeout); 
					 isHovered = true;
				 };

				 const handleTooltipMouseLeave = () => {
					 isHovered = false;
					 handleMouseLeave(); 
				 };

				 el.addEventListener('mouseenter', handleMouseEnter);
				 el.addEventListener('mouseleave', handleMouseLeave);

				 el.addEventListener('destroyed', () => {
					el.removeEventListener('mouseenter', handleMouseEnter);
					el.removeEventListener('mouseleave', handleMouseLeave);
			
					if (tooltipElement) {
						tooltipElement.removeEventListener('mouseenter', handleTooltipMouseEnter);
						tooltipElement.removeEventListener('mouseleave', handleTooltipMouseLeave);
					}
			
					tooltip.dispose();
				});


			},
			eventMouseEnter: ({ jsEvent }) => {
				this.eventMouseEnterEvent = jsEvent;
			},

			eventSources: {
				events: (fetchInfo, successCallBack) => {
					if (!this.selectedView.queryHash.length && this.selectedView.advancedQueryHash && isObjectEmpty(this.selectedView.advancedQueryHash)) {
						this.setChangeQueryHash(true, false);
					}
					this.calendarData(fetchInfo, successCallBack)
				}
			}
		}
	}

	get entityTypes() {
		let allEntityTypes = getEntityTypes(this.currentAccount, this.currentUser, this.intl).map((type) => type.value);
		if (this.agentGroupParams.agent_group_tab === 'group') {
			allEntityTypes = allEntityTypes.filter(type => type !== ENTITY_TYPE.PROJECT_TASK);
		}
		return allEntityTypes;
	}

	get filteredFields() {
		// Spread is done here, since we are appending additional fields to the filter, so that when we navigate to the other modules and visit calendar the additional fields wont be appended again.
		let formFields = A([...this.moduleFields[`changeFormFields`]]);
		let formFieldNames = A([...this.moduleFields[`changeFormFieldNames`]]);
		this.handleWorkspaceField(formFields)
		formFields.push(...getChangeCalendarAdditionalFields(this.currentAccount));
		formFieldNames.push(...getChangeCalendarAdditionalFieldNames(this.currentAccount));
		return {formFields, formFieldNames}
	}

	@computed('currentWorkspaceId')
	get filterFormSchema() {
		// to filter agents and groups in formCallback
		let schema = fieldsBuilder(
			this.filteredFields.formFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			this.formCallback.bind(null, {
				module: ENTITY_TYPE.CHANGE,
				workspaceId: this.currentWorkspaceId,
				changesService: this.changesService
			})
		);
		schema = translatePaths(schema, this.intl);
		return schema;
	}

	/**
	 * The 'All' option in the entity switcher will be hidden based on the module and agent/group options selected.
	 * Condition 1: When the selected entity type is 'Change' and if 'Unassigned' is selected in the agent group tab, we will not allow the user to switch to 'All' option in the entity switcher to prevent 'All' and 'Unassigned' combination.
	 * Condition 2: For other modules, '0' denotes 'Unassigned', so when any other module is selected apart from 'Change'. 'All' option in the entity switcher will be hidden as well to prevent 'All' and 'Unassigned' combination.
	 * Condition 3: When group tab is selected and 'Unassigned' group is selected 'All' option in the entity switcher will be hidden to prevent 'All' and 'Unassigned' combination.
	*/
	get showAllEntity() {
		let userIds = this.agentGroupParams.user_id ? this.agentGroupParams.user_id?.toString().split(',') : []; //To string is needed since payload would have string in basic filter and number in adv filter
		let groupIds = this.agentGroupParams.group_id ? this.agentGroupParams.group_id?.toString().split(',') : [];
		if (this.agentGroupParams.agent_group_tab === 'agent' && userIds.length) {
			return !this.isUnassignedUser(userIds);
		}
		else if (this.agentGroupParams.agent_group_tab === 'group' && groupIds.length) {
			// When unassiged group is selected the 'All' option should be hidden.
			if (groupIds[0] === UNASSIGNED_GROUP) {
				return false;
			}
		}
		return true;
	}

	get showAgentGroupToggler() {
		if (this.selectedEntityType === ENTITY_TYPE.CHANGE) {
			if(this.workCalendarService.isSearchServiceDown) {//If search service is down, we will not show the agent group toggler
				return false;
			}
			let queryHashToGetValuesFrom = [];//Will have the array of queryHash from which we will pick the agent & group choices
			if(this.selectedView.advancedQueryHash && !isObjectEmpty(this.selectedView.advancedQueryHash)) {
				if(Object.prototype.hasOwnProperty.call(this.selectedView.advancedQueryHash, 'any')) {//If Match 'Any' is selected in adv filter, do not show the agent/group dropdown
					return false;
				}
				queryHashToGetValuesFrom = this.selectedView.advancedQueryHash?.['all'];
			} else {
				queryHashToGetValuesFrom = this.selectedView.queryHash;
			}

			let agentOrGroupChoices = this.agentGroupParams.agent_group_tab === 'agent' ? this.getQueryByCondition(queryHashToGetValuesFrom, 'agent_id') : this.getQueryByCondition(queryHashToGetValuesFrom, 'group_id');
			// When the change filters does not have agent or group choices in the, we will hide the agent-group toggler from the top
			if (!agentOrGroupChoices) {
				return false;
			}

			// When the change filters has 'My Groups' or 'Unassigned' selected and none of the agents are selected, then the agent group toggler should be hidden
			if (this.agentGroupParams.agent_group_tab === 'group' && [MY_GROUP, UNASSIGNED_GROUP].includes(agentOrGroupChoices.value[0])) {
				return false;
			}

			// When only one value is selected in agent or group choices then we will show the agent group toggler at the top.
			return agentOrGroupChoices.value.length === 1;
		}

		// For all the other entities apart from changes the agent group toggler should be shown at the top.
		return true;
	}

	get sidebarFilterTopCalcInfo() {
		let dependentElements = [];
		let filterCalcInfo = {};
		const calendarHeader = document.querySelector('.work-calendar .page_layout__title-bar');
		dependentElements.push({ el: calendarHeader });
		dependentElements.push({ eleSelector: '#calendar-workspace-dropdown-placeholder', queryDepSelector: true });
		dependentElements.push({ eleSelector: '#work-calendar-entity-checkboxes', queryDepSelector: true });

		filterCalcInfo.dependentElements = dependentElements;

		return filterCalcInfo;
	}

	constructor() {
		super(...arguments);
		this.calendarCache = this.router.currentRoute.queryParams.cache;
		this.redirectedFromEmber = this.router.currentRoute.queryParams.fromEmber;
		this.emberQueryHash = this.router.currentRoute.queryParams.emberQueryHash;
		this.emberAdvancedQueryHash = this.router.currentRoute.queryParams.emberAdvQueryHash;
		translatePaths(VIEW_OPTIONS, this.intl);
		translatePaths(PLOT_DATES_OPTIONS, this.intl);
		this.validateAndInitQueryParams();
		// Match getEntityTypes: itil_modules alone is not enough—users without view_changes (e.g. business agents)
		// must not hit change APIs here; association fields / maintenance windows return Access Denied and the task shows a generic error.
		if (this.hasItilModuleFeature && this.currentUser.hasAbility('view_changes')) {
			this.changesService.fetchAllMaintenanceWindows.perform(); // fetching all the maintenance windows
			this.store.pushPayload({ 'change-filter': this.selectedView });//Push the only view to store, so on discard both basic anf adv filter can peek from store for rendering purposes
			this.fetchAssociationEntitiesFormFields.perform();
		}
		this.setChangeQueryHash();
	}

	willDestroy() {
		// remove listener on destroy
		document.removeEventListener('click', this.onViewDetails);
		// Peek and unload a the dummy record from the store
		const changeFilter = this.store.peekRecord('change-filter', this.selectedView.id);
		if (changeFilter) {
			this.store.unloadRecord(changeFilter);
		}

		super.willDestroy(...arguments);
	}

	getQueryByCondition(queryHashToGetValuesFrom, condition, includeAllOperators = false) {
		if( includeAllOperators ) {
			return queryHashToGetValuesFrom.find(query => query.condition === condition);
		}
		return queryHashToGetValuesFrom.find(query => query.condition === condition && query.operator !== 'is_not_in'); //checks for condition with includes operator alone
	}

	/**
	 * Gets the list of unresolved status from change form
	 * @return {[]} List of unresolved status ids 
	*/
	_getUnresolvedChangeStatus() {
		let status = this.workCalendarService.getFieldsFromModule('status', ENTITY_TYPE.CHANGE);
		// Remove closed items
		return A(status.choices.map(choice => choice.id)).without(CLOSED_STATUS);
	}

	_getAgentChoices(includeAgents = true) {
		let agentChoices = this.agentGroupParams.user_id && includeAgents ? this.agentGroupParams.user_id?.toString().split(',') : DEFAULT_CHANGE_FILTER_USER;
		agentChoices = agentChoices.map(choice => {
			if (this.selectedEntityType !== ENTITY_TYPE.CHANGE && choice === ME_USER_ID) {
				return UNASSIGNED_USER_ID;
			}
			else {
				return choice;
			}
		})
		return this.agentGroupParams.agent_group_tab === 'agent' ? agentChoices : [];
	}

	_getGroupChoices(includeGroups = true) {
		return this.agentGroupParams.agent_group_tab === 'group' && this.agentGroupParams.group_id && includeGroups ? this.agentGroupParams.group_id?.toString().split(',') : [];
	}

	@action
	modifyChangeRelatedEntities(module, entity, value) {
		document.querySelector('.module-view-query-form-submit, #module-adv-view-query-form-submit')?.classList?.remove('disabled');
		if(entity === 'itil_changes') {
			this.hideFilterForm = !value;
		}
		this.workCalendarService.changeModuleRelatedEntity = { entity: entity, value: value };
	}

	// To sort and rename workspace choices
	@action
	handleWorkspaceField(fields) {
		if (this.isMultiWorkspaceMode) {
			let workspacesList = this.workspaces.allWorkspaces.map(ws => +ws.id);
			let workspaceField = fields.findBy('name', 'workspace_id'),
				allowedWorkspaceIds = this.currentUser.userData.privileged_workspaces['view_changes'],
				workspaceChoices = workspaceField.choices.filter(obj => (allowedWorkspaceIds.includes(obj.id) && obj.state !== WORKSPACE_STATES.ARCHIVED) ||
					(obj.id === GLOBAL_WORKSPACE_DISPLAY_ID)),
				choiceIndex = workspaceChoices?.findIndex(obj => obj.id === GLOBAL_WORKSPACE_DISPLAY_ID); // global choice

			// move global workspace choice to first position
			if (!workspaceField.isDestroyed && workspaceChoices && choiceIndex !== -1) {
				workspaceChoices[choiceIndex].name = this.allWorkspace.name; // rename global workspace
				workspaceChoices[choiceIndex].workspace_logo = this.allWorkspace.workspaceLogo;
				[workspaceChoices[choiceIndex], workspaceChoices[0]] = [workspaceChoices[0], workspaceChoices[choiceIndex]];
				run.next(() => {
					set(workspaceField, 'choices', workspaceChoices);
				})
			}
			if (this.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) // all workspaces is selected
				this.agentsGroupsService.selectedWorkspaceId = workspacesList;
			else
				this.agentsGroupsService.selectedWorkspaceId = this.currentWorkspaceId;
		}
	}

	beforeCalendarRender() {
		document.addEventListener('click', this.onViewDetails);
	}

	/**
	 * Returns whether the current selection has unassigned user based on the entity selected. 
	 * For Change Module '-1' denotes unassigned user.
	 * For Change Module '0' denotes 'Me' user.
	 * For Other modules '0' denotes unassigned user and they wont have 'Me' case.
	*/
	isUnassignedUser(userIds) {
		if (this.selectedEntityType === ENTITY_TYPE.CHANGE && userIds[0] === UNASSIGNED_USER_ID) {
			return true;
		}
		if (this.selectedEntityType !== ENTITY_TYPE.CHANGE && userIds[0] === ME_USER_ID) {
			return true;
		}
		return false;
	}

	//Gets the query_hash or advanced_query_hash from change list page redirection
	getTransformedQueryHash() {
		if (this.redirectedFromEmber) {
			return transformEmberQueryHashWithAdvFilters(this.emberQueryHash, this.emberAdvancedQueryHash, this.moment);
		}
		// look for legacy query hash
		const legacyChangeFilterKey = `${this.currentAccount.id}_change_filter_value_${this.currentUser.userId}`;
		return transformLegacyQueryHash(localStorage.getItem(legacyChangeFilterKey), this.currentAccount.id, this.moment);
	}

	prePopulateQueryHashForChangeFilters(includeChoices = true) {
		let queryHash = [];
		if (localStorage && this.calendarCache && includeChoices) {
			queryHash = this.getTransformedQueryHash();//Gets the query_hash or advanced_query_hash from change list page redirection
		}
		let queryHashToGetValuesFrom = this.hasAdvancedQueryHash(queryHash) ? queryHash.all : queryHash;//Get queryHash to get any agent/group values to update in the queryParams of the route
		let groupHash = this.getQueryByCondition(queryHashToGetValuesFrom, 'group_id');
		let agentHash = this.getQueryByCondition(queryHashToGetValuesFrom, 'agent_id');
		if (groupHash || agentHash) {
			let { agent_group_tab, user_id, group_id } = this.agentGroupParams;
			let groupId = groupHash ? groupHash.value[0] : group_id;
			let agentId = agentHash ? agentHash.value[0] : user_id;
			if (!agentHash && groupHash) agent_group_tab = 'group';
			this.args.updateTransitionState({ queryParams: { ...this.agentGroupParams, group_id: groupId, user_id: agentId } });
			this.onSelectAgentGroup({ type: agent_group_tab, userId: agentId, groupId }, false, false);
		}
		return queryHash;
	}

	/**
	 * Handles transition after params update
	 * @param {Object} updateParams - Agent group params
	 * @param {Boolean} canRefetch - Flag based on which calendar refetch will happen
	*/
	updateTransition(updateParams, canRefetch) {
		let { user_id, group_id, agent_group_tab, entity_type } = this.router.currentRoute.queryParams
		let params = Object.assign({}, { user_id, group_id, agent_group_tab, entity_type }, updateParams);
		this.args.updateTransitionState({ queryParams: params });
		if (canRefetch) {
			this.calendar.refetchEvents();
		}
	}

	convertToSingleSelection(entityType, param) {
		if (entityType !== ENTITY_TYPE.CHANGE && param) {
			param = param.split(',')[0];
			if (param === UNASSIGNED_USER_ID) {
				param = ME_USER_ID;
			}
		}
		else if (entityType === ENTITY_TYPE.CHANGE && param === ME_USER_ID) {
			param = this.currentUser.userId.toString();
		}
		return param;
	}

	/**
	 * Updates the query hash for change filters
	*/
	handleChangeEntity() {
		let filterType = this.agentGroupParams.agent_group_tab === 'agent' ? 'agent_id' : 'group_id';
		let filterValue = this.agentGroupParams.agent_group_tab === 'agent' ? 'user_id' : 'group_id';
		if (this.selectedLimitEntityType === ENTITY_TYPE.CHANGE) {
			this.selectedView.queryHash.forEach(query => {
				if (query.condition === filterType) {
					query.value = [this.agentGroupParams[filterValue]];
				}
			})
		}
	}

	handleFilterUpdate() {
		let type = this.agentGroupParams.agent_group_tab;
		let CAN_REFETCH = true;
		let SHOULD_UPDATE = false;
		const transformedQueryHash = [...this.selectedView.queryHash];
		const transformedAdvQueryHashAll = this.selectedView.advancedQueryHash?.['all'];
		let queryHashToGetValuesFrom = [];
		if(transformedAdvQueryHashAll?.length > 0) {
			queryHashToGetValuesFrom = transformedAdvQueryHashAll;
		} else {
			queryHashToGetValuesFrom = transformedQueryHash;
		}

		let userId, groupId;
		if(queryHashToGetValuesFrom.length > 0) {
			userId = this.getQueryByCondition(queryHashToGetValuesFrom, 'agent_id');
			groupId = this.getQueryByCondition(queryHashToGetValuesFrom, 'group_id');
			userId = userId && userId.value.toString();
			groupId = groupId && groupId.value.toString();
		}

		if (!userId && groupId) {
			type = 'group';
		}
		else {
			type = 'agent';
		}
		this.onSelectAgentGroup({ type, userId, groupId }, CAN_REFETCH, SHOULD_UPDATE);
	}

	/**
	 * Constructs formfields and formfieldNames which has to be passed in the filter query form
	 * returns {formFields, formFieldNames}
	*/
	getFilterFormFields() {
		let formFields = this.moduleFields[`changeFormFields`];
		let formFieldNames = this.moduleFields[`changeFormFieldNames`];
		return { formFields, formFieldNames };
	}

	_handleProjectChange(updatedEntity) {
		if (updatedEntity === ENTITY_TYPE.PROJECT_TASK) {
			this.agentGroupParams = { ...this.agentGroupParams, agent_group_tab: 'agent' };
		}
		if (this.selectedEntityType === ENTITY_TYPE.PROJECT_TASK && !this.agentsGroupsService.agents.findBy('id', this.agentGroupParams.user_id) && this.agentGroupParams.user_id !== '0') {
			this.agentGroupParams = { ...this.agentGroupParams, 'user_id': this.currentUser.userId.toString() };
		}
		if (updatedEntity === ENTITY_TYPE.CHANGE && !this.agentsGroupsService.agents.findBy('id', this.agentGroupParams.user_id)) {
			this.agentGroupParams = { ...this.agentGroupParams, 'user_id': this.currentUser.userId.toString() };
			this.selectedView.queryHash = this.selectedView.queryHash.map(query => {
				if (query.condition === 'agent_id') {
					query.value = [this.currentUser.userId];
				}
				return query;
			})
		}
		this.limitFilterHash['agentGroup'] = this.agentGroupParams;
	}

	_calendarExportPayload() {
		let appliedExportFilters = getItilChangeFilters(this.currentAccount).filter(filterType => this.exportModelSchema[filterType]);

		let exportPayload = {
			module: 'itil_changes',
			start_date: this.exportModelSchema.from.toISOString(),
			end_date: this.exportModelSchema.to.toISOString(),
			export_type: ENTITY_TYPE.CHANGE,
			filter: appliedExportFilters.toString(),
			state_filter: 'created_at'
		}

		if(!isObjectEmpty(this.workCalendarService.changeAdvancedQueryParams)){
			exportPayload['advanced_data_hash'] = jsonStringify(this.workCalendarService.changeAdvancedQueryParams);
		} else {
			exportPayload['data_hash'] = jsonStringify(this.workCalendarService.changeQueryParams);
		}

		return exportPayload;

	}

	handleEmptyChoices(additionalDefaultOptions, choices, condition, operator = 'is_in') {
		if (choices.length) {
			additionalDefaultOptions.push({ value: choices, condition, operator, type: 'default' })
		}
	}

	hasAdvancedQueryHash(queryHash) {
    return typeof queryHash === 'object' && !isArray(queryHash) && (Object.prototype.hasOwnProperty.call(queryHash, 'all') || Object.prototype.hasOwnProperty.call(queryHash, 'any'));
	}

	@action
	async setChangeQueryHash(ignoreWorkspace = true, makeCallsForFormFields = true) {
		if (!this.entityTypes.includes(ENTITY_TYPE.CHANGE)) return;
		this.workCalendarService.changeModuleRelatedEntity = { entity: 'itil_changes', value: true };
		let additionalDefaultOptions = [];
		let agentChoices = this._getAgentChoices(ignoreWorkspace);
		let groupChoices = this._getGroupChoices(ignoreWorkspace);
	
		if (makeCallsForFormFields) {
			if (!this.moduleFields['changeFormFields']) {
				let workspaceId = this.isMultiWorkspaceMode ? GLOBAL_WORKSPACE_DISPLAY_ID : PRIMARY_WORKSPACE_DISPLAY_ID;
				this.changeFormFieldsLoadInstance = this.moduleFields.fetchModuleFields.perform('change', false, workspaceId);
				await this.changeFormFieldsLoadInstance;
			}
			this.handleEmptyChoices(additionalDefaultOptions, this._getUnresolvedChangeStatus(), 'status'); // Adds all statuses except closed
		}
	
		this.handleEmptyChoices(additionalDefaultOptions, agentChoices, 'agent_id'); // Adds agents to the query hash
		this.handleEmptyChoices(additionalDefaultOptions, groupChoices, 'group_id'); // Adds groups to the query hash
	
		let queryHash = this.prePopulateQueryHashForChangeFilters(ignoreWorkspace); // Gives queryHash/advQueryHash from Ember page
		let queryHashToGetValuesFrom = [];
	
		const hasAdvancedQueryHashFromEmberRedirection = this.hasAdvancedQueryHash(queryHash);
		const isMatchAnyAdvFilters = hasAdvancedQueryHashFromEmberRedirection && Object.prototype.hasOwnProperty.call(queryHash, 'any');

		if (hasAdvancedQueryHashFromEmberRedirection) {//If advanced filters are present from list page
			if (!isMatchAnyAdvFilters) {//Get the queryHash if match 'ALL' config is there, so we can retrieve agent/group values
				queryHashToGetValuesFrom = queryHash.all;
			}

			this.selectedView.advancedQueryHash = { all: additionalDefaultOptions };
		} else {
			this.selectedView.queryHash = additionalDefaultOptions;
			queryHashToGetValuesFrom = queryHash;
		}

		if (hasAdvancedQueryHashFromEmberRedirection || queryHash.length) {
			if (!isMatchAnyAdvFilters) {
				const filtersToRemove = ['agent_id', 'group_id', 'status'];
				const filteredQueries = (queryHash) => queryHash.filter(query => !filtersToRemove.includes(query.condition));

				let agentQuery = this.getQueryByCondition(queryHashToGetValuesFrom, 'agent_id', true);
				let groupQuery = this.getQueryByCondition(queryHashToGetValuesFrom, 'group_id', true);
				let statusQuery = this.getQueryByCondition(queryHashToGetValuesFrom, 'status', true);

				if (agentQuery || groupQuery || statusQuery) {//This code piece will remove the agent/group/status filters from the default filters
					if(hasAdvancedQueryHashFromEmberRedirection) {
						this.selectedView.advancedQueryHash.all = filteredQueries(this.selectedView.advancedQueryHash.all);
					} else {
						this.selectedView.queryHash = filteredQueries(this.selectedView.queryHash);
					}
				}
			}

			if(hasAdvancedQueryHashFromEmberRedirection) {
				/* 
				//If adv query hash has Match 'Any' filter, then no point in trying to combine default filters with 'any' queryHash
				//If adv query hash has Match 'All' filter, combine default filters and the redirected queryHash
				*/
				this.selectedView.advancedQueryHash = isMatchAnyAdvFilters
							? queryHash
							: { all: [...this.selectedView.advancedQueryHash.all, ...queryHashToGetValuesFrom] };
			} else {
				this.selectedView.queryHash = [...this.selectedView.queryHash, ...queryHash];//combine default filters and the redirected queryHash
			}
		}
	
		if (this.selectedView.advancedQueryHash && !isObjectEmpty(this.selectedView.advancedQueryHash)) {
			this.workCalendarService.updateChangeQueryParams(this.selectedView.advancedQueryHash, true);
		} else {
			this.workCalendarService.updateChangeQueryParams(this.selectedView.queryHash);
		}
	}
	

	@action
	exportCalendarData() {
		let dateFields = ['from', 'to'];
		this.exportErrorFields = A([]);
		dateFields.forEach(field => {
			if (field in this.exportModelSchema && this.exportModelSchema[field]) {
				this.exportErrorFields = A(this.exportErrorFields.without(field));
			}
			else {
				this.exportErrorFields.pushObject(field);
			}
		})

		if (!this.exportErrorFields.length) {
			let exportType = this.exportCalendarOptions.find(option => {
				return option['id'] === this.exportModelSchema.export_type
			})
			let url = exportType['url'];
			if (exportType['id'] === 'pdf') {
				let urlParams = new URLSearchParams(this._calendarExportPayload()).toString();
				window.open(`${url}?${urlParams}`, '_blank');
			} else {
				this.fetch.request(url, {
					method: 'POST',
					body: this._calendarExportPayload()
				}, true).then(res => res.json()).then(data => {
					this.flashMessages.info(data.message);
				});
			}
		}
	}

	@action
	onViewDetails(jsEvent) {
		// check the click on the quick info element
		// .calendar-wrap-event-content - Direct click on calendar card
		// target - Click on 'View Details' from quick info
		// This method will open the edit silder when clicked on calendar card or quick info link, the entity id will be retrieved from 'data-quick-info-view-action'
		let { target } = jsEvent;
		let targetElement = target.querySelector('.calendar-wrap-event-content') ? target.querySelector('.calendar-wrap-event-content') : target;
		if (targetElement.closest('[data-quick-info-view-action]')) {
			let calendarEvent = this.calendar.getEventById(targetElement.closest('[data-quick-info-view-action]').dataset.quickInfoViewAction);
			let payload = Object.assign({}, calendarEvent.extendedProps);
			if (calendarEvent.extendedProps.entityName === ENTITY_TYPE.IT_TASK) {
				payload.id = payload.displayId;
			}
			this.selectedAssignement = payload;
			if (!ITIL_CHANGE_FILTERS.includes(calendarEvent.extendedProps.entityName)) {
				this.showEditAssignmentSlider = true;
			}
		}
	}

	@action
	setTooltipPosition(cardAttribute) {
		const deltaHeight = 10;
		const mouseEvent = this.eventMouseEnterEvent;
		let content = cardAttribute.instance.popper;

		let contentPosition = content.getBoundingClientRect();
		let left = mouseEvent.pageX;
		let top = mouseEvent.pageY;

		// show on left side on right container width not available
		if ((mouseEvent.pageX + QUICK_INFO_CONTENT.MAX_WIDTH) > window.innerWidth) {
			left = mouseEvent.pageX - (contentPosition.width + deltaHeight)
		}

		// show on top,  on botter container doesn't have enough height
		if (mouseEvent.pageY + QUICK_INFO_CONTENT.MAX_HEIGHT > window.innerHeight) {
			top = mouseEvent.pageY - (contentPosition.height + deltaHeight)
		}
		content.style.left = `${left}px`;
		content.style.top = `${top}px`;
	}

	@action
	validateAndInitQueryParams(entityType) {
		let cache = this.calendarCache;
		if (this.currentUser.isAgent) {
			let { user_id, group_id, agent_group_tab, entity_type } = this.router.currentRoute.queryParams;
			entity_type = entityType ? entityType : entity_type;
			user_id = this.convertToSingleSelection(entity_type, user_id);
			group_id = this.convertToSingleSelection(entity_type, group_id);
			user_id = this.workCalendarService.getValidAgentGroupsFromParams(this.agentsGroupsService, user_id, 'agents');
			group_id = this.workCalendarService.getValidAgentGroupsFromParams(this.agentsGroupsService, group_id, 'groups');
			agent_group_tab = this.agentGroupServiceIsLoading ? 'agent' : agent_group_tab;
			this.agentGroupParams = {
				user_id: user_id || this.calendarLocalStorage.get('user_id'),
				group_id: group_id || this.calendarLocalStorage.get('group_id'),
				agent_group_tab: agent_group_tab || this.calendarLocalStorage.get('agent_group_tab')
			}
			entity_type = entity_type || this.calendarLocalStorage.get('work.entity_type');
			this.selectedEntityType = this.entityTypes.indexOf(entity_type) !== -1 ? entity_type : this.entityTypes[0];
		} else {
			this.agentGroupParams = {
				user_id: this.currentUser.userId,
				group_id: null,
				agent_group_tab: 'agent'
			}
			this.selectedEntityType = ENTITY_TYPE.PROJECT_TASK;
			this.selectedLimitEntityType = this.selectedEntityType;
		}
		this.agentGroupParams.agent_group_tab = this.selectedEntityType === ENTITY_TYPE.PROJECT_TASK ? 'agent' : this.agentGroupParams.agent_group_tab;
		this.limitFilterHash['agentGroup'] = this.agentGroupParams;
		this.handlePlottingDateOptions();
		this.args.updateTransitionState({ queryParams: { ...this.agentGroupParams, cache, entity_type: this.selectedEntityType } });
	}

	@action
	calendarData(fetchInfo, successCallback) {
		this.workCalendarService.setLimitCount(0);
		let entityNames = this.selectedEntityType === 'all' ? this.entityTypes : [this.selectedEntityType];
		if (this.selectedChoice === 'due_by' && this.selectedEntityType === 'all') {
			entityNames = entityNames.filter(entity => DUE_DATE_MODULES.includes(entity));
		}
		let agentGroupApiQuery = {
			user_ids: this.agentGroupParams.user_id || this.currentUser.userId
		}
		if (this.agentGroupParams.agent_group_tab === 'group') {
			agentGroupApiQuery = {
				group_ids: this.agentGroupParams.group_id
			}
		}
		let params = {
			...agentGroupApiQuery,
			period: `${this.moment.moment(fetchInfo.start).toISOString()},${this.moment.moment(fetchInfo.end).toISOString()}`,
			scope: UNRESOLVED_ASSIGNMENT,
			entityNames,
			eachEntityAssignmentCB: this.workCalendarService.scheduleEachEntityAssignement
		}
		let viewType = this.calendar ? this.calendar.view.type : null;
		this.workCalendarService.fetchCalendarData.perform(params, viewType).then((result) => {
			this.workCalendarService.setLimitCount(0);
			this.showLimitExceededPopup = result.limitExceeded;
			this.selectedLimitEntityType = this.selectedEntityType;
			this.selectedViewChoice = 'timeGridDay';
			successCallback(this.workCalendarService.transformToFullCalendarObject(result.calendarDatas, this.calendar.view.type === 'dayGridMonth'));
			this.args.updateTransitionState({ queryParams: { cache: null } });
		}).catch(e => {
			if (!didCancel(e)) {
				conditionalLogger.error('Error while running fetchCalendarData task', e);
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		})
	}

	@action
	onChangeEntityType(entityType) {
		if (this.selectedEntityType !== entityType) {
			this.workCalendarService.isSearchServiceDown = false;
			this.validateAndInitQueryParams(entityType);
			this._handleProjectChange(entityType);
			this.setChangeQueryHash();
			this.selectedEntityType = entityType;
			this.selectedLimitEntityType = this.selectedEntityType;
			this.handlePlottingDateOptions();
			this.calendarLocalStorage.set('work.entity_type', entityType);
			this.args.updateTransitionState({ queryParams: { ...this.agentGroupParams, entity_type: this.selectedEntityType } });
		}
	}

	@action
	handlePlottingDateOptions() {
		// When workload management is enabled 
		// Tickets, Tasks, Problems > Planned Dates, Due Date
		// Changes, Releases, Project Tasks > Planned Dates
		// All > Planned Dates, Due Date
		if (this.workloadService.isWorkloadEnabled) {
			if (!this.dueDateModules.includes(this.selectedEntityType)) {
				this.selectedChoice = 'planned_end_date';
			}
			if (this.selectedEntityType === ENTITY_TYPE.task || this.selectedEntityType === ENTITY_TYPE.PROJECT_TASK) {
				this.selectedChoice = 'due_by'
			}
		}
		else {
			// When workload management is disabled
			// Tickets, Tasks, Problems:  Due Date
			// Changes, Releases: Planned Dates
			// Project Tasks: Planned Dates
			let dueDateModulesWithDisabled = DUE_DATE_MODULES.filter(item => item !== ENTITY_TYPE.PROJECT_TASK)
			if (dueDateModulesWithDisabled.includes(this.selectedEntityType)) {
				this.selectedChoice = 'due_by';
			}
			else {
				this.selectedChoice = 'planned_end_date';
			}
		}
		this.workCalendarService.setPlotType(this.selectedChoice);
	}

	@action
	onSelectAgentGroup({ type, userId, groupId }, canRefetch = true, shouldUpdate = true) {
		this.agentGroupParams = {
			agent_group_tab: type,
			user_id: userId,
			group_id: groupId
		};
		let queryHashToGetValuesFrom = [];
		const advancedQueryHash = this.selectedView.advancedQueryHash?.['all'];
		if(advancedQueryHash?.length > 0) {
			queryHashToGetValuesFrom = advancedQueryHash;
		} else {
			queryHashToGetValuesFrom = this.selectedView.queryHash;
		}

		if (shouldUpdate) {
			if (type === 'agent') {
				let responderHash = this.getQueryByCondition(queryHashToGetValuesFrom, 'agent_id');
				if (responderHash) {
					responderHash.value = [userId];
				} else {
					queryHashToGetValuesFrom.push({value:[userId], condition:"agent_id", operator:"is_in",type:"default"});
				}
			}
			else {
				let groupHash = this.getQueryByCondition(queryHashToGetValuesFrom, 'group_id');
				if (this.selectedEntityType === ENTITY_TYPE.CHANGE && groupId === UNASSIGNED_GROUP) {
					groupId = [UNASSIGNED_GROUP];
				}
				else {
					groupId = [groupId];
				}

				if (groupHash) {
					groupHash.value = groupId;
				} 
				else {
					queryHashToGetValuesFrom.push({value:groupId, condition:"group_id", operator:"is_in",type:"default"});
				}
			}

			if(advancedQueryHash?.length > 0) {
				this.selectedView.advancedQueryHash['all'] = [...queryHashToGetValuesFrom];
			} else {
				this.selectedView.queryHash = [...queryHashToGetValuesFrom];
			}

			/*
				In order for the agent/group dropdown changes to be reflected in the filter pane when the filter pane already doesn't have agent/group conditions, 
				we need to push the updated query_hash/advanced_query_hash to store. 
				filter components will peek record the dummy filter-view in change calendar page on view change and get the updated value
			*/
			this.store.push({
				data: {
					type: 'change-filter',
					id: this.selectedView.id,
					attributes: {
						queryHash: this.selectedView.queryHash, // Ensure all attributes are passed
						advancedQueryHash: this.selectedView.advancedQueryHash
					}
				}
			});

			/*
				Re-initialize to reflect in the view change of filter components.
				filter components will peek record the dummy filter-view in change calendar page.
			*/
			// eslint-disable-next-line no-self-assign
			this.selectedView = this.selectedView;

		}

		this.limitFilterHash['agentGroup'] = this.agentGroupParams;
		this.calendarLocalStorage.setProperties(this.agentGroupParams);
		this.updateTransition(this.agentGroupParams, canRefetch);
	}

	@action
	closeEditSlider() {
		this.selectedAssignement = null;
		this.showEditAssignmentSlider = false;
	}

	@action
	applyQueries(queryHash, fromAdvancedViewQueryComp) {
		if(fromAdvancedViewQueryComp) {
			this.selectedView.advancedQueryHash = queryHash;
		} else {
			this.selectedView.queryHash = queryHash;
		}
		getItilChangeFilters(this.currentAccount).forEach(entity => {
			let relatedEntitySelected = !!this.workCalendarService.changeModuleRelatedEntitiesSchema[entity];
			set(this.exportModelSchema, entity, relatedEntitySelected);
		})

		this.workCalendarService.updateChangeQueryParams(queryHash, fromAdvancedViewQueryComp);
		this.handleFilterUpdate();
	}

	@action
	closeExportSlider() {
		this.exportModalState = false;
	}

	@action
	updateExportForm(model, property, value) {
		set(model, property, value);
	}

	@action
	refreshCalendarData() {
		this.calendar.refetchEvents();
	}

	@action
	shouldShowFormForLimit() {
		return this.selectedEntityType === 'all' || this.calendar.view.type !== 'timeGridDay';
	}

	@action
	selectPlottingType(choice) {
		this.selectedChoice = choice.id;
		this.workCalendarService.setPlotType(choice.id);
		this.calendar.refetchEvents();
	}

	@action
	setLimitFilter(payload) {
		let viewChoices = A(VIEW_OPTIONS).mapBy('id');
		if ('id' in payload && !viewChoices.includes(payload.id)) {
			this.limitFilterHash['view'] = payload.id;
		}
		else if ('type' in payload) {
			this.limitFilterHash['agentGroup'] = payload;
		}
		else {
			this.selectedViewChoice = payload.id;
		}
	}

	@action
	setPMRequesters(searchResult) {
		this.pmRequestersResult = searchResult;
	}

	@action
	applyLimitFilters() {
		this.limitFilterHash['type'] = this.selectedLimitEntityType;
		this.limitFilterHash['view'] = this.selectedViewChoice;
		this.selectedEntityType = this.selectedLimitEntityType;
		this.handlePlottingDateOptions();
		let SHOULD_REFETCH = false;
		let SHOULD_UPDATE = false;
		/* eslint-disable no-unused-vars */
		for (let key in this.limitFilterHash['agentGroup']) {
			set(this.limitFilterHash['agentGroup'], underscore(key), this.limitFilterHash['agentGroup'][key]);
		}
		let agentGroupType = this.limitFilterHash['agentGroup']['type'] ? this.limitFilterHash['agentGroup']['type'] : this.limitFilterHash['agentGroup']['agent_group_tab'];
		this.agentGroupParams = {
			agent_group_tab: agentGroupType,
			user_id: this.limitFilterHash['agentGroup']['user_id'],
			group_id: this.limitFilterHash['agentGroup']['group_id']
		};
		this.handleChangeEntity();
		this.onSelectAgentGroup({ type: agentGroupType, userId: this.limitFilterHash['agentGroup']['user_id'], groupId: this.limitFilterHash['agentGroup']['group_id'] }, SHOULD_REFETCH, SHOULD_UPDATE);
		this.setCurrentView(this.selectedViewChoice);
		this.showLimitExceededPopup = false;
		this.selectedViewChoice = 'timeGridDay';
	}

	// Handle ESM impacts
	@action
	updateCallback(queryHash) {
		this.selectedView.queryHash = queryHash;
		let workspaceField = this.getQueryByCondition(queryHash, 'workspace_id');
		if (workspaceField && +workspaceField.value !== this.currentWorkspaceId) {
			this.setChangeQueryHash(false);
			this.selectedView.queryHash.push(workspaceField);
			this.currentWorkspaceId = +workspaceField.value;
		}
	}

	/**
	 * Overriding view query form reset functionality, to match the reset functionaltiy, since we are passing customFormSchema reset behaviour is deviated from the ember pattern, hence we are overriding it.
	*/
	@action
	discardCallback() {
		let additionalDefaultOptions = [];
		this.handleEmptyChoices(additionalDefaultOptions, this._getUnresolvedChangeStatus(), 'status');
		this.handleEmptyChoices(additionalDefaultOptions, [this.currentUser.userId.toString()], 'agent_id');
		
		this.selectedView.queryHash = [DEFAULT_CREATED_AT_COND, ...additionalDefaultOptions];

		/*
			Ensure the store cached version is updated 
			-> Cannot save because there is no filter in db as such
			-> Once updated the onViewChange in viewqueryform/component.js will peek and take the updated record
		*/
		let changeCalendarFilterRecord = this.store.peekRecord('change-filter', this.selectedView.id);
		changeCalendarFilterRecord.queryHash = this.selectedView.queryHash;
		changeCalendarFilterRecord.advancedQueryHash = this.selectedView.advancedQueryHash;

		// eslint-disable-next-line no-self-assign
		this.selectedView = this.selectedView;//Re-initialise to reflect in the view change

		this.applyQueries(this.selectedView.queryHash);
		let applyFilterBtn = document.querySelector('.module-view-query-form-submit');
		applyFilterBtn && applyFilterBtn.classList.toggle('disabled', true);
	}

	@(task(function* () {
		yield this.fetch.request(this.moduleConfig.API.associationFields)
		.then((results) => {
			this.associationEntitiesFormFields = results;
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})
	}).restartable())
	fetchAssociationEntitiesFormFields;

}
