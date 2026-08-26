import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import autoImportHighchart from 'freshservice/utils/dynamic-auto-imports/highchart';
import { deepCloneNestedObject, openUrl } from 'freshservice/utils/common';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { singularize } from 'ember-inflector';
import { CHART_CONFIG, CHART_SERIES, getGradientColor } from 'freshservice/constants/dashboard/bar-chart';
import { TCPR_MODULES, TASKS_MODULE, JOURNEY_MODULES, REACT_AUTOCOMPLETE_FIELDS } from 'freshservice/constants/chart-constants';
import { jsonStringify } from 'freshservice/utils/common';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { CUSTOM_DROPDOWN_UNASSIGNED } from 'freshservice/constants/filter-fields-options';
import { unescapeHtml } from 'freshservice/utils/common';
import { isWorkspaceMultiSelect } from 'freshservice/utils/module-view';

const CHART_LIMIT = 5;
const WIDGET_HEIGHT = 250;

export default class WidgetBarChartComponent extends Component {
	@tracked isHighchartsImported = false;
	@tracked showModal            = false;
	@tracked showTableContent     = false;

	@service intl;
	@service currentUser;
	@service currentAccount;
	@service router;       // UnComment if ember transition is needed instead of PJax on navigating from chart bars
	@service('problems') problemsService;
	@service('changes') changesService;
	@service('releases') releasesService;

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	maxCount     = this.widgetData.items_count;
	chart        = null;
	animateBar   = true;

	get showViewAll() {
		return this.widgetData.chart_details && (this.widgetData.chart_details.length > CHART_LIMIT);
	}

	get widgetData() {
		return this.args.widget.widgetData;
	}

	get widgetChartData() {
		return this.chartData(CHART_LIMIT);
	}

	get widgetChartOptions() {
		return this.chartOptions(CHART_LIMIT);
	}

	get allChartData() {
		return this.chartData();
	}

	get allChartOptions() {
		return this.chartOptions();
	}

	get isTasksSearchEnabled() {
		return this.currentAccount.hasTempFeature('itsm_task_search');
	}

	/**
	** @private
	** @param {integer} maxLimit
	*
	* Constructs the labels from and highchart options for label, height and showing table
	* Based on the maxLimit the label and show table options are constructed
	**
	**/
	chartOptions(maxLimit) {
		let chartOptions = deepCloneNestedObject(CHART_CONFIG);

		if (this.widgetData.chart_details) {
			let categories = this.widgetData.chart_details.map(data => data.label);
			chartOptions.xAxis[0].categories = maxLimit ? categories.splice(0, maxLimit) : categories;

			chartOptions.chart.height = maxLimit ? WIDGET_HEIGHT : (this.widgetData.chart_details.length * 50);
			chartOptions.xAxis[0].title = { text: unescapeHtml(this.widgetData.category_label)};
			chartOptions.yAxis.max = this.maxCount;
			chartOptions.exporting = { showTable: (this.showTableContent && !maxLimit)};
		}

		return chartOptions
	}

	/**
	** @private
	** @param {integer} maxLimit
	*
	* Constructs bar settings params for the obejct. Events, name and color of the bar is set
	* Constructs both placeholder bar (empty value placeholder bar) and the value bar (the actual bar)
	**
	**/
	chartData(maxLimit) {
		let chartData = deepCloneNestedObject(CHART_SERIES);

		if(!this.args.isEdit) {
			// TODO: Add Ember Transition after Ember Ticket List migration is complete
			// UnComment if ember transition is needed instead of PJax
			let navigateTo = (url) => this.router.transitionTo(url);

			chartData[0].events['click'] = function(e) {
				if( !e.point.link ) return;

				// UnComment if ember transition is needed instead of PJax
				if(e.point.link.indexOf('/a/') === 0) {
					navigateTo(e.point.link.replace('/a/','/'));
					return;
				}
				openUrl(e.point.link, null, (e.metaKey || e.ctrlKey));
			}
		}
		else {
			chartData[0].accessibility.keyboardNavigation.enabled = false;
		}

		chartData[0].animation = this.animateBar;
		chartData[0].name      = this.intl.t('fs.modules.' + this.widgetData.module_type);
		chartData[0].color     = getGradientColor(this.isModernPage);
		chartData[0].data      = this.constructData(maxLimit);
		chartData[1].data      = this.constructData(maxLimit, true);

		return chartData;
	}

	/**
	** @private
	** @param {integer} maxLimit
	** @param {boolean} isLabel
	*
	* Constructs data point for the bar in the barchart.
	* If `isLabel` is true, the bar will not have a link to proceed for click event
	**
	**/
	constructData(maxLimit, isLabel) {
		if (!this.widgetData.chart_details) return [];
		let chartData = this.widgetData.chart_details.map(data => {
			return {
				name   : unescapeHtml(data.label),
				y      : isLabel ? this.maxCount : data.count,
				label  : data.count,
				valId  : data.id.toString(),
				link   : (!isLabel && !data.disabled) ? this.generateLink(data) : null,
				module : this.widgetData.module_type
			}
		});

		return (maxLimit !== undefined) ? chartData.splice(0, maxLimit) : chartData;
	}

