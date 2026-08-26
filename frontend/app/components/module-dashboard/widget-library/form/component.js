import Component from '@glimmer/component';
import { getWidgetType, getModuleData, MODULE_TYPE_DATA, SCORE_CARD_COLOR_CLASS_NAMES, WIDGET_LIBRARY, WIDGET_TYPES, TASK_DEFAULT_FIELD } from 'freshservice/constants/dashboard/widget-library';
import { WIDGET_CONFIG } from 'freshservice/constants/dashboard/widget-config';
import { get, set, setProperties, action } from '@ember/object';
import { next } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { A as emberArray } from '@ember/array';
import { later } from '@ember/runloop';
import { reads } from 'macro-decorators';
import { isEqual } from '@ember/utils';
import decamelizeJson from 'freshservice/utils/decamelize-json';
import translatePaths from 'freshservice/utils/translate-path-value';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { transformFilters, transformCategoryOptions } from 'freshservice/utils/dashboard/custom-widget-transformer';

const CHANGES = '2';
const PROBLEM = '3';
const RELEASES = '4';
const TASKS = '5';
const JOURNEYS = '9';
const MY_TASKS = ['mytasks', 'my_tasks'];

const DASHBORD_DEFAULT_URL = 'dashboards/default';
const MODULE_OVERRIDE_CONFIG = {
	[JOURNEYS]: 'esm_jr_activity_dashboard'	// replace with boolean true when feature is enabled and cleaned up.
};

