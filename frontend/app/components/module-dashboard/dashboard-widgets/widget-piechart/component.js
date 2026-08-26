import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import autoImportHighchart from 'freshservice/utils/dynamic-auto-imports/highchart';
import { deepCloneNestedObject, deepMergeObject,jsonStringify, openUrl } from 'freshservice/utils/common';
import { action } from '@ember/object';
import { singularize } from 'ember-inflector';
import { inject as service } from '@ember/service';
import { CHART_CONFIG, CHART_SERIES, FULL_CHART_RENDER_CONFIG } from 'freshservice/constants/dashboard/pie-chart';
import { getHighchartGradientPalette, TCPR_MODULES, TASKS_MODULE, JOURNEY_MODULES, REACT_AUTOCOMPLETE_FIELDS } from 'freshservice/constants/chart-constants';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { CUSTOM_DROPDOWN_UNASSIGNED } from 'freshservice/constants/filter-fields-options';
import { unescapeHtml } from 'freshservice/utils/common';
import { isWorkspaceMultiSelect } from 'freshservice/utils/module-view';

const MORE_INFO_THRESHOLD = 5;
export default class WidgetPieChartComponent extends Component {
	@tracked isHighchartsImported = false;
	@tracked showModal            = false;
	@tracked showTableContent     = false;

	@service intl;
	@service currentUser;
	@service currentAccount;
	@service router;
	@service('problems') problemsService;
	@service('changes') changesService;
	@service('releases') releasesService;

	maxCount     = this.widgetData.items_count;
	chart        = null;
	animateBar	 = true;
	titleLinkEl  = null;

	get chartDetails() {
		return this.widgetData.chart_details.filter(data => data.count > 0);
	}

	get showViewAll() {
		return this.chartDetails.length > MORE_INFO_THRESHOLD
	}

	get widgetData() {
		return this.args.widget.widgetData;
	}

	get widgetChartData() {
		return this.chartData();
	}

	get widgetChartOptions() {
		return this.chartOptions();
	}

	// Cloning widgetChartData to have separate state in dashboard and sidebar
	// as well as reset state on close
	get allChartData() {
		return this.chartData(this.showModal);
	}

