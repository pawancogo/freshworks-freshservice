import TCPRListComponent from 'freshservice/Class/components/tcpr/list';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/requests/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/journeys/requests/table-config';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { tracked } from '@glimmer/tracking';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { reads } from 'macro-decorators';

// TODO: Write a parent ListComponent to TCPRListComponent and extend it here
export default class JourneyRequestsList extends TCPRListComponent {
	@service fetch;
	@service exceptionHandler;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service('sockets.journey-requests-list-rts') rtsInstance;
	@service logger;

	@reads('args.modelParams') modelParams;

	@tracked showBulkFailureModel;
	@tracked errorObj;
	@tracked messagePort;
	@tracked isReactViewQueryFormLoading;

	get reactViewQueryFormComponentMap() {
		return REACT_COMPONENTS_MAP.journeys.journey_requests_filter;
	}

	constructor(owner, ...args) {
		const currentAccount = owner.lookup('service:currentAccount');
		const hasAdvancedFilters = currentAccount.hasTempFeature('esm_jr_contextual_fields');

		const moduleConfig = hasAdvancedFilters
			? { ...MODULE_CONFIG,
				tableViewPreferenceURL: 'employee_journeys/requests/v2/set_view_preference',
				tableHeadersPreferenceSaveURL: 'employee_journeys/requests/v2/headers'
			}
			: MODULE_CONFIG;

		const opts = {
			moduleConfig,
			tableConfig: TABLE_CONFIG,
			abilities: {
				canView: ['view_journey_requests'],
				canEdit: ['edit_journey_requests'],
				canPerformBulkAction: ['edit_journey_requests'],
			},
			options: {
				isModuleFormFieldsNotRequired: hasAdvancedFilters
			}
		};

		super(opts, owner, ...args);

		this.isReactViewQueryFormLoading = true;
		this.initRTS();
	}

