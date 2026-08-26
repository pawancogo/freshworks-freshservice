import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { action, set } from '@ember/object';
import { task, all as taskAll } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { PIR_FILTER_FORM } from 'freshservice/constants/post-incident-reports/table-filter-form';
import {
	MODULE_CONFIG,
	TABLE_CONFIG,
	DEFAULT_QUERY_HASH,
} from 'freshservice/constants/post-incident-reports/list';
import { isITWorkspaceType } from 'freshservice/utils/workspace';

export default class ModulePostIncidentReports extends Component {
	perPage = TABLE_CONFIG.PER_PAGE;
	moduleConfig = MODULE_CONFIG;
	module = MODULE_CONFIG.module;

	formCallback = FORM_CALLBACKS['pirListFilter'];
  @reads('args.selectedView') selectedView;
	@reads('args.modelParams') modelParams;

	@tracked headers;
	@tracked model;
	@tracked meta;
	@tracked showCreateModal = false;
	@tracked showFilterSidebar = true;
	@tracked filterFormSchema;
	@tracked triggerFormSchemaRefresh = false;

	@service flashMessages;
	@service intl;
	@service store;
	@service router;
	@service agentsGroups;
	@service currentAccount;
	@service currentUser;
	@service workspaces;
	@service('locations') locationsService;

	get isPirListLoading() {
		return this.initTask.isRunning;
	}

	get isPirTableLoading() {
		return this.fetchModelContent.isRunning;
	}

	get sortedColumns() {
		return TABLE_CONFIG.SORTABLE_COLUMNS(this.intl);
	}

	get enableDragDropFreezeColumns() {
		return !TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN.hidden;
	}

	get columns() {
		return tableHeadersBuilder({
			headers: this.headers.filter(
				({ name }) => name !== 'display_id'
			),
			tableConfig: TABLE_CONFIG,
			checkboxColumn: false,
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		});
	}

	get filteredFields() {
		return this.filterFormSchema.fields?.map((field) => {
			return { fieldName: field.name, fieldType: field.fieldType };
		});
	}

	get canCreatePIR() {
		const privilegedWorkspaces = this.currentUser.userData.privileged_workspaces?.['create_post_incident_report'];
		return this.workspaces.getCurrentUserWorkspaces()?.some(ws => {
			return isITWorkspaceType(ws) && privilegedWorkspaces?.some(wsId => wsId === +ws.id);
		});
	}

	@task(function* () {
		const queryParamsNew = this.modelParams || {};
		const [headers] = yield taskAll([
			this.fetchHeaders(),
			this.fetchModelContent.perform(queryParamsNew),
			this.loadAgentsGroups.perform(),
		]);
		this.headers = headers;
	})
	initTask;

	@task(function* () {
		yield this.agentsGroups.taskInstance;
		this.setFromFieldsSchema();
	})
	loadAgentsGroups;

	@(task(function* (params) {
		const results = yield this.store
			.query(MODULE_CONFIG.module, { ...params })
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});

		if (results) {
			this.model = results.toArray?.() || [];

			const meta = results.meta || {};

			this.meta = {
				count: meta.total_count || 0,
				page: meta.current,
				...meta,
			};

			run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
		}
	}).restartable())
	fetchModelContent;

	constructor() {
		super(...arguments);
		this.initTask.perform();
		this.allWorkspace = translatePaths(ALL_WORKSPACES_OPTION, this.intl);
	}

	setFromFieldsSchema(triggerRefresh) {
		let pirFilterFormFields = translatePaths(PIR_FILTER_FORM, this.intl);
		const fieldsUnavailability = {
      workspace_id: !this.currentAccount.isMultiWorkspaceMode,
    };
		let filteredFields = [];
		pirFilterFormFields.fields.forEach((field) => {
			const { name, tempFeature } = field;
			if (
				!fieldsUnavailability[name] &&
				(!tempFeature ||
					this.currentAccount.hasTempFeature(tempFeature))
			) {
				// Change Global workspace to All Workspaces as we are passing custom form schema in view-query-form component
				if (name === 'workspace_id') {
					this.handleWorkspaceField(field);
				}
				filteredFields.push(field);
			}
		});
		
		let schema = fieldsBuilder(
			filteredFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroups,
			this.locationsService,
			this.formCallback.bind(null, {
				module: this.module,
			})
		);
		this.filterFormSchema = { ...pirFilterFormFields, ...schema };
		if (triggerRefresh) {
			this.triggerFormSchemaRefresh = !this.triggerFormSchemaRefresh;
		}
	}