	get allChartOptions() {
		return this.chartOptions(this.showModal);
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get isTasksSearchEnabled() {
		return this.currentAccount.hasTempFeature('itsm_task_search');
	}

	getFilterType(data) {
		let filterType = data.filter_type;
		if(TCPR_MODULES.includes(data.module_type) || (this.isTasksSearchEnabled && data.module_type === TASKS_MODULE)) {
			filterType = `${filterType}?default_query=0`;
		}
		return filterType;
	}

	chartOptions(isFullChart) {
		let chartOptions = deepCloneNestedObject(CHART_CONFIG);
		chartOptions.colors = getHighchartGradientPalette(this.isModernPage);
		if (isFullChart) {
			let fullChartRenderConfig = deepCloneNestedObject(FULL_CHART_RENDER_CONFIG);
			deepMergeObject(chartOptions, fullChartRenderConfig);
			this.onRenderEvent(chartOptions);
			this.onLegendItemClick(chartOptions);
			this.setTitleYPosition(chartOptions);
		}
		else {
			this.handlerDataLabelFormatter(chartOptions);
		}
		const data = this.widgetData;
		if(this.args.isEdit) {
			chartOptions.title.text = `<span class="widget-donut-title"><b ${isFullChart ? 'id="widget-donut-title-count"' : ''}>${
				data.items_count }</b><br> <span class="widget-donut-module">${
				this.intl.t('fs.modules.' + this.widgetData.module_type) }</span></span>`
		} else {
			chartOptions.title.text = `<a href="${ data.module_url + this.getFilterType(data)
				}" class="widget-donut-title"><b ${isFullChart ? 'id="widget-donut-title-count"' : ''}>${
				data.items_count }</b><br> <span class="widget-donut-module">${
				this.intl.t('fs.modules.' + this.widgetData.module_type) }</span></a>`;
		}
		chartOptions.exporting = {
			showTable: this.showTableContent,
			tableCaption: `Chart: ${ this.args.widget.configData.label }`,
			csv: {
				// eslint-disable-next-line
				columnHeaderFormatter: (item, key) => {
					/* eslint-disable no-undef */
					if (!item || item instanceof Highcharts.Axis) {
						return unescapeHtml(this.widgetData.category_label);
					} else {
						return item.name;
					}
				}
			}
		};
		return chartOptions;
	}

	chartData() {
		let chartData = deepCloneNestedObject(CHART_SERIES);

		if(!this.args.isEdit) {
			let navigateTo = (url) => this.router.transitionTo(url);

			chartData[0].events['click'] = function (e) {
				const link = e.point.link;

				if( !link ) return;

				const isEmber = link.indexOf('/a/') === 0;

				if (e.metaKey || e.ctrlKey) {
					const _link = isEmber ? link.replace('/a/', 'a/') : link;
					openUrl(_link, null, true);
					return false;
				} else {
					// to ember ?
					if (isEmber) {
						navigateTo(link.replace('/a/', '/'));
						return;
					}
					// to legacy ?
					openUrl(link); // Pjax didn't work. Page broke. Hence page reload.
				}
			}
		}
		chartData[0].animation = this.animateBar;
		chartData[0].name      = this.intl.t('fs.modules.' + this.widgetData.module_type);
		chartData[0].data      = this.constructData();
		return chartData;
	}

	constructData() {
		return this.chartDetails.map(data => {
			return {
				name			: unescapeHtml(data.label),
				y					: data.count,
				label			: data.count,
				id				: data.id.toString(),
				disabled	: data.disabled,
				link			: data.disabled ? '' : this.generateLink(data),
				module		: this.widgetData.module_type
			}
		});
	}

	/**
	 * Sidebar render: Legend mouseenter and mouseleave event attaching
	 * @param {Object} chartOptions
	 */
	onRenderEvent(chartOptions) {
		// Ideally, instead of 'render' event, it should be attached to 'load' event.
		// Since we are rendering accessibility chart by default,
		// buttons are placed on top of legend items
		// which are not present at the time of load.
		chartOptions.chart.events.render = function () {
			let chartObj = this;
			let legendTextEls = document.querySelectorAll('.highcharts-a11y-proxy-button');
			legendTextEls.forEach((element, index) => {
				element.addEventListener('mouseenter', () => {
					chartObj.tooltip.refresh(chartObj.series[0].data[index]);
				});
				element.addEventListener('mouseleave', () => {
					chartObj.tooltip.hide();
				});
			});
		}
	}

	onLegendItemClick(chartOptions) {
		chartOptions.plotOptions.pie.point.events.legendItemClick = function(event) {
			const target = event.target;
			const totalCount = target.total + (target.visible ? -target.y : target.y);
			document.getElementById('widget-donut-title-count').innerText = totalCount;
			return true;
		}
	}

	setTitleYPosition(chartOptions) {
		chartOptions.title.y = this.chartDetails.length >= 7 ? -75 : -60;
	}

	handlerDataLabelFormatter(chartOptions) {
		chartOptions.plotOptions.pie.dataLabels.formatter = function () {
			let point = this.point;
			if (point.index < 5) {
				let pointName = point.name?.length > 10 ? point.name.substr(0, 10) + '...' : point.name;
				return `${ pointName } <br>(<span class="widget-pie-count">${ point.y }</span>)`;
			}
		}
	}

	getQueryHash(data) {
		let operator = 'is';
		let type = 'default';
		let hasSearch = this.currentAccount.hasFeature('department_search');
		let dataSource = '';
		let lookupField = this.widgetData.field_type == 'custom_lookup' && LOOKUP_DATA_SOURCE_MAP[this.widgetData.datasource] !== 'locations';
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

		if(TCPR_MODULES.includes(this.widgetData.module_type) || (this.isTasksSearchEnabled && this.widgetData.module_type === TASKS_MODULE)) {
			queryHash = this.getQueryHash(data);
		}
		else if (JOURNEY_MODULES.includes(this.widgetData.module_type)) {
			queryHash = this.getOnbOfbQueryHash(data);
		}
		else {
			queryHash = '?type=' + this.widgetData.category_type + '&value=' + encodeURIComponent(data.id);
		}
		return this.widgetData.module_url + this.widgetData.filter_type + queryHash;
	}

	_chartTitleLinkClickHandler(e) {
		e.preventDefault();
		const link = e.currentTarget.href;

		if (e.metaKey || e.ctrlKey) {
			openUrl(link, null, true);
			return false;
		} else {
			const toEmberPage = link.indexOf('/a/') > -1;

			if (toEmberPage) {// to ember page ?

				if (this.widgetData.module_type === 'tickets') { // to tickets ?
					this.router.transitionTo(EMBER_ROUTES.tickets.view.name, this.widgetData.filter_type, { queryParams: { default_query: 0 } });
				} else if (this.widgetData.module_type === 'problems') {
					this.router.transitionTo(EMBER_ROUTES.problems.view.name, this.widgetData.filter_type, { queryParams: { default_query: 0 } });
				} else if (this.widgetData.module_type === 'changes') {
					this.router.transitionTo(EMBER_ROUTES.changes.view.name, this.widgetData.filter_type, { queryParams: { default_query: 0 } });
				} else if (this.widgetData.module_type === 'releases') {
					this.router.transitionTo(EMBER_ROUTES.releases.view.name, this.widgetData.filter_type, { queryParams: { default_query: 0 } });
				} else if(this.isTasksSearchEnabled && this.widgetData.module_type === TASKS_MODULE) {
					this.router.transitionTo(EMBER_ROUTES.tasks.view.show.name, this.widgetData.filter_type, { queryParams: { default_query: 0 } });
				}
				return false;

			} else {// to legacy page ?
				openUrl(link); // Pjax didn't work. Page broke. Hence page reload.
			}
		}
	}

	constructor() {
		super(...arguments);
		this.importHighcharts();

		this.chartTitleLinkClickHandler = this._chartTitleLinkClickHandler.bind(this);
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

	// TODO: Print Functionality has issues with styling the same as shown in widget
	/*
	@action
	printChart() {
		if(this.chart) {
			this.chart.print();
		}
	}
	*/

	// Callback of did-render : Useful for highcharts methods like print and export and event bindings
	@action
	getHighChartObject(chart) {
		this.chart = chart;
		this.animateBar = false;
		if(!this.args.isEdit) {
			this.titleLinkEl = chart?.container?.querySelector('.widget-donut-title');
			this.titleLinkEl?.removeEventListener('click', this.chartTitleLinkClickHandler);
			this.titleLinkEl?.addEventListener('click', this.chartTitleLinkClickHandler);
		}
	}

	@action
	closeAction() {
		this.showTableContent = false;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.titleLinkEl?.removeEventListener('click', this.chartTitleLinkClickHandler);
	}
}