export default class FormComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service workspaces;

	@reads('currentUser.userData') userData;
	@reads('args.selectedWidget') selectedWidget;
	@reads('args.selectedWidget.moduleType') moduleType;
	@reads('args.dashboard') dashboard;

	@tracked labelFilterId = null;
	@tracked filterName = null;
	@tracked subFilterName = null;
	@tracked categoryName = null;
	@tracked groupName = null;
	@tracked isModuleTypeDirty = false
	@tracked widgetDropdownValues = {};
	scoreCardColorsList = translatePaths(SCORE_CARD_COLOR_CLASS_NAMES, this.intl);
	esWidgetsType = [0, 1, 5];
	lastModelId = null;
	filterWorkspaceIdMap = {};
	TASK_DEFAULT_FIELD_VALUE = TASK_DEFAULT_FIELD(this.intl);
	didChangeActionCompleted = false;

	get widgetConfigHash() {
		return WIDGET_CONFIG[this.currConstantWidget.name].fields;
	}

	get moduleTypeString() {
		return String(this.moduleType);
	}

	get overrideWidgetForModule() {
		const flag = MODULE_OVERRIDE_CONFIG[this.moduleTypeString];
		return typeof flag === 'string' ? this.currentAccount.hasTempFeature(flag) : !!flag;
	}

	get shouldGroupFilterOptions() {
		return this.overrideWidgetForModule;
	}

	get useWorkspaceSpecificFilterOptions() {
		return !this.shouldGroupFilterOptions && this.currentAccount.isMultiWorkspaceMode;
	}

	get widgetFields() {
		let currFields = emberArray(this.widgetConfigHash);
		if(this.shouldGroupFilterOptions) {
			currFields.forEach(field => {
				if(field.name === 'configData.filterId') {
					field.fieldOptions = {
						hasGroupOptions: true
					};
				}
			});
		}
		return currFields.rejectBy('isActive', false);
	}

	@action
	getComputedFieldProps(field) {
		if (this.useWorkspaceSpecificFilterOptions) {
			return {
				fieldOptions: { hasGroupOptions: true },
				selectedItemComponent: field.selectedItemComponent || 'ui-components/dropdown/with-workspace/selected-option',
				optionsComponent: field.optionsComponent || 'ui-components/dropdown/workspace/group-option'
			};
		}
		return {
			fieldOptions: field.fieldOptions,
			selectedItemComponent: field.selectedItemComponent,
			optionsComponent: field.optionsComponent
		};
	}

	get currConstantWidget() {
		return getWidgetType(this.args.selectedWidget.type);
	}

	get currModuleTypeName() {
		let moduleName = getModuleData(this.selectedWidget.moduleType).name;
		if (moduleName.includes('fs.dashboard')) {
			return this.intl.t(moduleName);
		}

		return moduleName;
	}

	get isTasksSearchEnabled() {
		return this.currentAccount.hasTempFeature('itsm_task_search');
	}

	get firstWidgetFilterId(){
		const filters = this.widgetDropdownValues.filters;
		const firstFilterId = (filters[0].options ? filters[0].options[0].id : filters[0].id);

		if(this.params.type === 'scorecard' && this.params.module_type === TASKS) {
			//Under task module, we need to show my tasks filter by default
			const myTasksFilterId = filters[0].options ? filters[0].options : filters;
			return myTasksFilterId.find(filter => MY_TASKS.includes(filter.id))?.id;
		} else {
			return firstFilterId
		}
	}

	get isTaskInBarChartOrDonutChart() {
		return this.isTasksSearchEnabled && [WIDGET_TYPES.barChart, WIDGET_TYPES.donutChart].includes(this.args.selectedWidget.type) && isEqual(parseInt(this.args.selectedWidget.moduleType), parseInt(TASKS));
	}

	get hasJourneyDashboardAccess() {
		return this.userData.privileges.includes('view_journey_requests')
	}

	/**
	* @private
	*
	* The moduleTypeData has "Tasks" as a one of the option in the options dropdown.
	*	For the barchart and piechart, the "Task" options should not be rendered.
	* So, here checked the type of widget in order to remove the "Task" option
	* for the appropriate widgets.
	*
	**/

	get moduleTypeData() {
		let { barChart, donutChart } = WIDGET_TYPES,
		moduleData = emberArray(MODULE_TYPE_DATA),
		itilModulesFeature = this.currentAccount.hasFeature('itil_modules'),
		itilModulesList = [CHANGES, PROBLEM, RELEASES],
		userData = this.currentUser.userData,
		hasOnboardingAccess = userData.privileges.includes('view_all_onboarding_requests') || userData.is_onboarding_initiator,
		hasOffboardingAccess = userData.privileges.includes('view_all_offboarding_requests') || userData.is_offboarding_initiator,
		userScope = userData.scopes.map(val => val.split('_').pop());
		userScope = [...new Set(userScope)].join(' ');
		// TODO:: Need to optimize the below code
		moduleData = moduleData.filter(({ id, untranslatedName }) => {
		 return id === TASKS || 
		 userScope.includes(untranslatedName.toLowerCase()) || 
		 (id === "7" && hasOnboardingAccess) || 
		 (id === "8" && hasOffboardingAccess) || 
		 (id === "9" && this.hasJourneyDashboardAccess)
		})

		if ([barChart, donutChart].includes(this.args.selectedWidget.type)) {
			return this.isTasksSearchEnabled ? moduleData : moduleData.filter(item => item.id !== TASKS);
		} else if (!itilModulesFeature) {
			return moduleData.filter(item => !itilModulesList.includes(item.id));
		} else {
			return moduleData;
		}
	}

	get params() {
		return {
			'module_type': this.args.selectedWidget.moduleType,
			'type': this.currConstantWidget.paramName || this.currConstantWidget.name
		};
	}

	/**
	**
	* 	This will construct the filter params for fetchFiltreData api
	*	Below are the params for different widget types
	*
	*	scorecard(0) - type, moduleType, filterId, subfilterId
	*	barchart(1), piechart(5) - type, moduleType, filterId, category
	*	leaderboard(2), achievement(3) - type
	*	sla(7), avg_first_response(8), avg_resolution(9) - type, group, duration
	*
	**/

	get filterParams() {

		let widgetType = this.currConstantWidget.name;
		let widget = WIDGET_LIBRARY.find(widget => widget.name === widgetType);
		let widgetFiltreParams = widget.filterParams;
		let result = {}

		for(var param in widgetFiltreParams) {
			if (param === 'type' || param === 'duration') {
				result[param] = widgetFiltreParams[param];
			}
			else {
				result[param] = this.args.selectedWidget.get(`${widgetFiltreParams[param]}`)
			}
		}
		return result;
	}
	get configData() {
		return this.args.selectedWidget.configData;
	}

	get allWorkspace() {
		const allWorkspace = { ...ALL_WORKSPACES_OPTION}
		if(this.currentAccount.hasTempFeature('msp_ws_multi_select')) {
			allWorkspace.name = 'fs.common.for_multi_workspaces';
		}
		translatePaths(allWorkspace, this.intl);
		return allWorkspace;
	}
  
	/**
	* @private
	*
	* The task operation is to fetch scorecard count and module_url
	* based on 'moduleType', 'filterId' and 'subFilterId'.
	*
	* count - will be shown in the scorecard
	* module_url - used to navigate to module views based on fliter applied
	*
	* The url endpoint is misleading. This is for widget data preview.
	**/

	@(task(function* () {
		let decamelizedfilterParams = decamelizeJson(this.filterParams, true);
		let dashboardId = (this.args.dashboard.id && !this.args.isDefaultDashboard) ? `dashboards/${this.args.dashboard.id}` : DASHBORD_DEFAULT_URL;
		let filterDataURL = `${dashboardId}/fetch_filter_data?${this.encodeQueryData(decamelizedfilterParams)}`;
		let response = yield this.fetch.request(filterDataURL, {}).catch((error) => {
			if(error.message === 'invalid_values' && decamelizedfilterParams['type'] === 'agent_availability') {
				this.flashMessages.danger(this.intl.t('fs.errors.agent_availability_inaccessible'));
			}else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		});
		this.args.selectedWidget.widgetData = response.preview_data;

	}).drop()) fetchFilterData;

	/**
	* @private
	*
	* The task operation is for derving the API call. Here, the responses are
	*	iterated to assign the object "id" values to string format. Since, the
	* Form-for dropdown fields will render the value when the "id" is in
	* string format.
	*
	* The url endpoint is misleading. This is for fetch filter data.
	**/

	@(task(function* (initialValue) {
		let params = decamelizeJson(this.params, true);
		let dashboardId = (this.args.dashboard.id && !this.args.isDefaultDashboard) ? `dashboards/${this.args.dashboard.id}` : DASHBORD_DEFAULT_URL;
		let fetchURL = `${dashboardId}/widget_data_preview?${this.encodeQueryData(params)}`;
		let response = yield this.fetch.request(fetchURL, {}).then(async(widgetResponse) => {
			if(this.isTaskInBarChartOrDonutChart){
				const categoryValue = await this.fetchTaskSubFilterValues(initialValue, widgetResponse);
				widgetResponse.category = categoryValue;
			}
			return widgetResponse;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		// Here the ID's are changed to string, since the formserv findby is dependent on the string ID.
		Object.values(response).forEach((arr) => {
			if (arr && arr.length) {
				arr.forEach((item) => {
					if (Object.prototype.hasOwnProperty.call(item, "id")) {
						item.id = item.id.toString();
					} else {
						item.value = item.value.toString();
					}
					/* eslint-enable no-prototype-builtins */
				})
			}
		});

		this.widgetDropdownValues = { ...this.widgetDropdownValues, ...response };
		this.widgetCategoryOptions = response.category;

		if (response.filters?.length) {
			if (this.overrideWidgetForModule) {
				this.widgetFilterChoices = emberArray(response.filters);
				this.widgetDropdownValues.filters = transformFilters(response.filters, this.moduleTypeString, this.intl);
			} else if (this.currentAccount.isMultiWorkspaceMode) {
				this.widgetFilterChoices = emberArray(response.filters);
				let allWsFilters = [], localWsFilters = {};
				response.filters.forEach(({id, name, workspace_meta: workspace, ...others}) => {
					if (workspace?.name && workspace.display_id !== GLOBAL_WORKSPACE_DISPLAY_ID) {
						if (!localWsFilters[workspace.name]) {
							localWsFilters[workspace.name] = { groupName: workspace.name, workspace, options: [] };
						}
						localWsFilters[workspace.name].options.push({ id, name, default: others.default, workspace });
						this.filterWorkspaceIdMap[id] = workspace.display_id;
					} else {
						allWsFilters.push({ id, name, default: others.default });
					}
				});
				this.widgetDropdownValues.filters = [{
					groupName: this.allWorkspace.name,
					workspace: this.allWorkspace,
					options: allWsFilters
				}, ...Object.values(localWsFilters)];
			}
		}
		
	}).drop()) fetchWidgetDropdownData;

	encodeQueryData(data) {
		const ret = [];
		/* eslint-disable no-unused-vars */
		for (let d in data) {
			let value = data[d];
			if (value && typeof value === 'object') {
				value = JSON.stringify(value);
			}
			ret.push(`${encodeURIComponent(d)}=${encodeURIComponent(value)}`);
		}
		/* eslint-enable no-unused-vars */
		if (this.workspace_id) {
			ret.push(`workspace_id=${this.workspace_id}`);
		}
		return ret.join('&');
	}

	setWorkspaceData() {
		let currentWidgetWorkspaceId = this.args.selectedWidget.configData?.workspaceId && ''+this.args.selectedWidget.configData?.workspaceId;
		if (this.args.selectedWidget.type === WIDGET_TYPES['barChart']) {
			this.workspace_id = this.filterWorkspaceIdMap[this.args.selectedWidget.configData?.filterId] || GLOBAL_WORKSPACE_DISPLAY_ID;
			return;
		}
		this.currentAccount.isMultiWorkspaceMode &&
		set(this.widgetDropdownValues, 'workspaces', this.getWorkspaceOptionsFor(this.selectedWidget.type, currentWidgetWorkspaceId));

		// current widget wsid (edit case) or primary wsid (single ws case) or first wsid in the availalbe workspace array
		this.workspace_id = currentWidgetWorkspaceId 
													|| this.currentAccount.isSingleWsMode && this.workspaces.primaryWorkspace.id
													|| this.widgetDropdownValues.workspaces?.length && this.widgetDropdownValues.workspaces[0].id;
	}

	getWorkspaceOptionsFor(type, currentWidgetWorkspaceId) {

		let widgetExistsForWorkspaceIds = [];
		let i = 0;

		this.args.widgets.forEach(widget => {
			if(widget.type === type && widget.configData?.workspaceId) {
				widgetExistsForWorkspaceIds[i++] = `${widget.configData.workspaceId}`;
			}
		});

		// Array of workspaces for which widget is not available (with current widget wsid (edit case))
		return (widgetExistsForWorkspaceIds.length || currentWidgetWorkspaceId)
			&& this.workspaces.getCurrentUserWorkspaces(false).filter(workspace => !widgetExistsForWorkspaceIds.includes(workspace.id) || currentWidgetWorkspaceId === workspace.id)
			|| this.workspaces.getCurrentUserWorkspaces(false);
	}

	/**
	** @private
	** @param {object} model
	** @param {string} property
	** @param {*} value
	*
	* The updateWidgetLabel has series of conditions to identify the type of
	* widget(i.e, scorecard, chart, groups). Based on the field propertyname
	* the values are sorted and stored in the tracked variables.
	*
	* For example, the scorecard is in the "Tasks" moduleType, which represents
	* two fields "Tickets view" and "Due by". Based on the two dependency fields,
	* have to update the label for the scorecard.
	* i.e
	* ------------------------
	* Tickets view: My Tasks
	* Due by:  Due Today
	* ------------------------
	*
	* Based on the above fields, the label would be
	* ------------------------------------
	* Widget Label: My Tasks - Due Today
	* ------------------------------------
	*
	* If the "Due by" field is get updated to a new value "Overdue". The label field of
	* due_by value should be changed, i.e., without changing the "My Tasks" text,
	* change the "Due Today" text to new text.
	* ------------------------------------
	* Widget Label: My Tasks - Overdue
	* ------------------------------------
	*
	* To achieve this, we have series of conditions. For instance, the "due_by"
	* field alone get updated to a new value. The below update action will call
	* this function with the updated value for the due_by field. In order to
	* update the "due_by" field, we have to consider the "tickets view" field
	* value also, since the label field has "ticket view" value.
	* it would be like `${ticket-view value} - ${due-by value}`. The update action
	* will give only the "id" for the updated object. We have to find the matching
	* "id" from the API call response.
	*
	**
	**/

	updateWidgetLabel(model, property, value) {
		let currentLabel = '';
		let { scoreCard, barChart, donutChart, agentAvailability, sla, avgResolution, avgFirstResponse} = WIDGET_TYPES;

		if (isEqual(model.type, scoreCard)) {
			// Under tasks module, only for my tasks, we have due_by field, for my tasks this method calls twice once for filterId and once for subFilterId
			//if we doesn't have this or check property === 'configData.subFilterId', label is updated by showing only filtername for my tasks.
			if (isEqual(parseInt(model.moduleType), parseInt(TASKS)) && ((property === 'configData.filterId' && MY_TASKS[1] === value) || property === 'configData.subFilterId')) {
				currentLabel = `${this.filterName} - ${this.subFilterName}`;
			} else {
				currentLabel = this.filterName;
			}

		} else if ([barChart, donutChart].includes(model.type)) {
			currentLabel = `${this.filterName} ${this.intl.t('fs.common.by')} ${this.subFilterName}`;
		} else if ([sla, avgResolution, avgFirstResponse].includes(model.type)) {
			currentLabel = `${this.intl.t(this.currConstantWidget.title)} - ${this.filterName}`;
		} else if (isEqual(model.type, agentAvailability)) {
			currentLabel = this.filterName;
		} else if (isEqual(model.type)) {
			currentLabel = this.intl.t(this.currConstantWidget.title)
		}
		// Avoid direct mutation during render/computation
		next(() => {
			this.configData.label = currentLabel ? currentLabel.substring(0, 50) : '';
		});
	}

	/**
	** @private
	** @param {object} model
	** @param {string} property
	** @param {string | number} value
	** @param {object} subFilter from the widget-config constant file.
	*
	* The Score card widget has task module, for that dependency fields will be
	* "ticket-view" and "due_by". The "due_by" should be rendered when the
	* moduleType field has "Tasks" module value.
	*
	* Initially, the fields are rendered without "due_by" field with the help of
	* boolean value. If the "task" module has selected, the below function
	* get called and rendered the "due_by" field. The same way, for the other
	* moduleTypes, the "due_by" field will be changed to inactive state.
	*
	**/

	toggleScoreCardSubFilter(model, property, value, subFilter) {
		let isActive = false;
		
		//Only for My Tasks filter, we need to show Dueby field
		if (this.isTasksSearchEnabled && MY_TASKS[1] === value || (!this.isTasksSearchEnabled && parseInt(get(model, property)) === parseInt(TASKS)) ) {
			isActive = true;
		}

		later(()=> {
			set(subFilter, 'isActive', isActive);
		});
	}

	initialWidgetConfig(currentWidget) {
		let { scoreCard, barChart, donutChart, agentAvailability, sla, avgResolution, avgFirstResponse} = WIDGET_TYPES;

		this.configData.filterId = this.configData.filterId ? this.configData.filterId : (this.widgetDropdownValues.filters ? this.firstWidgetFilterId : null);

		if (isEqual(currentWidget.type, scoreCard) && isEqual(currentWidget.moduleType, TASKS)) {
			this.configData.subFilterId = this.configData.subFilterId ? this.configData.subFilterId : this.widgetDropdownValues.sub_filters[0].id;
		} else if ([barChart, donutChart].includes(currentWidget.type)) {
			this.configData.category = this.configData.category ? this.configData.category : this.widgetDropdownValues.category[0].value;
		} else if ([sla, avgResolution, avgFirstResponse, agentAvailability].includes(currentWidget.type)) {
			this.configData.group = this.configData.group ? this.configData.group : this.widgetDropdownValues.groups[0].value;
		}

		if(this.workspace_id) {
			set(this.configData, 'workspaceId', this.workspace_id);
		}
	}

	/**
	 * The didInsert action will run on the initial part of component rendering.
	 * The action is used to help to findout the widget field has values. If field
	 * doesn't have any values, it will get the firstObject value from the dropdown options.
	 */

	@action
	didInsert() {
		let moduleData = emberArray(MODULE_TYPE_DATA);
		moduleData.forEach(data => {
			if (data.name.includes('fs.modules')) {
				data.name = this.intl.t(data.name);
			}
		});

		this.fetchWidgetDropdownData.perform().then(() => {
			this.setWorkspaceData();
			let currentWidget = this.args.selectedWidget;
			let { leaderBoard, achievements, approval} = WIDGET_TYPES;

			if (currentWidget.widgetData && currentWidget.widgetData.error) {
				this.initialWidgetConfig(currentWidget);
				this.configData.filterId = this.widgetDropdownValues.filters ? this.firstWidgetFilterId : null;
				currentWidget.active = true;
			} else {
				this.initialWidgetConfig(currentWidget);
			}
			if (!currentWidget.configData?.label && [leaderBoard, achievements, approval].includes(currentWidget.type)) {
				this.configData.label = this.intl.t(this.currConstantWidget.title);
			}

			this.fetchFilterData.perform();
		});
	}

	@action
	didChange() {
		let currentWidget = this.args.selectedWidget;
		this.filterName = null;
		this.subFilterName = null;

		this.setWorkspaceData();

		if (currentWidget.widgetData && currentWidget.widgetData.error) {
			this.didInsert();
		} else {
			//During the didChange action, initially it will try to fetch the category with previous selected options which created issue for fetchFilterData API call
			//To avoid this issue, after fetching updated options, we are calling fetchFilterData API call
			if(this.isTasksSearchEnabled && [WIDGET_TYPES.barChart, WIDGET_TYPES.donutChart].includes(currentWidget.type)) {
				this.fetchWidgetDropdownData.perform().then(() => {
					this.didChangeActionCompleted = true;
				});
			} else {
				this.fetchWidgetDropdownData.perform()
				this.fetchFilterData.perform();
			}
		}
	}

	/**
	 * Retrieves the sub-filter name and value based on the provided property, options, and value.
	 *
	 * @param {Object} params - The parameters object.
	 * @param {string} params.property - The property name to determine the key for searching.
	 * @param {Object} params.options - The options object containing possible values.
	 * @param {Array} [params.options.options] - The array of option objects.
	 * @param {Array} [params.options.dependentOptions] - The array of dependent option objects.
	 * @param {*} [params.options.fieldValue] - The current field value.
	 * @param {*} params.value - The value to search for in the options.
	 * @returns {Object} An object containing:
	 *   - {string|null} subFilterName: The name of the matched sub-filter, or the first option's name if not found.
	 *   - {*} subFilterValue: The value of the matched sub-filter, or the first option's value if not found.
	 *   - {boolean} resetValue: Indicates if the value was reset due to no match.
	 */
	getSubFilterValues({ property, options , value }) {
		let findByKeyValue = (property.includes('category')) ? 'value' : 'id';
		let fieldOptions = options.options || options.dependentOptions || [];
		let fieldValue = options.fieldValue || value;

		let subFilter = fieldOptions.findBy(findByKeyValue, fieldValue);
		if (fieldOptions.length === 0) {
			return { subFilterName: null, subFilterValue: fieldValue, resetValue: false };
		}
		let subFilterName = subFilter ? subFilter.name : null;
		const resetValue = !subFilterName;
		if (!subFilterName){
			subFilterName = fieldOptions[0]?.name;
			fieldValue = fieldOptions[0]?.value;
		}
		return { subFilterName, subFilterValue: fieldValue, resetValue };
	}

	/**
	 * @private
	 *
	 * The getFieldValue function is used to get the field values with the
	 * help of form-for update action. There will be two filter fields which
	 * are mapped to fiter and subFilter tracked properties. The tracked
	 * properties is used to implement the widget label.
	 */

	getFieldValue(model, property, value, dropdown) {
		let fieldOptions = dropdown.options || dropdown.dependentOptions;
		let fieldValue = dropdown.fieldValue || value;
		let { scoreCard, barChart, donutChart} = WIDGET_TYPES;

		if (!(property.includes("subFilter") || property.includes('category'))) {
			if ((this.currentAccount.isMultiWorkspaceMode || this.shouldGroupFilterOptions) && property === 'configData.filterId'){
				fieldOptions = this.widgetFilterChoices || fieldOptions;
			}
			let findByKeyValue = ([scoreCard, barChart, donutChart].includes(model.type)) ? 'id' : 'value';
			let filterData = (fieldValue && !model.active) ? fieldOptions[0] : fieldOptions?.findBy?.(findByKeyValue, fieldValue);
			this.filterName = filterData ? filterData.name : null;
			this.selectedFieldFilter = filterData;
		}
		//Updating label only filterName is present in dropdownoptions for barchart and donutchart widgets
		const shouldUpdateLabel = this.isTasksSearchEnabled && [barChart, donutChart].includes(model.type) ? this.filterName && this.filterName === this.selectedFieldFilter?.name : model.isNew

		if (((this.filterName || this.subFilterName) && shouldUpdateLabel) ||
				((this.filterName || this.subFilterName) && !isEqual(get(model, property), value)) ||
				((this.filterName || this.subFilterName) && this.isModuleTypeDirty)) {
			this.updateWidgetLabel(model, property, value);
		}

		if (isEqual(property, "configData.filterId")) {
			this.labelFilterId = get(model, property);
			this.lastSubFilterId = this.subFilterName;
			this.lastModelId = model.id;
		}
	}

	async fetchTaskSubFilterValues(initialValue, widgetData) {
		const dashboardId = (this.args.dashboard.id && !this.args.isDefaultDashboard) ? `dashboards/${this.args.dashboard.id}` : DASHBORD_DEFAULT_URL;
		const filterId = initialValue ? widgetData?.filters?.[0]?.id : this.configData.filterId;
		const fetchURL = `${dashboardId}/fetch_task_parent_module_data?&filter_id=${filterId}`;
		const categoryValue = [...this.TASK_DEFAULT_FIELD_VALUE];

		await this.fetch.request(fetchURL, {}).then((response) => {
			// Assigning the field values based on the task view(eg. TPCR task fields)
			categoryValue.push(...response.category);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		return categoryValue;
	}

	/**
	** @private
	** @param {object} model
	** @param {string} property
	** @param {*} value
	*
	* The update action has some series of conditions. In dashboard, there are
	* (n) number of widgets. Each widgets has some dependency fields.
	* For 'scorecard' and 'chart' widgets, the first field is moduleType. if any
	* option is clicked from the moduleType, 'widget_data_preview' API call will
	* be triggered. Based on that, "fiterId/subFilterId/category" fields will be
	* rendered.
	*
	* Hence, the moduleType(property === 'moduleType') condition is created to
	* initiate a API whenever the value changes. Once the moduleType value is changed,
	* based on that dependency field values also should be changed. So, here the
	* dependency fields are assigned to the newly fetched values. The "model.type"
	* conditions denotes the type of widgets, so that the newly fetched values
	* easily identify the appropriate fields to get assigned.
	*
	* The updateWidgetLabel function is used to get update the label dynamically
	* based on the dependency field values.
	*
	**
	**/
	@action
	async update(model, property, value, options) {
		const subFilter = this.widgetConfigHash.findBy('fieldName', 'subFilter');
		const { scoreCard, barChart, donutChart} = WIDGET_TYPES;

		if (property === 'moduleType') {
			if (get(model, property) !== value) {
				set(model, property, value);
				this.isModuleTypeDirty = true;
				this.fetchWidgetDropdownData.perform(value).then(() => {
					this.configData.filterId = this.firstWidgetFilterId;
					if (isEqual(model.type, scoreCard) && isEqual(parseInt(model.moduleType), parseInt(TASKS))) {
						this.configData.subFilterId = this.widgetDropdownValues.sub_filters[0].id;
					//Once itsm_task_search flag is enabled to all customers, we need the first condition to be removed
					} else if (isEqual(model.type, barChart), isEqual(model.type, donutChart) || (this.isTasksSearchEnabled && [barChart, donutChart].includes(model.type))) {
						this.configData.category = this.widgetDropdownValues.category[0].value;
					}

					// clear subModuleType and options when moduleType is changed. 
					// right before fetchFilterData to ensure /fetch_filter_data API call with updated filterParams.
					setProperties(model, {
						'configData.subModuleType': null,
						'configData.options': null
					});
					this.fetchFilterData.perform();
				});
			}
		}

		if(this.isTasksSearchEnabled && model.type === scoreCard && property === 'configData.filterId') {
			//For already saved widgets, we have mytasks value only, after flag enabled, the options will have my_tasks value
			//To show My Tasks value, we need to update the value to my_tasks
			//once migration is done to change all mytasks to my_tasks in widgets, we can remove this logic
			if(isEqual(value, MY_TASKS[0])) {
				value = MY_TASKS[1];
			}
			//If the filterId is not my_tasks, we need to reset the subFilterId
			if(!isEqual(value, MY_TASKS[1])) {
				this.configData.subFilterId = null;
			} else if(isEqual(value, MY_TASKS[1]) && !this.configData.subFilterId) {
				//If the filterId is my_tasks and subFilterId is not set, we need to set the default subFilterId
				this.configData.subFilterId = this.widgetDropdownValues.sub_filters[0].id;
			}
		}

		// For Scorecard (type = 0), the 'Due By' field should be displayed only in the Task module when the 'My Tasks' filter is applied.
		// For all other filters, the 'Due By' field in the Task module should be hidden.
		if(model.type === 0 && (property === 'moduleType' || (this.isTasksSearchEnabled && property === 'configData.filterId'))) {
			this.toggleScoreCardSubFilter(model, property, value, subFilter);
		}

		if (property !== 'moduleType' && property !== 'configData.label') {
			if (!isEqual(model.id, this.lastModelId)) {
				this.labelFilterId = this.configData.filterId;
			}

			if (property.includes("subFilter") || property.includes('category')) {
				const { subFilterName, subFilterValue } = this.getSubFilterValues({ property, options , value });
				value = subFilterValue;
				this.subFilterName = subFilterName;
			}
			this.getFieldValue(model, property, value, options);
		}

		// moduleType property doesn't have oldValue as it is already set.
		const oldValue = get(model, property);

		set(model, property, value);

		if (property === 'configData.filterId') {
			let shouldFetchFilterData = false;

			//For Tasks module barchart and donutchart, based on the filter views, we need to fetch the fields
			if (this.isTasksSearchEnabled && isEqual(parseInt(model.moduleType), parseInt(TASKS)) && get(model, property) !== oldValue && [barChart, donutChart, scoreCard].includes(model.type)) {
				if([barChart, donutChart].includes(model.type)) {
					const categoryValue = await this.fetchTaskSubFilterValues();
					this.configData.category = categoryValue[0].value;
					this.widgetDropdownValues = {...this.widgetDropdownValues, category: categoryValue};
					this.widgetCategoryOptions = categoryValue;
				}
				this.fetchFilterData.perform();
				return;
			}

			if (this.filterWorkspaceIdMap && this.filterWorkspaceIdMap[value]) {
				this.workspace_id = this.filterWorkspaceIdMap[value];
				shouldFetchFilterData = true;
			}

			if(this.selectedFieldFilter) {
				set(model, 'configData.subModuleType', this.selectedFieldFilter.sub_module_type);
			}

			if(this.widgetCategoryOptions?.length) {
				if(this.overrideWidgetForModule) {
					const categoryOptions = transformCategoryOptions(this.widgetCategoryOptions, this.selectedFieldFilter, this.moduleTypeString);
					set(this.widgetDropdownValues, 'category', categoryOptions);
					if(categoryOptions?.length > 0) {
						const currentCategoryExists = this.configData.category && categoryOptions.find(option => option.value === this.configData.category);
						if(!currentCategoryExists) {
							set(model, 'configData.category', categoryOptions[0].value);
							shouldFetchFilterData = true
						}
					}
				} else if (this.widgetCategoryOptions[0].workspace_id) {
					let filterFields;
					if (this.currentAccount.isMultiWorkspaceMode) {
						const workspaceIds = [GLOBAL_WORKSPACE_DISPLAY_ID, this.selectedFieldFilter?.workspace_meta?.display_id];
						filterFields = (option) => workspaceIds.includes(option.workspace_id);
					} else {
						filterFields = (option) => !(option.workspace_id === null);
					}
					const workspaceFields = this.widgetCategoryOptions.filter(option => filterFields(option));
					set(this.widgetDropdownValues, 'category', workspaceFields);

					if(workspaceFields.length > 0) {
						const currentCategoryExists = this.configData.category && workspaceFields.find(option => option.value === this.configData.category);
						if(!currentCategoryExists) {
							// If no category is set, or category not available, set it to the first available
							set(model, 'configData.category', workspaceFields[0].value);
							shouldFetchFilterData = true
						}
					}
				}
			}

			// Fetch filter data only once after all updates are done
			if (shouldFetchFilterData) {
				this.fetchFilterData.perform();
			}
		} else if (['configData.subFilterId', 'configData.group', 'configData.workspaceId'].includes(property)) {
			if (options.name) {
				if(property === 'configData.workspaceId') {
					this.workspace_id = value;
				}
				this.fetchFilterData.perform();
			}
		} else if (property === 'configData.category') {
			const categoryObj = this.widgetDropdownValues.category?.find(category => category.value === value);
			// used in journey acitvities widget
			if(categoryObj) {
				set(model, 'configData.options', categoryObj.options || null);
			}

			if(this.didChangeActionCompleted) {
				this.fetchFilterData.perform();
				this.didChangeActionCompleted = false;
			}
		}
	}

	@action
	isFieldAvailable(field) {
		return (!field.isMultiWSModeSpecific || this.currentAccount.isMultiWorkspaceMode);
	}

	@action
	inputKeyPress(event) {
		let fieldValue = event.target.value;
		return !(fieldValue == "" && event.charCode == 48) && event.charCode >= 48 && event.charCode <= 57;
	}

	@action
	changeScoreCardColor(color) {
		this.configData.color = color;
	}

	@action
	updateThresholdValue(event) {
		if(event.target.value < 0) {
			event.target.value = 0;
		}
		if (isEqual(event.target.id, 'configData.thresholdAlert')) {
			this.configData.thresholdAlert = event.target.value;
		} else {
			this.configData.thresholdMin = event.target.value;
		}
	}
}
