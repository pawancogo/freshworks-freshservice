import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { THRESHOLD_CLASS_DATA, MODULE_TYPE_DATA, MODULE_TYPES, DEFAULT_QUERY_MODULE_TYPES, SUB_MODULE_TYPES_MAP } from 'freshservice/constants/dashboard/widget-library';
import { TASK_DASHBOARD_FILTER_MAP, DUE_DATE_QUERY, COMPLETED_STATUS_QUERY } from 'freshservice/constants/tasks/dashboard';
import translatePaths from 'freshservice/utils/translate-path-value';
import { jsonStringify } from 'freshservice/utils/common';
import { A as emberArray } from '@ember/array';
import { camelize, loc } from '@ember/string';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

const TICKET_PARALLEL_URL = "/helpdesk/tickets/filter_options?filter_name=%@";
const ITIL_PARALLEL_URL = "/itil/%@/common_filter_options?filter_name=%@";
const ESM_MODULES = ['onboarding', 'offboarding', 'journeys'];
export default class WidgetScorecardComponent extends Component {

	@service intl;
	@service currentAccount;
	@service('problems') problemsService;
	@service('changes') changesService;
	@service('releases') releasesService;

	constructor() {
		super(...arguments);

		translatePaths(THRESHOLD_CLASS_DATA, this.intl);
		translatePaths(MODULE_TYPE_DATA, this.intl);
	}

	get currentWidget() {
		return this.args.widget;
	}

	get isTasksSearchEnabled() {
		return this.currentAccount.hasTempFeature('itsm_task_search');
	}

	get ariaLabel() {
		return `${this.currentWidget.name} ${this.intl.t('fs.dashboard.show.count')} ${this.currentWidget.widgetData.count}`;
	}

	// To be extended for for further ember modules navigation scenarios other than 'tickets'.
	get emberRedirectionOptions() {

		let options = { name: '', models: '', queryParams: '' };

		// ModuleType 7,8,9 : onboarding and offboarding and journeys
		const defaultQueryModuleName = DEFAULT_QUERY_MODULE_TYPES[this.currentWidget.moduleType];
		if (defaultQueryModuleName) {
			options.name = EMBER_ROUTES[defaultQueryModuleName].view.name;
			const { subModuleType } = this.currentWidget.configData || {};
			const subModuleName = SUB_MODULE_TYPES_MAP[subModuleType];
			if (subModuleName) {
				options.name = EMBER_ROUTES[defaultQueryModuleName][subModuleName].view.name;
			}
			options.model = this.currentWidget?.configData?.filterId;
			options.queryParams =  { 'default_query': '0' }; 
			return options;
		}

		// ModuleType 1 : tickets
		if(this.currentWidget.moduleType === +MODULE_TYPES.tickets) {
			options.name = EMBER_ROUTES.tickets.view.name;
			options.model = this.currentWidget?.configData?.filterId;
			options.queryParams = { 'default_query': '0' };
		} else if (this.currentWidget.moduleType === 5) {
			// ModuleType 5 : tasks
			let model = 'my_tasks';
			let queryParams = { default_query: 1 };
			const MY_TASKS = ['mytasks', 'my_tasks'];

			//TODO : Remove this logic after the script to change dashboard widgets from mytasks to my_tasks is done in scorecard
			if(this.isTasksSearchEnabled && !MY_TASKS.includes(this.currentWidget?.configData?.filterId)) {
				model = this.currentWidget?.configData?.filterId;
			} else {
				let dynamicQuery = { ...COMPLETED_STATUS_QUERY }, subFilterId = this.currentWidget?.configData?.subFilterId;
				if (subFilterId in TASK_DASHBOARD_FILTER_MAP) {
					let filterDueFilter = TASK_DASHBOARD_FILTER_MAP[subFilterId];
					dynamicQuery = { ...DUE_DATE_QUERY, ...{ value: filterDueFilter } };
				}
				queryParams = { ...queryParams, query_hash: jsonStringify([dynamicQuery]) }
			}
			options = {
				name: EMBER_ROUTES.tasks.view.show.name,
				model: model,
				queryParams: queryParams
			};
		} else if(this.currentWidget.moduleType === +MODULE_TYPES.problems) { // ModuleType 3 : problems
			options.name = EMBER_ROUTES.problems.view.name;
			options.model = this.currentWidget?.configData?.filterId;
			options.queryParams = { 'default_query': '0' };
		} else if(this.currentWidget.moduleType === +MODULE_TYPES.changes) { // ModuleType 2 : changes
			options.name = EMBER_ROUTES.changes.view.name;
			options.model = this.currentWidget?.configData?.filterId;
			options.queryParams = { 'default_query': '0' };
		} else if(this.currentWidget.moduleType === +MODULE_TYPES.releases) { // ModuleType 4 : releases
			options.name = EMBER_ROUTES.releases.view.name;
			options.model = this.currentWidget?.configData?.filterId;
			options.queryParams = { 'default_query': '0' };
		}

		return options;
	}