/**
 * Populates the given field with workspace choices.
 * This method iterates over active workspaces and formats them into a specific structure.
 * If a workspace matches the GLOBAL_WORKSPACE_DISPLAY_ID, it is treated as a global workspace.
 * The global workspace is modified to have a specific name and logo, and it is placed at the beginning of the choices array.
 *
 * @param {Object} field - The field object where the 'choices' property will be set.
 */
handleWorkspaceField(field) {
    const workspaceChoices = this.workspaces.activeWorkspaces.reduce(
        (acc, workspace) => {
            const workspaceChoice = {
                id: +workspace.id,
                name: workspace.name,
                workspace_logo: workspace.workspaceLogo || workspace.workspace_logo,
                preferences: workspace.preferences,
            };

            if (workspace.id == GLOBAL_WORKSPACE_DISPLAY_ID) {
                // Rename and set logo for the global workspace
                workspaceChoice.name = this.allWorkspace.name;
                workspaceChoice.workspace_logo = this.allWorkspace.workspaceLogo;
                // Add the global workspace at the beginning of the array
                acc.unshift(workspaceChoice);
            } else {
                acc.push(workspaceChoice);
            }

            return acc;
        },
        []
    );

    set(field, 'choices', workspaceChoices);
}

	fetchHeaders() {
		return this.store.findAll('post-incident-report-table-header');
	}

	@action
	setPageNav({ page }) {
		this.args.updateIndexPage({ ...this.modelParams, page });
	}

	@action
	shortcutsHandler(rows, rowAction) {
		switch (rowAction?.action) {
			case 'prev':
				this.modelParams.page > 1 && this.setPageNav({ page: this.modelParams.page - 1 });
				break;

			case 'next':
				this.modelParams.page < this.meta?.last && this.setPageNav({ page: this.modelParams.page + 1 });
				break;

			case 'enter':
				this.router.transitionTo(
					'tickets.show.post-incident-report.show',
					rows.get('ticketId')
				);
				break;
		}
	}

	@action
	columnCustomizerCallback({ headers }) {
		this.headers = headers;
	}

	@action
	sortPaginate({ dir, sortBy }) {
		this.args.updateIndexPage({
			...this.modelParams,
			order_by: sortBy,
			order_type: dir,
		});
	}

	@action
	toggleSidebar() {
		this.showFilterSidebar = !this.showFilterSidebar;
		// reset drag handlers when there is a toggle
		window.dispatchEvent(new Event('table-adjust'));
	}

	@action
	queryFormCallback(queryHash) {
		this.selectedView.queryHash = queryHash;
		this.args.updateIndexPage({
			...this.modelParams,
			query_hash: queryHash.fs_toJSON?.(),
			page: 1,
		});
	}

	@action
	toggleCreateModal(isShow) {	
		this.showCreateModal = isShow;
	}
  
	/**
	 * This action is triggered when the filter toggle button is clicked.
	 * It selects the filter toggle element in the DOM using its ID 'view-query-form-trigger'.
	 * It performs calculations or adjustments based on the dynamic banner's position or visibility.
	 */
	@action
	onFilterToggleInsert() {
		const filterToggleEl = document.querySelector('#view-query-form-trigger');
		hookDynamicBannerBasedCalc(filterToggleEl);
	}

	/*
	* Overriding view query form reset functionality to match the reset functionality.
	* Since we are passing customFormSchema, reset behavior is deviated from the Ember pattern,
	* hence we are overriding it.
	*/
	@action
	discardCallback() {
		this.selectedView.queryHash = DEFAULT_QUERY_HASH;
		this.args.updateIndexPage({
			...this.modelParams,
			query_hash: DEFAULT_QUERY_HASH.fs_toJSON?.(),
			page: 1,
		});
		this.setFromFieldsSchema(true);
		let applyFilterBtn = document.querySelector(
			'.module-view-query-form-submit'
		);
		applyFilterBtn && applyFilterBtn.classList.toggle('disabled', true);
	}
}
