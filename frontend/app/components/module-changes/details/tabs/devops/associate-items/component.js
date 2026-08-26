import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { ENTITY_TYPES, APP_IDS } from 'freshservice/constants/devops';
import { FILTER_FIELDS, APP_MAP } from 'freshservice/constants/devops';
import {
	getMaxDate,
	helpdeskDateFormats,
} from 'freshservice/constants/date-time';
import { task } from 'ember-concurrency';
import { set } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import { pluralize } from 'ember-inflector';
import { jsonStringify } from 'freshservice/utils/common';

export default class DevopsAssociateItemsComponent extends Component {
	@tracked formModel = {};
	@tracked connections = [];
	@tracked installedApps = [];
	@tracked listData = [];
	@tracked showLoadMore;
	@tracked page;
	@tracked loadingMoreData;
	@tracked listDataLoading;
	@tracked filterData;
	@tracked isConnectionListEmpty = false;
	@tracked showListSection = false;
	@tracked externalFormSubmitted = 0;
	@tracked externalFormReset = 0;
	@tracked updateBtnDisabled;
	@tracked associatedItems;
	@tracked showAssociatingLoader = false;
	@tracked isConditionFilter = true;
	@tracked queryValue;
	@tracked queryTextAreaEl;
	queryPlaceholder = 'status = "Open" AND priority = "high" ORDER BY priority DESC';
	queryPrefix = 'Select [System.Id] from Work Items where';
	appIds = APP_IDS;

	@service moment;
	@service currentAccount;
	@service intl;
	@service store;
	@service fetch;
	@service router;

	constructor() {
		super(...arguments);
		this.transalatedFilterFields = translatePaths(FILTER_FIELDS, this.intl);
		this.loadApps.perform();
		this.loadAssociatedItems.perform();
	}

	dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];
	selectedEntity = ENTITY_TYPES.find(
		(entity) => entity.model === this.args.entityType
	);

	dateFieldOption = {
		allowClear: false,
		translations: {
			cancel: this.intl.t('fs.common.cancel'),
			update: this.intl.t('fs.common.update'),
			clear: this.intl.t('fs.common.clear'),
			month: this.intl.t('fs.common.month'),
			year: this.intl.t('fs.common.year'),
		},
		defaultValue: {
			from: this.moment
				.moment()
				.subtract(1, 'months')
				.startOf('day')
				.locale('en')
				.toISOString(),
			to: this.moment.moment().startOf('day').locale('en').toISOString(),
		},
		maxDate: getMaxDate(),
		dateFormat: this.dateFormat,
	};

	appFieldOption = {
		optionsComponent:
			'module-changes/details/tabs/devops/associate-items/application-dropdown/options-component',
		selectedItemComponent:
			'module-changes/details/tabs/devops/associate-items/application-dropdown/selected-component',
	};

	get params() {
		let route = this.router?.currentRoute;
		let isIframe = route?.queryParams?.iframe;
		return isIframe ? route?.queryParams : { iframe: isIframe, changeId: route?.parent?.params?.change_id }
	}

	get orgFieldName() {
		if(this.formModel.app.application_id === APP_IDS.JIRA) {
			return 'hostName';
		}

		return 'orgName';
	}

	get filterFields() {
		let fields = this.transalatedFilterFields[APP_MAP[this.formModel.app.application_id].key]?.[this.args.entityType] || [];
		const dueDateField = fields.find(field => field.fieldType === 'default_due_date');
		if(dueDateField) {
			dueDateField.dateFieldConfig = JSON.parse(jsonStringify(this.dateFieldOption));
			delete dueDateField.dateFieldConfig.maxDate;
		}
		return fields;
	}

	get detailedAppOptions() {
		return this.installedApps.map((app) => ({
			...app,
			imgUrl: APP_MAP[app.application_id].imgUrl,
			learnQueryUrl: APP_MAP[app.application_id].learnQueryUrl
		}));
	}

	get selectedItems() {
		return this.listData.filter((item) => item.selected && !item.disabled);
	}

	get showLoading() {
		return this.loadApps.isRunning || this.loadAssociatedItems.isRunning;
	}

	get isAssociateMaxLimitReached() {
		return Object.keys(this.associatedItems || {}).length >= this.selectedEntity.associateMaxLimit;
	}

	getFilterParams() {
		return this.filterData.map((item) => {
			const obj = {
				field: item.fieldName,
				operator: item.conditionName,
			};

			if(item.conditionFieldType === 'date') {
				let fromDate = item.fieldVal.from;
				let toDate = item.fieldVal.to
				if(this.formModel.app.application_id === APP_IDS.JIRA) {
					fromDate = this.moment.moment(fromDate).format('YYYY-MM-DD');
					toDate = this.moment.moment(toDate).format('YYYY-MM-DD')
				}
				obj.value = [fromDate, toDate];
			}
			else {
				obj.value = [item.fieldVal];
			}
			return obj;
		});
	}

	getApplicationConfig() {
		const config = {};
		APP_MAP[this.formModel.app.application_id].mandatoryFields.forEach(
			(field) => {
				config[field.apiField] = this.formModel[field.fieldProperty];
			}
		);
		return config;
	}

	createFilterPayload() {
		const payload = {
			entity_type: this.selectedEntity.apiVal,
			application_type: APP_MAP[this.formModel.app.application_id].key,
			connection_id: Number(this.formModel.connection.id),
			filter_params: this.getFilterParams(),
			application_config: this.getApplicationConfig()
		};
		if (!this.isConditionFilter) {
			payload.query_params = this.queryValue || '';
			delete payload.filter_params;
		} 
		return payload;
	}

	@(task(function* () {
		yield this.fetch
			.request(`devops-platform/applications/installed`)
			.then((res) => {
				this.installedApps = res.filter(app => this.selectedEntity.apps.includes(app.application_id));
			})
			.catch(() => {
				this.args.showToasterMsg(this.intl.t('fs.errors.something_went_wrong'), 'error');
			});
	}).drop())
	loadApps;

	@(task(function* () {
		yield this.fetch
			.request(
				`changes/${this.params?.changeId}/${pluralize(
					this.selectedEntity.model
				)}/associated-urls`
			)
			.then((res) => {
				const itemMap = {};
				res.associated_entity_urls.forEach((url) => {
					itemMap[url] = url;
				});
				this.associatedItems = itemMap;
			});
	}).drop())
	loadAssociatedItems;

	@(task(function* () {
		this.connections = this.store
			.query('connection', { installed_application_id: this.formModel.app.id })
			.then((res) => {
				this.isConnectionListEmpty = res.length < 1;
				const formattedConnectionData = res?.toArray()?.map((item) => {
					return { id: item.id, ...item.toJSON() };
				});
				if (formattedConnectionData?.length) {
					set(this.formModel, 'connection', formattedConnectionData[0]);
					set(this.formModel, this.orgFieldName , formattedConnectionData[0][this.orgFieldName]);
				}
				return formattedConnectionData;
			})
			.catch(() => {
				this.args.showToasterMsg(this.intl.t('fs.errors.something_went_wrong'), 'error');
			});
		yield this.connections;
	}).restartable())
	loadConnections;

	@action
	async onAppChange(obj, field, val) {
		this.formModel = {};
		this.listData = [];
		this.filterData = [];
		this.showListSection = false;
		this.updateBtnDisabled = true;
		set(this.formModel, field, val);
		this.clearQuery();
		this.loadConnections.perform();
	}

	@action
	onConnectionChange(obj, field, selected) {
		APP_MAP[this.formModel.app.application_id].mandatoryFields.forEach(
			(field) => {
				set(this.formModel, field.fieldProperty, '');
			}
		);
		set(this.formModel, this.orgFieldName, selected[this.orgFieldName]);
		this.listData = [];
		this.filterData = [];
		this.showListSection = false;
		this.updateBtnDisabled = true;
		this.externalFormReset = this.externalFormReset + 1;
	}

	@action
	onMandatoryFieldChange(error) {
		if(error) {
			this.updateBtnDisabled = true;
			return;
		}
		this.updateBtnDisabled = APP_MAP[
			this.formModel.app.application_id
		].mandatoryFields.some((field) => !this.formModel[field.fieldProperty]);
	}

	formatListData(data) {
		return data.map((item) => {
			const isAssociated = this.associatedItems?.[item.entity_url]
				? true
				: false;
			return {
				...item,
				selected: isAssociated,
				disabled: isAssociated,
			};
		});
	}

	storeFieldOptionsInLocal() {
		const defaultAllOptions = JSON.parse(localStorage.getItem('devops-association-options')) || {};

		APP_MAP[this.formModel.app.application_id].mandatoryFields.forEach(field => {
			if(field.shouldStoreInLocal) {
				const defaultOptionsForApp = defaultAllOptions[this.formModel.app.application_id] || {};
				const defaultOptionsForOrg = defaultOptionsForApp[this.formModel[this.orgFieldName]] || {};
				const selectedFieldOptions = defaultOptionsForOrg[field.fieldProperty] || [];

				if(!selectedFieldOptions.includes(this.formModel[field.fieldProperty])) {

					const updatedOptionsForOrg = {
						...defaultOptionsForOrg,
						[field.fieldProperty]: [
							this.formModel[field.fieldProperty],
							...selectedFieldOptions
						]
					};

					const updatedOptions = {
						...defaultAllOptions,
						[this.formModel.app.application_id]: {
							...defaultOptionsForApp,
							[this.formModel[this.orgFieldName]]: updatedOptionsForOrg
						}
					};

					localStorage.setItem(
						'devops-association-options',
						jsonStringify(updatedOptions)
					);
				}
			}
		})
	}

	getTranslateTextOptions(errorCode) {
		if(errorCode === 'invalid_pat') {
			return { app_name : this.formModel.app.label };
		}

		if(['invalid_org_or_project', 'unprocessable_entity'].includes(errorCode)) {
			const mandateFields = APP_MAP[this.formModel.app.application_id].mandatoryFields.map(field => this.intl.t(field.translatedLabel));

			return { mandatory_fields : mandateFields.join(' / ') }
		}

		return {};
	}

	handleFilterDataError(e) {
		const errorCode = e?.errors?.[0]?.code;
		if(errorCode === 'invalid_payload' && e.errors[0].message) {
			// translation is not needed since we are showing the msg that we are getting from third party application
			this.args.showToasterMsg(e.errors[0].message, 'error');
			return;
		}

		const errorMsg =  APP_MAP[this.formModel.app.application_id].filterAPIerr[errorCode] || 'fs.errors.something_went_wrong';
		const options = this.getTranslateTextOptions(errorCode);
		this.args.showToasterMsg(this.intl.t(errorMsg, options), 'error');
	}

	@(task(function* () {
		this.updateBtnDisabled = true;
		const payload = this.createFilterPayload();
		yield this.fetch
			.request(`devops-platform/filter-index?page=${this.page}`, {
				method: 'POST',
				body: payload,
				headers: {
					'Content-Type': 'application/json',
				},
			})
			.then((res) => {
				const formattedData = this.formatListData(res.results.slice(0, 90));
				if (this.page === 1) {
					this.listData = formattedData;
					this.storeFieldOptionsInLocal();
				} else {
					this.listData = [...this.listData, ...formattedData];
				}
				this.showLoadMore = res.next_page;
			})
			.catch((e) => {
				this.handleFilterDataError(e);
			})
			.finally(() => {
				this.listDataLoading = false;
				this.loadingMoreData = false;
				this.updateBtnDisabled = false;
			});
	}).restartable())
	loadListData;

	@action
	loadMoreListData() {
		this.loadingMoreData = true;
		this.page = this.page + 1;
		this.loadListData.perform();
	}

	@action
	onFormSubmit() {
		this.showListSection = false;
		this.listData = [];
		this.externalFormSubmitted = this.externalFormSubmitted + 1;
		if (!this.isConditionFilter) {
			this.getAssociationList([]);
		}
	}

	@action
	getAssociationList(data) {
		this.filterData = data;
		this.page = 1;
		this.showListSection = true;
		this.listDataLoading = true;
		this.listData = [];
		this.loadListData.perform();
	}

	@action
	updateListData(data) {
		this.listData = data;
	}

	/**
	 * Sets the condition filter and handles the associated logic.
	 *
	 * @param {boolean} value - The new value for the condition filter.
	 */
	@action
	setConditionFilter(value) {
		// If the new value is the same as the current value, do nothing.
		if (value == this.isConditionFilter) return;

		// Update the condition filter to the new value.
		this.isConditionFilter = value;

		// If the condition filter is active, clear the query.
		// Otherwise, increment the external form reset counter to reset the advanced filter.
		this.isConditionFilter ? this.clearQuery() : this.externalFormReset = this.externalFormReset + 1;
	}

	@action
	onQueryTextAreaElInsert(element) {
		this.queryTextAreaEl = element;
		this.queryTextAreaEl.focus();
	}

	@action
	onQueryInput() {
		this.queryValue = this.queryTextAreaEl.value;
	}

	@action
	clearQuery() {
		this.queryValue = '';
	}

	@action
	associateItems() {
		if (
			this.selectedItems.length +
				Object.keys(this.associatedItems || {}).length > this.selectedEntity.associateMaxLimit
		) {
			this.args.showToasterMsg(this.intl.t('fs.devops.association.association_max_limit', { count: 500, entity: this.intl.t(this.selectedEntity.title)}), 'error');
		} else {
			this.showAssociatingLoader = true;
			const payload = {
				application_type: APP_MAP[this.formModel.app.application_id].key,
				connection_id: Number(this.formModel.connection.id),
				application_config: this.getApplicationConfig(),
			};

			if (this.args.entityType === 'work-item') {
				payload.work_item_urls = this.selectedItems.map(
					(item) => item.entity_web_url
				);
			} else {
				payload.pull_request_urls = this.selectedItems.map(
					(item) => item.entity_web_url
				);
			}

			this.fetch
				.request(
					`changes/${this.params?.changeId}/${pluralize(
						this.selectedEntity.model
					)}/associate`,
					{
						method: 'POST',
						body: payload,
					}
				)
				.then(() => {
					this.args.showToasterMsg(
						this.intl.t('fs.devops.association.update_msg', {
							count: this.selectedItems.length,
						}),
						'success'
					);

					this.args.closeModal();
				})
				.catch(() => {
					this.args.showToasterMsg(this.intl.t('fs.errors.something_went_wrong'), 'error');
				})
				.finally(() => {
					this.showAssociatingLoader = false;
				});
		}
	}
}