	get scorecardFilterURL() {
		let filterURL = "";
		if (this.currentWidget.widgetData && this.currentWidget.configData) {
			filterURL = `${this.currentWidget.widgetData.module_url}${this.currentWidget.configData.filterId}`;
		}
		if (this.currentWidget.configData.subFilterId) {
		  filterURL = `${filterURL}&filter_name=${this.currentWidget.configData.subFilterId}`;
		}
		return filterURL;
	}

	//  pjax navigation for all modules
	get pjaxObject() {
		let pjaxObj = {};
		//	If moduleType is 5 (Task), check legacy project is disabled.
		if (!this.args.isEdit &&
			(this.currentWidget.moduleType !== +MODULE_TYPES.tasks || (this.currentWidget.moduleType === +MODULE_TYPES.tasks ))) {
			let parallelURL;
			let bodyContainer = "#body-container";
			let emberRedirection = false;
			let moduleTypeData = emberArray(MODULE_TYPE_DATA);
			let module = moduleTypeData.find(type => type.id == this.currentWidget.moduleType);
			let camelizedStr = camelize(module.untranslatedName);
			if((camelizedStr === "tickets" || camelizedStr === 'tasks')
				|| (ESM_MODULES.includes(camelizedStr))
				|| (camelizedStr === 'problems')
				|| (camelizedStr === 'changes')
				|| (camelizedStr === 'releases')) {
				emberRedirection = true;
				bodyContainer = '#ember-body-content';
			} else {
				parallelURL = module.untranslatedName === 'Tickets'
								? loc(TICKET_PARALLEL_URL, [this.currentWidget.configData.filterId])
								: loc(ITIL_PARALLEL_URL, [camelizedStr, this.currentWidget.configData.filterId])
			}
			pjaxObj = {
				"redirectURL": parallelURL,
				"parallelPlaceholder" : "#ticket-leftFilter",
				"container" : bodyContainer,
				"emberRedirection": emberRedirection
			}
		}
		return pjaxObj;
	}

	get thresholdClass() {
		let className = "";
		if (this.currentWidget.widgetData) {
			let scorecardCount = this.currentWidget.widgetData.count;
			let thresholdMin = parseInt(this.currentWidget.configData.thresholdMin);
			let thresholdAlert = parseInt(this.currentWidget.configData.thresholdAlert);

			if (scorecardCount > thresholdAlert) {
				className = 'alert-card';
			}
			if (scorecardCount > thresholdMin) {
				className = 'critical-card';
			}
		}
		return className;
	}

	get thresholdIcon() {
		return THRESHOLD_CLASS_DATA[this.thresholdClass]
	}

	@action
	triggerLinkClick(ev) {
		ev.currentTarget?.parentElement.querySelector('.score-card--body a')?.click();
	}

}
