import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { run, schedule } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { SERVICE_COMPONENTS, workspaceIdFromUrl } from 'freshservice/utils/status-page';
import { getFilterObject } from 'freshservice/utils/common';
import { isITWorkspaceType } from 'freshservice/utils/workspace';

export default class StatusPageServiceSettingsAddServices extends Component {
	perPage = 30;

	@service currentAccount;
	@service currentUser;
	@service store;
	@service flashMessages;
	@service intl;
	@service fetch;
	@service workspaces;

	@tracked searchText = '';
	@tracked dropdownDOMRef = null;
	@tracked serviceList = A([]);
	@tracked meta = null;
	@tracked page = 1;
	@tracked selectedServices = A([]);
	@tracked isSelectAll = false;
	@tracked indeterminateSelection = false;
	@tracked showCancelDialog = false;
	@tracked workspaceOptions = A([]);
	@tracked selectedWorkspace = null;

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get isCrossWorkspaceServiceEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_xws_svccfg');
	}

	get shouldShowWorkspaceDropdown() {
		return (
			this.isCrossWorkspaceServiceEnabled &&
			this.currentAccount.isMultiWorkspaceMode &&
			this.workspaceOptions.length > 1
		);
	}

	get isWorkspaceSearchEnabled() {
		return this.workspaceOptions.length > 7;
	}

	get privilegedWorkspaceIds() {
		//For playGod users, we need to display all workspaces irrespective of whether they have privilege workspaces access to it or not
		if (this.currentUser.isPlayGod || this.currentUser.isWSPlayGod) {
			const allActiveWorkspaces = this.workspaces.activeWorkspaces || [];
			return allActiveWorkspaces
				.filter(workspace => isITWorkspaceType(workspace))
				.map(workspace => Number(workspace.id));
		}
		return this.currentUser.getPrivilegedWorkspaceIds('manage_status_page_configs');
	}

	constructor() {
		super(...arguments);

		if (
			this.isCrossWorkspaceServiceEnabled &&
			this.currentAccount.isMultiWorkspaceMode
		) {
			this.workspaceOptions = A(this.workspaces.activeWorkspaces
				.filter(({ id }) => this.privilegedWorkspaceIds.includes(Number(id)) && Number(id) !== 1));

			this.selectedWorkspace = this.workspaceOptions.find(
				(ws) => Number(ws.id) === Number(workspaceIdFromUrl())
			);
		}
	}

	@task(function* () {
		if (this.isItamEnabled) {
			// NEW: ITAM Business Service flow
			const additionalParams = this.searchText
				? `&advanced=name+CONTAINS+("${encodeURIComponent(this.searchText)}")`
				: '';

			const url = `itam/businessservice/autocomplete?page=${this.page}&page_size=${this.perPage}${additionalParams}`;

			try {
				const itamResponse = yield this.fetch.request(url);

				// Transform ITAM results to service list format
				this.serviceList = A((itamResponse.results || []).map(item => ({
					id: item.id,
					name: item.text,
					displayId: item.id,
					workspaceId: item.workspace_id
				})));

				this.selectedServices = A(SERVICE_COMPONENTS.getSelectedServices(
					this.serviceList,
					this.args.components,
					true // Use ITAM IDs (external_entity_id)
				));

				// Handle pagination
				this.meta = {
					total: itamResponse.pagination?.total_count ?? itamResponse.pagination?.count ?? this.serviceList.length,
					hasMore: itamResponse.pagination?.more ?? false,
					page: this.page,
					per_page: this.perPage
				};
			} catch (error) {
				// Provide more specific error message based on error type
				let errorMessage = this.intl.t('fs.status_page.errors.itam_service_fetch_failed');

				if (error.status === 403 || error.status === 401) {
					errorMessage = this.intl.t('fs.status_page.errors.itam_service_permission_denied');
				} else if (error.status === 404) {
					errorMessage = this.intl.t('fs.status_page.errors.itam_service_not_found');
				} else if (error.status >= 500) {
					errorMessage = this.intl.t('fs.status_page.errors.itam_service_unavailable');
				}

				this.flashMessages.danger(errorMessage);
				this.serviceList = A([]);
				this.meta = null;
			}
		} else {
			// EXISTING: Freshservice ITIL Service flow with cross-workspace support
			const queryParams = {
				page: this.page,
				per_page: this.perPage,
				search: this.searchText || undefined,
				reqType: 'associations',
				module_name: 'status-pages'
			};

			if (this.currentAccount.isMultiWorkspaceMode) {
				const workspaceId = this.selectedWorkspace?.id || workspaceIdFromUrl();
				queryParams.query_hash = getFilterObject('workspace_id', 'is_in', [Number(workspaceId)]);
			}

			//Fetching the list of initial list of services.
			const serviceList = yield this.store.query('service', queryParams).catch((error) => {
				let errorMessageKey = 'fs.errors.something_went_wrong';
				const validationError = error.errors?.[0]?.detail;
				if (validationError?.field && validationError?.code) {
					errorMessageKey = `fs.status_page.errors.${validationError.field}.${validationError.code}`;
				}
				this.flashMessages.danger(this.intl.t(errorMessageKey));
				return [];
			});

			this.serviceList = A(serviceList);
			this.selectedServices = A(SERVICE_COMPONENTS.getSelectedServices(
				this.serviceList,
				this.args.components,
				false // Use legacy IDs (external_display_id)
			));
			this.meta = serviceList.meta;
		}
	}).drop() loadServices;

    @action
    onPageChange(page) {
        this.page = page;
        this.loadServices.perform();
    }

    @action
    onOpen() {
        this.page = 1;
        this.loadServices.perform();
    }

    @action
    onCancel() {
        this.page = 1;
        this.args.onCancel?.();
    }

    @action
    onSave(selectedServices) {
        this.page = 1;
        this.args.onSave?.(selectedServices);
    }

    @action
    onSearchAction(term) {
        this.page = 1;
        this.searchText = term;
        this.loadServices.perform();
    }

    @action
    onWorkspaceChange(workspace) {
        this.selectedWorkspace = workspace;
        this.page = 1;
        this.loadServices.perform();
    }

    @action
    triggerInsertCallback(dropdown) {
        // once the services dropdown is inserted by default we are opening the dropdown and loading the services.
        schedule('afterRender', () => {
            dropdown.actions.open();
            run.later(() => document.querySelector('.add-group-container')?.scrollIntoView({behavior: 'smooth'}), 100);
        });
    }
}