	initRTS() {
		this.rtsInstance.initializeRTSConnection();

		this.router.on('routeWillChange', this.rtsInstance.resetUpdates);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.rtsInstance.closeRTSConnection(shouldCloseSocket);
			this.router.off('routeWillChange', this.rtsInstance.resetUpdates);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		} catch(error) {
			/* eslint-disable no-console */
			this.logger.error("Destroy RTS ERROR:", error.message);
		}
	}

	get isFilterApplied() {
		return !!this.args.modelParams.query_hash;
	}

	get isAllView() {
		return this.args.modelView.id === this.moduleConfig.allEntityView;
	}

  get requestStatusUpdates() {
    this.logger.info('[RTS] prop to hold the updates', this.rtsInstance.requestStatusUpdates);
    return this.rtsInstance?.requestStatusUpdates || [];
  }

	get workspaceId() {
		return this.currentAccount.isMultiWorkspaceMode ? GLOBAL_WORKSPACE_DISPLAY_ID : PRIMARY_WORKSPACE_DISPLAY_ID;
	}

	get tModulePluralCapitalized() {
		return this.intl.t(`fs.modules.${MODULE_CONFIG.modulePluralCapitalized}`);
	}

	get isDataLoading() {
		return this.fetchModelContent.isRunning;
	}

	get hasCancelPrivilege() {
		return this.currentUser.hasAbility('cancel_journey_requests');
	}

	get hasDeletePrivilege() {
		return this.currentUser.hasAbility('delete_journey_requests');
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get isbulkActionRunning() {
		return this.bulkAssignJourneyRequests.isRunning || this.cancelJourneyRequests.isRunning || this.deleteJourneyRequests.isRunning;
	}

	get hasAdvancedFilters() {
		return this.currentAccount.hasTempFeature('esm_jr_contextual_fields');
	}

	@action
	onAutoRefreshReload() {
		this.fetchModelContent.perform();
		this.rtsInstance.resetUpdates();
	}

	/**
	 * When the status update is done via the same user. On receiving the RTS message, 
	 * we update the status of the request in the list.
	 */
	@action
  onRequestStatusUpdate() {
    this.logger.info('[RTS] onStatus change callback', this.rtsInstance.requestStatusUpdates);
    const recentRequestStatusUpdate = this.requestStatusUpdates?.[this.requestStatusUpdates.length - 1];
    if (recentRequestStatusUpdate && !recentRequestStatusUpdate.isDifferentActor) {
      this.logger.info('[RTS] recentRequestStatusUpdate', recentRequestStatusUpdate);
			const request = this.store.peekRecord('journey-request', recentRequestStatusUpdate.model_properties.id);
			request && request.set('status', recentRequestStatusUpdate.toStatus);
    }
  }

	@(task(function * (group, agent, dropdown, selectedRows) {
		const body = {
			display_ids: selectedRows.map((row) => row.displayId),	// getting array of displayIds
			owner_id: +agent.id
		}
		if(group.id) {
			body.group_id = +group.id;
		}
		try {
			yield this.fetch.request(`journeys/requests`, { method: 'PATCH', body }, false, 'journey').then((response) => this.bulkActionResponseHandler(response, 'assign'));
		} catch (e) {
			this.exceptionHandler.handleException(e);
		}
	})) bulkAssignJourneyRequests;

	@(task(function * (selectedRows, action) {
		try {
			const body = {
				display_ids: selectedRows.map((row) => row.displayId)	// getting array of displayIds
			}
			yield this.fetch.request('journeys/requests/cancel', { method: 'POST', body }, false, 'journey').then(response => this.bulkActionResponseHandler(response, action));
		} catch (e) {
			this.exceptionHandler.handleException(e);
		}
	})) cancelJourneyRequests;

	@(task(function * (selectedRows, action) {
		try {
			const ids = selectedRows.map((row) => row.displayId).join(',');	// getting comma separated displayIds
			yield this.fetch.request(`journeys/requests?ids=${ids}`, { method: 'DELETE' }, false, 'journey').then((response) => this.bulkActionResponseHandler(response, action));
		} catch (e) {
			this.exceptionHandler.handleException(e);
		}
	})) deleteJourneyRequests;

	@action
	confirmBulkAction(selectedRows, action) {
		switch (action) {
			case 'cancel':
				this.cancelJourneyRequests.perform(selectedRows, action);
				break;
			case 'delete':
				this.deleteJourneyRequests.perform(selectedRows, action);
				break;
		}
	}

	formatBulkFailureErrors(errors) {
		if (!errors?.length) {
			return [];
		}
		const storeRequests = this.store.peekAll(this.moduleConfig.module);
		return errors
			.map((error) => ({
				title: error.message ?? '',
				failedRequests: (error.display_ids || []).map((displayId) =>
					storeRequests.findBy('displayId', displayId)
				).filter(Boolean)
			}))
			.filter((section) => section.failedRequests.length);
	}

	@action
	bulkActionResponseHandler(response, action) {
		if (response?.failed_count) {
			this.flashMessages.danger(null, { 
				messages: this.getErrorToasterMessage(action, response.failed_count), sticky: true 
			});
			this.errorObj = {
				errors: this.formatBulkFailureErrors(response.errors || []),
				count: response.failed_count,
				action
			};

		} else if (response && response.success_count === response.total_count) {
			this.flashMessages.success(
				this.intl.t(`fs.journeys.journey_requests.bulk_actions.${action}`, {
					count: response.success_count
				})
			);
		} else {
			this.flashMessages.danger(response?.errors[0].message || response?.message);
		}
		if (response?.success_count) {
			this.fetchModelContent.perform();
		}
	}

	@action
	getErrorToasterMessage(action, count) {
		return [
			{
				link: {
					class: 'pr0',
					text: this.intl.t('fs.journeys.journey_requests.n_requests', { count: count }),
					action: this.toggleBulkFailureModel.bind(this)
				}
			},
			{
				text: this.intl.t(`fs.journeys.journey_requests.bulk_actions.error.${action}`)
			}
		]
	}

	@action
	toggleBulkFailureModel() {
		this.showBulkFailureModel = !this.showBulkFailureModel;
	}

	get selectedViewInfo() {
		const viewModel = this.args.modelView;
		if (!viewModel) return {};

		const viewJson = {
			...viewModel.toJSON(),
			is_dirty: viewModel.hasDirtyAttributes
		};

		// In view model, only one out of queryHash and advancedQueryHash is not being maintained. So we need to set the other one to null before sending to react component.
		if(this.modelParams.advanced_query_hash || !(this.modelParams.query_hash) && viewJson.advancedQueryHash) {
			viewJson.queryHash = null;
		} else if(this.modelParams.query_hash || !(this.modelParams.advanced_query_hash) && viewJson.queryHash) {
			viewJson.advancedQueryHash = null;
		}

		return viewJson;
	}

	@action
	eventLifecycleCallback(message, messagePort) {
		if (message?.action === LIFECYCLE_EVENTS.componentMounted) {
			this.messagePort = messagePort;
			this.isReactViewQueryFormLoading = false;
			document.getElementById(
				this.reactViewQueryFormComponentMap.selectorId
			).style.display = 'block';
		}
	}

	@action
	handleFilterChange() {
		this.messagePort.postMessage({
			action: 'updateViewParams',
			payload: { viewInfo: this.selectedViewInfo, isViewLoading: this.moduleService.isViewLoading }
		});
	}

	@action
	onFilterSubmit(queryHash, isReset, options = {}) {
		if (isReset) {
			document.querySelector('#view-action-discard')?.click();
		} else {
			this.viewQueryFormCallback(queryHash, options.advanced);
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
		this.rtsInstance.closeRTSConnection();
  }
}