	getQueryHash(data) {
		let operator = 'is';
		let type = 'default';
		let hasSearch = this.currentAccount.hasFeature('department_search');
		let dataSource = '';
		let lookupField = this.widgetData.field_type === 'custom_lookup' && LOOKUP_DATA_SOURCE_MAP[this.widgetData.datasource] !== 'locations';
		let condition = this.widgetData.category_type;
		let departmentSearchEnabled = hasSearch && condition === 'department',
			searchEnabledFields = lookupField || departmentSearchEnabled,
			choiceLabel = searchEnabledFields && data.id === -1 ? this.intl.t(CUSTOM_DROPDOWN_UNASSIGNED.label) : data.label,
			choiceId = departmentSearchEnabled ? { id: data.id, value: choiceLabel } : encodeURIComponent(data.id);

		// Transform workspace_id condition for workspace multi-select
		if (condition === 'workspace_id' && this.widgetData.module_type && isWorkspaceMultiSelect(this.currentAccount, singularize(this.widgetData.module_type))) {
			operator = 'is_in';
			choiceId = [{ id: data.id }];
		}

		if(!this.widgetData.default_field) {
			type = 'custom_field';
			condition = this.isTasksSearchEnabled && this.widgetData.module_type === TASKS_MODULE ? this.widgetData.category_type : `cf_${this.widgetData.category_type}`;

			if(this.widgetData.field_type !== 'nested_field') {
				operator = 'is_in';
				choiceId = [encodeURIComponent(data.id)];
			}
			if(lookupField){
				dataSource = this.widgetData.datasource;
				choiceId = [{ id: data.id, value: encodeURIComponent(choiceLabel) }];
			}
		}

		let queryHash = { 'value': choiceId, 'condition': condition, 'type': type, 'operator': operator };
		if (lookupField){
			queryHash['datasource'] = dataSource;
		}
		return '?default_query=1&query_hash=' + jsonStringify([queryHash]);
	}

	getOnbOfbQueryHash(data) {
		let condition = this.widgetData.category_type;
		let operator = 'is_in';
		let choiceId = encodeURIComponent(data.id);
		if (condition === 'requester_id'){
			choiceId = { id: data.id, name: data.label };
		}
		if (REACT_AUTOCOMPLETE_FIELDS.includes(condition)){
			choiceId = { id: `${data.id}`, value: data.label };
		}
		let type = 'default';
		let queryHash = { 'value': choiceId, 'condition': condition, 'type': type, 'operator': operator };

		if(this.widgetData.options){
			queryHash['options'] = this.widgetData.options;
		}
		return '?default_query=1&query_hash=' + jsonStringify([queryHash]);
	}

	generateLink(data) {
		let queryHash;
		let module_url;

		if(TCPR_MODULES.includes(this.widgetData.module_type) || (this.isTasksSearchEnabled && this.widgetData.module_type === TASKS_MODULE)) {
			queryHash = this.getQueryHash(data);
			module_url = this.widgetData.module_url;
		}
		else if(JOURNEY_MODULES.includes(this.widgetData.module_type)) {
			queryHash = this.getOnbOfbQueryHash(data);
			module_url = this.widgetData.module_url;
		}
		else {
			queryHash = '?type=' + this.widgetData.category_type + '&value=' + encodeURIComponent(data.id);
			// NOTE: removing the first slash ('/') in the module_url from widgetData as it will be added in openUrl fn while opening the link
			module_url = this.widgetData.module_url.replace('/','');
		}
		return module_url + this.widgetData.filter_type + queryHash;
	}

	constructor() {
		super(...arguments);
		this.importHighcharts();
	}

	@action
	importHighcharts() {
		if(!this.isHighchartsImported && this.widgetData.items_count) {
			autoImportHighchart(['exporting', 'export-data', 'accessibility']).then(() => { this.isHighchartsImported = true });
		}
	}

	@action
	showTable() {
		this.showTableContent = true;
		this.showModal = true;
	}

	@action
	showFullChart() {
		this.showTableContent = false;
		this.showModal = true;
	}

	/*
		The following methods, Print and getHighChartObject are unused for now.
		They are used for advanced highchart member functions
		// TODO: Print Functionality has issues with styling the same as shown in widget
	@action
	printChart() {
		if(this.chart) {
			this.chart.print();
		}
	}
	 */

	// For using highcharts methods like print and export
	@action
	getHighChartObject(chart) {
		this.chart = chart;
		this.animateBar = false;
	}

	@action
	closeAction() {
		this.showTableContent = false;
	}
}
