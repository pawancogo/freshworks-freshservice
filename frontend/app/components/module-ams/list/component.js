import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { task, all } from 'ember-concurrency';
import { inject as service } from '@ember/service';

import { deepCloneNestedObject } from 'freshservice/utils/common';
import FieldUtils from 'freshservice/utils/field-utils';
import TCPRListComponent from 'freshservice/Class/components/tcpr/list';

import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/alerts/table-config';
import { ALERT_FILTER_FORM, ALERT_FILTER_FORM_D42 } from 'freshservice/constants/alerts/table-filter-form';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import translatePaths from 'freshservice/utils/translate-path-value';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { SUPPORT_ARTICLE_LINKS, AMS_NAMESPACE, ITILDESK_AMS_NAMESPACE } from 'freshservice/constants/ams/common';
import { getDataFromAlert } from 'freshservice/utils/modules/ams/alert';
import { COLUMN_CUSTOMIZER, MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';

export default class ModuleAmsListComponent extends TCPRListComponent {
	formCallback = FORM_CALLBACKS['alertListFilter'];
	supportArticleLink = SUPPORT_ARTICLE_LINKS.INTEGRATION;
	allowStarredViews = true;
	systemUser;

	@tracked workspaceChoices;
	@tracked lastResponseMeta = {};
	@tracked triggerFormSchemaRefresh = false;
	@tracked filterFormSchema = {};
	@tracked viewVisibleToOptions = [
		MODULE_VIEW_VISIBILITY.ALL_AGENTS,
		MODULE_VIEW_VISIBILITY.ONLY_ME,
	]; // Ref: frontend/app/constants/common/form-schemas/list.js; 1. All agents, 3. Only to me

	@service('alerts') alertService;
	@service('locations') locationsService;
	@service('services') servicesService;
	@service('alert-integration') integrationService;
	@service workspaces;
	@service moment;

	get customWsFilterForView() {
		return this.isMultiWorkspaceMode
			? null
			: { condition: 'workspace_id', operator: 'is', value: [1] };
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get canShowFilter() {
		return (
			!this.moduleService.isViewLoading &&
			this.args.modelView &&
			!this.isAgentsGroupsFetchPending &&
			!this.isModuleFieldsFetchPending &&
			!this.setModelViewMeta.isRunning
		);
	}

	get filteredFields() {
		return this.filterFormSchema.fields?.map((field) => {
			return { fieldName: field.name, fieldType: field.fieldType };
		});
	}
	get enableDefaultState() {
		return (
			!this.isInitDataLoading && !this.isDataLoading && !this.model?.length
		);
	}

	get canPerformBulkActions() {
		return (
			this.currentUser.hasAbility('manage_alerts') &&
			!this.moduleConfig.readOnlyViews?.includes(this.args.modelView?.id)
		);
	}

	get isArchivedView() {
		return this.args.modelView.id === 'archived';
	}

	get canChangePageCount() {
		return !this.isArchivedView
	}

	get perPage() {
		return this.isArchivedView
			? TABLE_CONFIG.ARCHIVED_ALERTS_PER_PAGE
			: this.currentUser.perPageCount || TABLE_CONFIG.PER_PAGE;
	}

	get restrictedFilterViews() {
		return  MODULE_CONFIG.restrictedFilterViews;
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	get resourceLabelKey() {
		return this.currentAccount.isD42Enabled ? 'fs.common.placeholder.modules.alert.alert_resource' : 'fs.ams.list.resource';
	}

	get impactedServiceLabelKey() {
		return this.currentAccount.isD42Enabled ? 'fs.ams.list.alert_assets' : 'fs.ams.list.asset_id';
	}

	/**
	 * Here we are loading the auto-complete filter fields selected values.
	 * Since auto-complete selected value wont be available in DD.
	 * This needs to be loaded before filter is loaded and on filter view changes
	 */
	@(task(function* setModelViewMeta() {
		const modelView = this.args.modelView;
		let integrationIds, assetIds;
		modelView.queryHash.forEach((query) => {
			if (query.condition === 'integration_id') {
				integrationIds = query.value.map((value) => value.id || value);
			} else if (query.condition === 'asset_id') {
				assetIds = query.value.map((value) => value.id || value);
			}
		});
		const assetsPromise = this.currentAccount.isD42Enabled
			? this.servicesService.getD42BusinessServiceDetails.perform((assetIds || []).join(','))
			: this.servicesService.getServiceWithIds.perform(assetIds || [], {
				module_name: ITILDESK_AMS_NAMESPACE,
				reqType: 'associations',
			});

		const [integrations, assets] = yield all([
			this.integrationService.getIntegrationWithIds.perform(
				integrationIds || [],
				'services'
			),
			assetsPromise,
		]);
		modelView.meta = {
			integration_id: integrations.map(({ id, name }) => ({ id: +id, name })),
			asset_id: assets.map(({ id, name }) => ({ id: +id, name })),
		};
	}).restartable())
	setModelViewMeta;

	get isComponentDataLoading() {
		return this.isModuleFieldsFetchPending || this.loadAcknowledgedBy.isRunning || this.loadIncidentType.isRunning || this.loadAssets.isRunning;
	}

	modifyLabel(header) {
		if (header.key === 'resource') {
			header.label = this.intl.t(this.resourceLabelKey);
		} else if (header.key === 'asset_id') {
			header.label = this.intl.t(this.impactedServiceLabelKey);
		} else {
			const translationKey = `${this.moduleConfig.headersTranslationSuffix}${header.key}`;
			if (this.intl.exists(translationKey)) {
				header.label = this.intl.t(translationKey);
			}
		}
	}

	updateHeaders(headers) {
		if (headers && this.modifyLabel) {
			headers.forEach(header => {
				if (header.key) this.modifyLabel(header);
			});
		}
		super.updateHeaders(headers);
	}

	/**
	 * Load Alert model based on page, filter and query params
	 * Override Task:
	 * - Skip loading alert count.
	 * - Supporting AMS old API we are overriding this task.
	 */
	@(task(function* fetchModelContent() {
		// TODO: ITOM:AMS:AlertViews break this method junks of methods.
		try {
			// Prepare query params
			let queryParams = this.queryParams;
			const modelView = this.args.modelView;
			let query_hash = modelView.queryHash || [];
			queryParams.view = modelView.id + '';

			// We are removing the workspace_id from the query. Since BE wont accept it as a parameter.
			delete queryParams.workspace_id;

			if (query_hash.length) {
				query_hash = deepCloneNestedObject(query_hash);
				if (this.isCustomAlertFieldsEnabled) {
					query_hash = FieldUtils.handlePrefixPostProcessing(query_hash, false);
				}
				query_hash = A(query_hash);
				query_hash.forEach((query) => {
					if (query.condition === 'workspace_id') {
						if (!Array.isArray(query.value)) {
							query.value = [+query.value];
						} else {
							query.value = query.value.map((id) => +id);
						}
					} else if(query.value?.to && this.moduleConfig.additionalDateRangeFields.includes(query.condition)){
						let { from, to } = query.value;
						from = this.moment.moment(from).locale('en').format();
						to = this.moment.moment(to).locale('en').format();
						query.value = { from, to };
					}	else if (['integration_id', 'asset_id'].includes(query.condition))
						query.value = query.value.map((val) => (val.id || val) + '');
					else if (['resource'].includes(query.condition))
						query.value = query.value.map((val) => val.value || val);
					else if (query.condition === 'incident_id')
						query.value = JSON.parse(query.value);
				});
				queryParams.filter =
					query_hash.toJSON?.() || JSON.stringify(query_hash);
			} else {
				delete queryParams.filter;
			}
			queryParams.order_by = queryParams.order_by || modelView.orderBy;
			queryParams.order_type = queryParams.order_type || modelView.orderType;
			queryParams.per_page = this.perPage;
			delete queryParams.query_hash;
			// Get data
			let model = yield this.store.query(
				this.module,
				{
					...queryParams,
				},
				{ reload: true }
			);
			// Update model
			this.model = model.toArray();

			const dynamicColumns = [
				{
					name: 'acknowledged_by',
					task: this.loadAcknowledgedBy
				},
				{
					name: 'incident',
					task: this.loadIncidentType
				},
				{
					name: 'assets',
					task: this.loadAssets
				}
			];
			const dynamicTasks = [];

			dynamicColumns.forEach((column) => {
				const header = this.store.peekRecord(this.moduleConfig.moduleTableHeader, column.name);
				if (header.selected) {
					dynamicTasks.push(column.task.perform(this.model));
				}
			});

			yield all(dynamicTasks);

			// Meta data
			this.highlightedRow = this.model?.[0];
			this.lastResponseMeta = model?.meta;
			model.meta.has_next = model?.meta?.next;
			this.hasNext = model?.meta?.has_next;
			//This needs to be sent from API when views API has been implemented
			model.meta.offset = (model?.meta?.prev || 0) * this.perPage;

			// Get count
			yield this.handleCount.perform(model);

			if (this.moveFocusToTableAfterDataLoad) {
				run.next(() => {
					this.bringFocusToTable();
					this.moveFocusToTableAfterDataLoad = false;
				});
			}

			// Auto refresh related setup
			// TODO: Untested RTS feature code( Will be used when 'change' is developed )
			// if(this.isRtsAutoRefreshNotificationsEnabled) {
			// 	this.resetAutoUpdateIcon(); 		// Resetting auto refresh icon on each row
			// 	this.moduleAutoRefreshService?.currentEntities?.(this.currentViewEntityIds);
			// }
		} catch (e) {
			if (e.errors && e.errors.length) {
				e.errors.forEach((error) => {
					if (
						error.detail.field === 'filter' &&
						error.detail.code == 'invalid_value'
					) {
						this.flashMessages.info(
							this.intl.t('fs.common.module_views.invalid_view', {
								view: this.args.modelView.name,
							})
						);
						run.later(() => {
							this.router.transitionTo(
								this.moduleConfig.viewRoute,
								this.moduleConfig.defaultView
							);
						}, 500);
					}
				});
			}
		}
	}).restartable())
	fetchModelContent;

	/**
	 * Loads the count from list response
	 * Override Task:
	 * - Loading count from list response without request to BE.
	 */
	@(task(function* fetchModelCount() {
		return yield this.lastResponseMeta.total_count;
	}).restartable())
	fetchModelCount;

	@(task(function* (alerts) {
		if (this.alertService.isMIMImpactsEnabled) {
			yield this.alertService.mapIncidentToAlerts.perform(alerts);
		}
	}).drop()) loadIncidentType;

	/**
	 * Loads asset for list page
	 */
	@(task(function* (alerts) {
		if (this.currentAccount.isD42Enabled) {
			// Collect all unique business service IDs from all alerts
			const allBusinessServiceIds = new Set();
			const alertServiceMap = new Map(); // Map alert ID -> array of service IDs
			
			alerts.forEach((alert) => {
				const businessServiceIds = alert.businessServiceIdArray;
				if (businessServiceIds.length) {
					alertServiceMap.set(alert.id, businessServiceIds);
					businessServiceIds.forEach(id => allBusinessServiceIds.add(id));
				}
			});
			
			if (allBusinessServiceIds.size > 0) {
				// Single API call with all IDs
				const allServices = yield this.servicesService.getD42BusinessServiceDetails.perform(
					Array.from(allBusinessServiceIds).join(',')
				);
				
				// Create a map of service ID -> service record for quick lookup
				const serviceMap = new Map();
				allServices.forEach(service => {
					serviceMap.set(service.id, service);
				});
				
				// Distribute services to their respective alerts
				alerts.forEach((alert) => {
					const serviceIds = alertServiceMap.get(alert.id);
					if (serviceIds) {
						const alertServices = serviceIds
							.map(id => serviceMap.get(id.toString()))
							.filter(Boolean);
						alert.assets.clear();
						alert.assets.pushObjects(alertServices);
					}
				});
			}
		} else {
			// Non-D42: Use existing flow
			const alertIds = [];
			alerts.forEach((alert) => {
				if (alert.assets.length) {
					alertIds.push(alert.id);
				}
			});
			if (alertIds.length) {
				yield this.servicesService.getServiceWithIds.perform(alertIds, {
					module_name: AMS_NAMESPACE,
					reqType: 'associations',
					forList: this.isArchivedView ? 'archived_alerts' : 'alerts',
					primary: true
				});
			}
		}
	}).drop()) loadAssets;

	@(task(function* (alerts) {
		const forgottenAgents = [];

		alerts.forEach((alert) => {
			if (alert.acknowledgedBy != null) {
				if (`${alert.acknowledgedBy}` === this.systemUser.id) {
					return;
				}
				const agent = this.agentsGroupsService.getAgent(alert.acknowledgedBy);
				if (!agent) {
					forgottenAgents.push(alert.acknowledgedBy);
				}
			}
		});
		const forgottenUserIds = new Set(forgottenAgents);
		yield this.agentsGroupsService.getForgottenUsers.perform([
			...forgottenUserIds,
		]);
	}).drop()) loadAcknowledgedBy;

	/**
	 * Loads Monitoring sources for Icons in list page
	 */
	@(task(function* () {
		yield this.store.findAll('source');
	}).drop())
	loadMonitoringSources;

	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			tableConfig: TABLE_CONFIG,
			abilities: {
				canView: ['view_alerts'],
				canPerformBulkAction: ['manage_alerts'],
				canEdit: ['manage_alerts'],
				canDelete: ['manage_alerts'],
				canCreateAndUpdateView: ['view_alerts'],
				canShareView: ['view_alerts'],
				canManageView: ['manage_alerts'], // This following condition will be checked manage_alerts or view_alerts with view.userId === currentUser.userId
			},
			scopedAbilities: {},
			options: {
				showRtsAutoRefreshNotifications: true,
				exportUnsupportedViews: ['deleted'],
				bannerSupportedViews: ['deleted', 'archived'],
				tablePaddingRequiredViews: ['deleted'],
				isModuleFormFieldsNotRequired: true,
			},
		};
		super(opts, ...arguments);

		const systemUser = this.store.peekRecord('user', this.currentAccount.systemUser?.id);
		if (this.currentAccount.systemUser?.id && !systemUser) {
			this.store.pushPayload({
				user: this.currentAccount.systemUser
			});
			this.systemUser = this.store.peekRecord('user', this.currentAccount.systemUser?.id);
		}

		this.setModelViewMeta.perform();
		// TODO: Remove teh below line once BE integrated. The below is to fix views side panel tick mark alignment issues. Also css added to list.scss
		this.viewList.burgerMenuCustomClass = `${this.viewList.burgerMenuCustomClass} alerts-view-menu-container`;
		this.setViewPreferences();
		this.loadMonitoringSources.perform();
		this.setFromFieldsSchema();
	}

	setViewPreferences() {
		const userViewPref = this.currentUser.preferences[`${this.module}_ui_preference`] || COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES.table;
		this.currentUser.setPreferredTableView(this.module, userViewPref);
	}

	setFromFieldsSchema() {
		const fieldsAvailability = {
			workspace_id: this.currentAccount.isMultiWorkspaceMode,
			asset_id: this.currentAccount.hasFeature('service_awareness'),
		};
		/**
		 * This condition filters the fields in ALERT_FILTER_FORM based on whether the fieldsConditionalAvailability's each key's value is either undefined or truthy
		 *
		 * undefined --> it should be present all the times
		 * truthy --> that field should present only if particular condition satisfies
		 */


		const alertFilterForm = this.currentAccount.isD42Enabled ? ALERT_FILTER_FORM_D42 : ALERT_FILTER_FORM;
		const formFields = alertFilterForm.fields.filter((field) => {
			const standardAvailability = fieldsAvailability[field.name] === undefined || fieldsAvailability[field.name];
			if (field.name === 'suppressed') {
					return standardAvailability && this.currentAccount.hasTempFeature('itom_list_view_enabled');
			}
			return standardAvailability;
    });
		let schema = fieldsBuilder(
			formFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			this.formCallback.bind(null, {
				module: this.module,
			})
		);
		translatePaths(schema, this.intl);
		this.filterFormSchema = { ...alertFilterForm, ...schema };
		if (this.currentAccount.isMultiWorkspaceMode) {
			this.workspaceChoices = this.filterFormSchema.fields.findBy(
				'name',
				'workspace_id'
			)?.choices;
		}
	}

	onAlertAutoUpdated(alertIds) {
		this.model?.forEach((alert) => {
			const isAutoUpdateRow = alertIds.includes(alert.id);
			if (isAutoUpdateRow) {
				set(alert, 'isAutoUpdated', isAutoUpdateRow);
			}
		});
	}

	resetAutoUpdateIcon() {
		this.model?.forEach(
			(entity) => entity.isAutoUpdated && set(entity, 'isAutoUpdated', false)
		);
	}

	refreshModel() {
		getOwner(this).lookup(`route:${this.modulePlural}.view.show`).refresh();
	}

	@action
	isManagingAlertsAllowed(selectedRows) {
		const selectedAlertWSId = getDataFromAlert(selectedRows, 'workspaceId');
		return this.currentUser.hasAbility('manage_alerts', selectedAlertWSId);
	}

	@action
	onAutoRefreshReload() {
		this.resetAutoUpdateIcon();
		this.refreshModel();
	}
	// This will be called when ever we change the per page count from dropdown in pagination.
	@action
	onPerPageCountChange() {
		// Always reset page to 1 on per page change
		this.alertService.pageParamsPref = {
			...(this.alertService?.pageParamsPref || {}),
			page: 1,
			per_page: this.perPage,
		};

		this.resetAutoUpdateIcon();
		this.updateIndexPage({
			...this.queryParams,
			page: 1,
			per_page: this.perPage,
		});
		this.moveFocusToTableAfterDataLoad = true;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.systemUser?.unloadRecord();
	}
}
