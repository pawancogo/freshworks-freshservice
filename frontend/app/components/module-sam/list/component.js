import Component from '@ember/component';
import { inject as service } from '@ember/service';
import Table from 'ember-light-table';
import { get, set, computed } from '@ember/object';
import { later } from '@ember/runloop';
import { htmlSafe } from '@ember/template';
import { tracked } from '@glimmer/tracking';
import { openUrl, jsonStringify, safeJsonParse } from 'freshservice/utils/common';
import { notEmpty, empty, and, equal, not } from '@ember/object/computed';
import { DEFAULT_FILTER, DISCOVERED_VIEW_FILTER} from 'freshservice/constants/sam/list-filter';
import { DISCOVERED, IN_REVIEW, SAAS_MANAGEMENT_PLANS, EMPTY_STATE_CONFIG, EMPTY_STATE_DISCOVER_ASSETS_CONFIG } from 'freshservice/constants/sam/sam-constants';

const PER_PAGE = 50;

export default Component.extend({
  classNames: ['sam sam-new-layout'],

  store: service(),
  router: service(),
  fetch: service(),
  flashMessages: service(),
  currentUser: service(),
  currentAccount: service(),
  emptyState: service(),

  perPage: PER_PAGE,
  activeTab: DISCOVERED,
  categoryList: null,
  categoryToChange: null,
  searchTerm: null,
  searchEnabled: true,
  showBanner: true,
	showInsightModal: false,

  hasSelection: notEmpty('table.selectedRows'),

  isSearchEmpty: empty('searchTerm'),

  viewNotRestricted: empty('view'),

  isDiscoveredView: equal('view', 'discovered'),

  showExport: and('viewAssetPermission', 'viewNotRestricted', 'isSearchEmpty', 'canExport'),

	showSearch: and('searchEnabled', 'viewNotRestricted'),

	isListView: not('isDiscoveredView'),

  showSidebar: and('isSidebarEnabled', 'viewNotRestricted', 'isListView'),

  toggleModal: tracked({ value: false }),

  meta: computed('model', function() {
    let meta, count, dashboardCardAttrs = null;

    if (this.model && this.model.get('meta')) {
			count = this.model.get('meta').count;
			dashboardCardAttrs = this.model.get('meta')
      meta = {
				count,
				dashboardCardAttrs,
        totalPages: Math.ceil(parseInt(count) / this.perPage)
      }
    }

    return meta;
  }),

  classifySoftwareDescHeader: computed('isDiscoveredView', function() {
    return this.isDiscoveredView
      ? this.intl.t('fs.applications.classify_software')
      : this.intl.t('fs.applications.assign_owner_header');
  }),

  noRecordsTxt: computed('view', function() {
    return this.view
      ? this.intl.t('fs.applications.insights_view_empty_text')
      : this.intl.t('fs.applications.list.no_data_in_view');
  }),

  manageAssetPermission: computed(function() {
    return this.currentUser.hasAbility('manage_ci');
  }),

  viewAssetPermission: computed(function() {
    return this.currentUser.hasAbility('view_ci');
  }),

  hasContractFeature: computed(function() {
		return this.currentAccount.hasFeature('contract');
	}),

  viewContractPermission: computed(function() {
    return this.hasContractFeature && this.currentUser.hasAbility('view_contracts');
  }),

	hasProductDirectoryIntegration: computed(function() {
		return this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial');
	}),

	isSaasManagementDisabled: computed(function() {
		return !SAAS_MANAGEMENT_PLANS.includes(this.currentAccount.subscription.subscription_plan);
	}),

  filterData: computed('filter', function() {
    return this.filter ? this.filter : '';
  }),

  workspaceId: computed('filter', 'currentAccount.isMultiWorkspaceMode', function() {
    if(this.currentAccount.isMultiWorkspaceMode) {
      const queryParams = safeJsonParse(this.filter);
      const workspaceFilter = queryParams?.find(obj => obj['condition'] === 'workspace_id');
      return workspaceFilter ? +workspaceFilter.value : false;
		}
		return false;
  }),

  canExport: computed('workspaceId', function() {
    return this.currentUser.hasAbility('export_ci', this.workspaceId);
  }),

  // This has to be changed according to applied filter's result
  exportPayload: computed('model', function() {
    return {
      export_type: 'applications',
      filter: this.router.currentRoute.queryParams.filter || jsonStringify(DEFAULT_FILTER)
    };
  }),

  nextPageDisabled: computed('meta.count', function() {
    return this.meta && (this.meta.totalPages === 0 || this.page === this.meta.totalPages);
  }),

  isSelectAllEnabled: computed('table', function() {
    return this.get('meta.count') > 0;
  }),

	productDirectoryIntegration:computed('currentAccount', function() {
		return this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial');
  }),

	softwareTitle: computed('activeTab','isDiscoveredView',function(){
		let statusText = this.get('intl').t(`fs.applications.list.status_map.${this.activeTab}`);
		let softwareTitle;
		if(this.isDiscoveredView){
			softwareTitle = this.activeTab == IN_REVIEW ? this.get('intl').t('fs.applications.list.software_in_review') : this.get('intl').t('fs.applications.list.software_list_title', {status : statusText});
	  }else{
			softwareTitle = this.get('intl').t('fs.applications.list.software_list');
		}
		return softwareTitle;
	}),


  columns: computed('searchTerm', 'filter', 'loadModelData.lastPerformed.isFinished', 'activeTab', 'hasProductDirectoryIntegration', function() {
    const isSortable = !this.searchTerm;
    const _sync_status_col = {
			label: this.get('intl').t('fs.applications.list.sync'),
			valuePath: 'softwareStatus',
			sortable: false,
			width: '136px',
			isTranslate: false,
			cellComponent: 'module-sam/light-table-components/sync-status',
			cellClassNames: 'sync-status',
			classNames: 'software-status-header',
			isLoaded: this.loadModelData.lastPerformed.isFinished,
			svgMapping: {
				IN_PROGRESS: 'refresh-combined',
				SUCCESS: 'green-circle-tick',
				FAILED: 'cross-red',
				INCOMPLETE: 'cross-red',
			},
			badgeMapping: {
				IN_PROGRESS: 'blue',
				SUCCESS: 'success',
				FAILED: 'error',
				INCOMPLETE: 'error',
			},
			transKeysForHeader: {
				IN_PROGRESS: 'fs.applications.new_insights.hover_views.in_progress',
				SUCCESS: 'fs.applications.new_insights.hover_views.success',
				FAILED: 'fs.applications.new_insights.hover_views.failed',
				INCOMPLETE: 'fs.applications.new_insights.hover_views.failed',
			}
		};
		const _columns = [  {
        label: '',
        valuePath: 'isSelected',
        sortable: false,
        hidden: !this.manageAssetPermission,
        cellComponent: 'module-sam/light-table-components/checkbox-cell',
        width: '21px',
        cellClassNames: 'check-box-cell',
        classNames: 'check-box-header'

      }, {
        label: this.get('intl').t('fs.applications.list.software'),
        valuePath: 'name',
        sortKey: 'name',
        width: '210px',
        loadLogo: this.loadModelData.lastPerformed.isFinished || this.model,
        sortable: isSortable,
				cellComponent: get(this, 'productDirectoryIntegration') ? 'module-sam/light-table-components/link-with-image' : 'module-sam/light-table-components/link',
        cellClassNames: 'software-name-cell',
        classNames: 'software-name-header'
      },
      {
        label: this.get('intl').t('fs.applications.list.status'),
        valuePath: this.manageAssetPermission ? 'statusId' : 'appStatus',
        sortKey: 'status_id',
        width: '150px',
        sortable: isSortable,
        cellComponent:  this.manageAssetPermission ? 'module-sam/light-table-components/status-inline-edit' : 'module-sam/light-table-components/formated-cell',
        cellClassNames: 'software-list-status'
      },
      {
        label: this.get('intl').t('fs.applications.list.software_category'),
        valuePath: 'category',
        sortKey: 'category',
        width: '240px',
        sortable: isSortable,
        cellComponent: 'module-sam/light-table-components/formated-cell',
        cellClassNames: 'software-list-category'
			},
			{
        label: this.get('intl').t('fs.applications.list.contract_value'),
        valuePath: 'contractValue',
        sortKey: 'contract_value',
        width: '240px',
				sortable: isSortable,
				hidden: (this.isDiscoveredView && this.activeTab == DISCOVERED) || !this.viewContractPermission,
        cellComponent: 'module-sam/light-table-components/contract-value-cell',
        cellClassNames: 'contract-value-cell'
      },
      {
        label: this.get('intl').t('fs.common.source'),
        valuePath: 'sources',
        width: '150px',
        sortable: false,
        hidden: !this.productDirectoryIntegration,
        cellComponent: 'ui-components/ui-pills'
      },
      {
        label: this.get('intl').t('fs.common.managed_by'),
        valuePath: 'managedBy.name',
        sortKey: 'managed_by',
        width: '180px',
        sortable: false,
        cellComponent: this.manageAssetPermission ? 'module-sam/light-table-components/managed-by-edit' : 'module-sam/light-table-components/link',
        cellClassNames: 'software-managed-by'
      },
      {
        label: this.get('intl').t('fs.applications.detail.visuals.users'),
        valuePath: 'userCount',
        sortKey: 'users_count',
        width: '105px',
        sortable: isSortable,
        cellComponent: 'module-sam/light-table-components/formated-cell'
      },
      {
        label: this.get('intl').t('fs.applications.detail.visuals.installs'),
        valuePath: 'installationCount',
        sortKey: 'installations_count',
        width: '105px',
        sortable: isSortable,
        cellComponent: 'module-sam/light-table-components/formated-cell'
      },
      {
        label: this.get('intl').t('fs.common.type'),
        valuePath: 'applicationType',
        sortKey: 'application_type',
        width: '120px',
        translationPath: 'fs.common',
        isTranslate: true,
        sortable: isSortable,
        cellComponent: 'module-sam/light-table-components/formated-cell'
      },
      {
        label: this.get('intl').t('fs.applications.detail.created_at'),
        valuePath: 'createdAt',
				sortKey: 'created_at',
        width: '150px',
        sortable: isSortable,
        hidden: !this.productDirectoryIntegration,
        cellComponent: 'module-sam/light-table-components/date-field'
      },
      {
        label: this.get('intl').t('fs.applications.list.manufacturer'),
        valuePath: 'manufacturer.name',
        sortKey: 'manufacturer',
        width: '180px',
        sortable: isSortable,
        cellClassNames: 'software-manufacturer-cell',
        cellComponent: 'module-sam/light-table-components/link'
      }
    ];

		if(this.hasProductDirectoryIntegration) {
			return [..._columns.slice(0, 2), _sync_status_col, ..._columns.slice(2)];
		}

		return _columns;
  }),

  table: computed('model', 'columns', function () {
		const columns = this.get('columns');
    if (this.currentAccount.isMultiWorkspaceMode) {
      columns.push({
        label: this.get('intl').t('fs.common.workspace'),
        valuePath: 'workspace',
        width: '180px',
        sortable: true,
        sortKey: 'workspace_id',
        cellComponent: 'module-sam/light-table-components/workspace'
      })
    }

    let table = Table.create({columns, rows: this.model});
    let sortColumn = table.get('allColumns').findBy('valuePath', this.get('sortBy'));

    if (sortColumn) {
      sortColumn.set('sorted', true);
      sortColumn.set('ascending', this.dir === 'asc' ? true : false);
    }

    return table;
  }),

  noSoftwareFound: computed('model', 'model.length', 'showSoftwareList', 'searchTerm', 'filterData' , function() {
    return (this.filterData === 'all'
            && this.model
            && this.model.length === 0
            && this.get('showSoftwareList')
            && !this.searchTerm);
  }),

  showSoftwareList: computed('model', function() {
    return this.currentUser.hasAbility('view_ci') && !this.currentAccount.subscription.non_asset_plan;
  }),

  /**
   * Function: showEmptyStateOnLoad
   * Condition to show empty states module
   * If user has manage access for the module
   * If user is in trial period
   * If single workspace mode
   * If module has data loaded
   */
  showEmptyStateOnLoad: computed('model', 'model.length', 'viewNotRestricted', 'manageAssetPermission', 'emptyState.shouldShowEmptyState', 'currentAccount.hasApplicationsData', function() {
    return (this.viewNotRestricted && this.manageAssetPermission) &&
    this.emptyState.shouldShowEmptyState &&
    !this.model?.length &&
    !this.currentAccount.hasApplicationsData;
  }),
  emptyStatesConfig: computed(function () {
    let emptyStatesConfig = EMPTY_STATE_CONFIG;
    if(this.currentUser.hasAbility('manage_configuration_settings')) {
      let discoverAssetConfig = EMPTY_STATE_DISCOVER_ASSETS_CONFIG;
      emptyStatesConfig.cta.cards.unshift(discoverAssetConfig)
    }
    return emptyStatesConfig;
  }),

	didReceiveAttrs() {
		this._super(...arguments);
		//TODO: This is the hacky way to clear the
		if(!this.searchText) {
			this.set('searchTerm', null);
		}
	},

  reloadApplications() {
    this.set('isAnySelected', false);
    this.set('selectAll', false);
    this.set('page', 1);
  },

  frameQueryParams(filter, view) {
  let queryParams = {
      page: 1,
      filter: filter,
      view: view,
      dir: this.dir,
      sort_by: this.sort,
      search: this.searchTerm ? this.searchTerm : null,
      sources: this.meta?.sources
    };
    return queryParams;
  },
	callApplyFilter(filter, activeTab){
		this.reloadApplications();
		let queryParams = this.frameQueryParams(filter, DISCOVERED);
		this.set('activeTab', activeTab);
		//For List -> Discovered View, tab click as we are changing the view, doing route transition
		//Using this method for all cards until sort, category and status updates are revamped
		get(this, 'applyFilter')(queryParams, DISCOVERED);
	},
  actions: {
    toggleSidebar(toggleVal) {
      get(this, 'toggleSidebar')(toggleVal);
    },

		toggleInsightModal() {
			set(this, 'showInsightModal', !get(this, 'showInsightModal'));
		},

    closeBanner() {
      set(this, 'showBanner', false);
    },

    applyFilter(filterParams, view) {
      let queryParams = this.frameQueryParams(filterParams, view);

      this.reloadApplications();
      set(this, 'showBanner', true);
      set(this, 'filter', filterParams);
      get(this, 'applyFilter')(queryParams);

      if(view) {
        set(this, 'model', undefined);
      }
    },

    resetFilter(clearModel) {
      let defaultFilter = jsonStringify(DEFAULT_FILTER);
      let queryParams = this.frameQueryParams(defaultFilter);
      this.reloadApplications();
      set(this, 'filter', defaultFilter);
      get(this, 'resetFilter')(queryParams);

      if(clearModel) {
        set(this, 'model', undefined);
      }
    },

    cancelEvents(dropdown) {
      dropdown.actions.close();
    },

    updateStatus(statusType, dropdown) {
      let selectedRows = this.get('table.selectedRows');

			let body = {
				ids: selectedRows.map((data) => { return parseInt(data.get('id'))}),
				status_id: statusType
			};

			let options = {
				method: 'PUT',
				body
			};

      this.get('fetch').request('applications/bulk', options).then(data => {
        let succeededRecords = data.applications.succeeded;
        let failedRecords = data.applications.failed;

        get(this, 'flashMessages').success(this.get('intl').t('fs.applications.list.update_success')+" "+ succeededRecords.length+" "+this.get('intl').t('fs.applications.list.update_software'), {
          timeout: 4000,
          priority: 100,
          sticky: false,
          showProgress: true
				});

        if(failedRecords.length > 0){
             this.flashMessages.danger(this.intl.t('fs.applications.list.update_failure')+" "+ failedRecords.length+" "+this.intl.t('fs.applications.list.update_software'), {
                 timeout: 4000,
                 priority: 100,
                 sticky: false,
                 showProgress: true
             });
         }
        this.get('refresh')();
      }).catch((error) => {
            let statusChangeRestrictedAppsCount = error.applications?.failed?.filter(err => err.errors.id === 'application_ignore_status_change_restricted').length
            let updateFailureAppsCount = error.applications.failed.length - statusChangeRestrictedAppsCount;

            let intl = this.intl;
            let flashMessages = this.flashMessages;
            if(statusChangeRestrictedAppsCount > 0){
                let errorMsg = htmlSafe(intl.t('fs.applications.detail.ignore_status_change_restricted', {count: statusChangeRestrictedAppsCount}));
                flashMessages.danger(errorMsg);
            }

            if(updateFailureAppsCount>0){
                let errorMsg = intl.t('fs.applications.list.update_success')+" "+ updateFailureAppsCount+" "+intl.t('fs.applications.list.update_software')
                flashMessages.danger(errorMsg);
            }
        });

      dropdown.actions.close();
    },

    updateCategory(category) {
      let selectedRows = this.get('table.selectedRows');

      let body = {
				ids: selectedRows.map((data) => { return parseInt(data.get('id'))}),
				category: category.name
			};

			let options = {
				method: 'PUT',
				body
			};

      this.get('fetch').request('applications/bulk', options).then(data => {
        let succeededRecords = data.applications.succeeded;

        this.set('assignCategoryToggle', false);

        get(this, 'flashMessages').success(this.get('intl').t('fs.applications.list.update_success')+" "+ succeededRecords.length+" "+this.get('intl').t('fs.applications.list.update_software'), {
          timeout: 4000,
          priority: 100,
          sticky: false,
          showProgress: true
        });

        this.get('refresh')();
      });

      this.set('categoryToChange', null);
    },

    nextPageClick() {
      this.send('setPageNav', null, this.page + 1);
    },

    prevPageClick() {
      this.send('setPageNav', null, this.page - 1);
    },

    setPageNav(tableId, page) {
			if(this.isDiscoveredView ){
				let discoveredViewFilter = [Object.assign({}, DISCOVERED_VIEW_FILTER)];

				discoveredViewFilter[0].value = JSON.parse(this.filter)[0].value;

				let filter = jsonStringify(discoveredViewFilter);
				this.get('pageTransition')({ queryParams: { page, filter } });
			}else{
				this.get('pageTransition')({ queryParams: { page} });
			}

    },

    triggerSearch(text) {
      this.set('searchTerm', text);
      let search = (text) ? text : null;

      this.get('router').transitionTo('sam.index', { queryParams: { search, page: 1, dir: 'asc', sort_by: null } });
    },

    onCategoryDdInit() {
      this.set('categoryToChange', null);
    },

    onCategoryChange(category) {
      this.set('categoryToChange', category);
    },

    cellClick(column, row) {
      switch (column.sortKey) {
        case 'name':
          get(this, 'router').transitionTo('sam.show', row.content.id, {queryParams: {filter: null}});
          return;
        case 'manufacturer':
          openUrl('vendors', row.content.manufacturer.id, true);
          return;
        case 'managed_by':
          openUrl('users', row.content.managedById, true);
          return;
        default:
          return;
      }
    },

    fetchCategoryOptions(searchTerm) {
      if (searchTerm.length > 1) {
        this.store.query('applicationCategory', { 'search_term': searchTerm }).then((data) => {
          this.set('categoryList', data);
        });
      }
    },

    onAssignCategorySubmit() {
      this.send('updateCategory', this.get('categoryToChange'));
    },

    onColumnClick(column) {
      if (column.sorted) {
        this.setProperties({
          dir: column.ascending ? 'asc' : 'desc',
          sort: column.get('sortKey'),
          page: 1,
          sortBy: column.get('valuePath')
        });

        this.isAscending = column.ascending;

        if (this.model.length === 0) {
          // Disabling sort when there are no records
          return;
        }

        // this.set('sortBy', column.get('valuePath'));
        this.set('dir', column.ascending ? 'asc' : 'desc');

        let sort = this.dir;
        let sortBy = column.get('sortKey');

        this.get('sortTransition')({ queryParams: { sort, sort_by: sortBy } });
      }
    },

    installDiscovery() {
      later((function() {
	      openUrl('scan_agents_ui');
      }), 1000);
		},

    showSoftwareForm() {
      this.toggleModal = true;
    },

    updateModal(val) {
      this.toggleModal = val;
    },

    onSampleDataLoaded() {
      this.refresh();
    }
  }
});
