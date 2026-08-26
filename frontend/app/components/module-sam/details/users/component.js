import Component from '@ember/component';
import { get, computed, set } from '@ember/object';
import { gt, notEmpty, equal } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { isObjectEmpty } from 'freshservice/utils/common';
import Table from 'ember-light-table';
// Utils
import { openUrl, jsonStringify } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';

// Constants
const ALL = 'all'
const NON_STALE_USER = 'non_stale_user'
const ADDITIONAL_COLUMN_START_INDEX = 6;
import { USER_VIEW_CODES, DEFAULT_USER_SORT_COLUMNS, DEFAULT_USER_COLUMNS, DEFAULT_SAAS_USER_COLUMNS, SAAS_USAGE_VIEW_CODES, SAAS_USER_VIEW_CODES, USER_VIEW_USAGE_PERCENTAGE } from 'freshservice/constants/sam/sam-constants';

export default Component.extend({
  classNames: ['users'],
	userViewCodes : USER_VIEW_CODES,
	saasUserViewCodes : SAAS_USER_VIEW_CODES,
	saasUsageViewCodes : SAAS_USAGE_VIEW_CODES,
	store: service(),
	fetch: service(),
	router: service(),
  currentUser: service(),
  currentAccount: service(),
  page          : 1,
  viewName: ALL,
  perPage       : 20,
  refreshLicense: false,
  defaultUserSortColumns: DEFAULT_USER_SORT_COLUMNS,
  defaultUserColumns: DEFAULT_USER_COLUMNS,
	defaultSaasUserColumns: DEFAULT_SAAS_USER_COLUMNS,
	userViewUsagePercentage: USER_VIEW_USAGE_PERCENTAGE,
	isApplicationSaasType: equal('model.sam.applicationType', 'saas'),

	searchTerm: '',
  resetSearch: false,
  searchMinLength: 2,

	hasSelection: notEmpty('table.selectedRows'),
	isSelectAllEnabled: gt('meta.count', 0),
	toggleSaasActionsModal: false,

  // reset user modal on every allocate action.
  userModel: computed('allocateLicenseTrigger', function() {
    return {};
	}),

	saasActionsAllowed: computed('allocateLicenseTrigger', function() {
		return (get(this, 'currentUser').hasAbility('manage_ci') && this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial'));
	}),

	userList: computed('userListRes', function() {
		return this.get('userListRes');
  }),

	meta: computed('userListRes', function(){
    let tempMeta = {
      count: this.userListRes ? this.userListRes.meta.count : 0,
      usageColumns: this.userListRes ? this.userListRes.meta.usage_columns : [],
      sort: this.sortDir,
      sources: this.userListRes ? this.userListRes.meta.source_list : {},
      states: this.userListRes ? this.userListRes.meta.state_list : [],
      sortBy: this.sortBy,
			isApplicationSaasType: this.isApplicationSaasType
    };

    tempMeta.totalPages = Math.ceil(parseInt(tempMeta.count) / this.perPage);
    return tempMeta;
  }),

  userViewsCount: computed('meta', function() {
    return this.get('meta.count');
  }),

  currentView:computed('viewName', function() {
		if(this.isApplicationSaasType && SAAS_USER_VIEW_CODES[this.viewName]) {
			return this.intl.t('fs.applications.list.users_views_title', { view : this.intl.t(SAAS_USER_VIEW_CODES[this.viewName || NON_STALE_USER])});
		} else if (this.isApplicationSaasType && SAAS_USAGE_VIEW_CODES[this.viewName]) {
			return this.intl.t('fs.applications.list.usage_views_title', { view : this.intl.t(SAAS_USAGE_VIEW_CODES[this.viewName])});
		} else {
			return this.intl.t('fs.applications.list.users_views_title', { view : this.intl.t(USER_VIEW_CODES[this.viewName || ALL])});
		}
  }),

  // to show asterix to denote that the filter is updated after view is selected
  overridedFilterPropOnUsageView: computed('filter', function() {
    const {view_override} = this.router.currentRoute.queryParams;
    return view_override && this.userViewUsagePercentage[this.viewName];
  }),

  viewAssetPermission: computed(function() {
    return this.currentUser.hasAbility('view_ci');
  }),

  showExport: computed('model.sam.workspaceId', function() {
    return this.currentUser.hasAbility('export_ci', this.model.sam.workspaceId);
	}),

  manageAssetPermission: computed(function() {
    return this.currentUser.hasAbility('manage_ci', get(this, 'model.sam.workspaceId'));
  }),

  exportPayload: computed(function() {
    return {
      'export_type': 'application_users',
      'application_id': get(this, 'model.sam.id')
    };
  }),

  // confirmation msg based on single or multiple users selected.
  deleteConfirmationMsg: computed('bulkDeleteTrigger', function() {
		let selectedRows = this.get('table.selectedRows');
    return this.get('intl').t('fs.applications.detail.user.delete_message_bulk', {
      count: selectedRows.length
    });
  }),

  // confirmation msg based on single or multiple users selected.
  dealocateConfirmationMsg: computed('deallocateLicenseTrigger', function() {
		let selectedRows = this.get('table.selectedRows');
    return this.get('intl').t('fs.applications.detail.user.deallocate_message_bulk_contract', {
      count: selectedRows.length
    });
  }),

  // licenses to be shown in the create user and allocate license tab
  associatedLicenses: computed('refreshLicense', function() {
    let licenses = [];

    if (this.showLicensesTab) {
      licenses = this.get('model.sam').getAllLicenses({
        'per_page': 100, // fetch 100 records
        'only_available': true
      }).then((data) => {
        return data.licenses;
      });
    }

    return licenses;
  }),

  // disable allocate license if no license selected
  licenseAssociateSubmitClass: computed('userModal.selectedLicense', function() {
    return  this.userModal && this.userModal.selectedLicense ? '' : 'disabled';
	}),

	selectedUserIds:computed('table.selectedRows', function() {
		let selectedRows = this.get('table.selectedRows');
		return selectedRows.map((value) => value.get('userId'));
	}),

  userColumns: computed('showLicensesTab', 'meta.usageColumns', function() {
    let userColumns,
    additionalColumnArray = [],
    additionalColumns = this.meta.usageColumns || {};
    userColumns = [...this.defaultUserColumns].map((defColumn) => {
      let column = {...defColumn};

      switch (column.sortKey) {
        case 'check':
          column.hidden = !get(this, 'currentUser').hasAbility('manage_ci');
          break;
        case 'department':
          column.label = get(this, 'currentAccount').hasFeature('msp_plugin')
            ? this.intl.t('fs.applications.detail.installation.department_msp')
            : this.intl.t('fs.applications.detail.installation.department');

          break;
        case 'license':
          column.hidden = !this.showLicensesTab;
      }

      // set width for the default columns for horizontal scroll
      if(!isObjectEmpty(additionalColumns)) {
        column.width = column.width
          ? column.width
          : '160px';
      }

      if(this.defaultUserSortColumns.includes(column.sortKey)) {
        column.sortable = true;
      }

      return column;
    });

    if(this.isApplicationSaasType) {
      let saasColumns = {...this.defaultSaasUserColumns};
      saasColumns.sortable = true;
      userColumns.splice(3, 0, saasColumns);
    }

    // push additional columns for selected softwares
    Object.entries(additionalColumns).forEach(([customColName, customColObject]) => {
      let columnDataType = customColObject?.data_type;
      let sortable = !columnDataType?.startsWith('df_string_array');
      additionalColumnArray.push({
        label: this.intl.t(`fs.applications.detail.user.additional_columns.${customColName}`),
        valuePath: `additionalData.${customColName}`,
        sortKey: customColName,
        width: this.getTableColumnWidth(this.intl.t(`fs.applications.detail.user.additional_columns.${customColName}`)),
        sortable: sortable,
        cellClassNames: customColName,
        maxDisplayCount: 2,
        cellComponent: customColName === 'license_type' ? 'ui-components/ui-pills' : 'module-sam/light-table-components/formated-cell'
      });
    });

    userColumns.splice(ADDITIONAL_COLUMN_START_INDEX, 0, ...additionalColumnArray);

    return userColumns;
  }),

  table: computed('sam', 'userList', function() {
    let users =  this.get('userList') ? this.get('userList') : [];
    let table = Table.create({ columns : this.get('userColumns'), rows: users, enableSync: false });
    let sortColumn = table.get('allColumns').findBy('sortKey', this.get('meta.sortBy'));

    if (sortColumn) {
      sortColumn.set('sorted', true);
      let isAscending = this.isAscending === undefined ? this.sortDir === 'asc' : this.isAscending;
      sortColumn.set('ascending', isAscending);
    }

    return table;
  }),

  nextPageDisabled: computed('page','meta', function() {
    let shouldDisable;

    if (!this.get('meta')) {
      return true;
		}
		shouldDisable = this.meta.totalPages === 0 ? true  : this.page === this.meta.totalPages;

		return shouldDisable;
  }),

  didReceiveAttrs() {
    this._super(...arguments);
    let {filter, view_name, view_override, search_term} = this.router.currentRoute.queryParams;
    if ( this.userViewUsagePercentage[view_name] && !view_override ) {
      filter = jsonStringify([this.userViewUsagePercentage[view_name]]);
    }
    this.setPageProperties();
    this.setProperties({
      filter,
      searchTerm: search_term
    });
  },

  setPageProperties(){
    let { page, order_type, order_by } = this.router.currentRoute.queryParams;
    this.setProperties({
      page: parseInt(page),
      sortDir: order_type,
      sortBy: order_by
    });
  },

  init() {
    this._super(...arguments);
    this.store.query('saas-action-field', {}).then(() => {
      this.set('saasActionFieldsFetched', true);
    }).catch(() => {
      this.set('saasActionFieldsFetched', true);
    });
    translatePaths(this.defaultUserColumns, this.intl);
		translatePaths(this.defaultSaasUserColumns, this.intl);
		this.setPageProperties();
	},

  // method to fetch users and refresh table
  fetchUsers(page, sort, sortBy) {
    let queryParams = {
      page,
      view_name : this.viewName,
      per_page : this.perPage,
      order_type : sort || this.sortDir,
      order_by : sortBy || this.sortBy
    }
    queryParams.filter = this.filter;
    queryParams.search_term = this.searchTerm?.trim().length ? this.searchTerm : null;
    get(this, 'routeToUserWithParams')(queryParams);
  },

  bulkActionCallback() {
    this.refreshUsers();
    this.refreshSummary();

    set(this, 'refreshLicense', !this.refreshLicense);
  },

  // common payload generator for allocate and deallocate license
  generatePayloadForAllocateDeallocate(isAllocate) {
    let payload = {};
		let selectedRows = this.get('table.selectedRows');

    payload.application_users = selectedRows.map(
      (value) => {
        return {
          'license_id'  : isAllocate ? get(this, 'userModel.selectedLicense.id') : null,
          'user_id'     : value.get('userId')
        };
      }
    );

    return payload;
	},
	frameQueryParams(filter) {
    let queryParams = {
      page: 1,
      filter: filter,
      view_name: this.viewName
    };
    return queryParams;
	},

  getTableColumnWidth(text) {
    const width = Math.max(160, text.length * 8 + 45); // Assuming an average width of 8px per character 45px space for sorting icon width with some margin
    return `${width}px`;
  },

  actions: {
    toggleSidebar(toggleVal) {
      this.toggleSidebar(toggleVal);
    },
    changeUserView(viewName, dropdown) {
      const props = {
        viewName,
        page: 1,
        sortBy: undefined,
        sortDir: undefined,
        searchTerm: ''
      };
      if ( this.userViewUsagePercentage[viewName] ) {
        props.filter = jsonStringify([this.userViewUsagePercentage[viewName]]);
      } else {
        props.filter = ALL;
      }
      this.setProperties(props);
      this.fetchUsers(this.page);
      if ( dropdown ) {
        dropdown.actions.close();
      }
    },

    // common submit handler for allocate and deallocate license
    allocateDeallocateLicenseSubmit(isAllocate) {
      let payload = this.generatePayloadForAllocateDeallocate(isAllocate);

      let options = {
        method  : 'put',
        body    : payload
      };

      let url = `applications/${this.get('model.sam').id}/users`;

      let selectedLicense = this.userModel.selectedLicense;
			let selectedRows = this.get('table.selectedRows');

      let userExceedsLicense = isAllocate && selectedLicense
        ? (selectedLicense.available_license_count !== null) && (selectedRows.length > selectedLicense.available_license_count)
        : false;

      let successMessage = isAllocate
        ? this.get('intl').t('fs.applications.detail.user.allocate_contract_success')
        : this.get('intl').t('fs.applications.detail.user.deallocate_contract_success');
      if (userExceedsLicense) {
          get(this, 'flashMessages').danger(get(this, 'intl').t('fs.applications.detail.user.contract_exhausted'));
      } else {

        this.get('fetch').request(url, options)
          .then(() => {

            this.setProperties({
              allocateLicenseTrigger: false,
              deallocateLicenseTrigger: false
            });

            this.flashMessages.success(successMessage);
            this.bulkActionCallback();

          }).catch(() => {
            get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
          });
      }
    },

    /*
        TODO-STRINGIFY-UTIL: currently we are not using member
        action for this call because of the existing stringify
        issue in prototype.js.Need to change this once we  add
        the util
    */
    // user bulk delete action
    bulkDeleteSubmit() {
			let selectedRows = this.get('table.selectedRows');
      let ids = selectedRows.map((value) => value.get('userId'));

      let successMsg = (ids.length > 1)
        ? this.get('intl').t('fs.applications.detail.user.delete_success_pl')
        : this.get('intl').t('fs.applications.detail.user.delete_success');
      let url = `applications/${this.get('model.sam').id}/users?user_ids=${ids.join(',')}`;

      let options = {
        method: 'delete'
      };

      this.get('fetch').request(url, options)
        .then(() => {
          set(this, 'bulkDeleteTrigger', false);
          get(this, 'flashMessages').success(successMsg);
          this.bulkActionCallback();
        }).catch((error) => {
          error.errors.forEach(() => {
            get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
          });
        });
    },

    onSearch({ refreshResults, searchTerm }) {
      this.set('searchTerm', searchTerm);
      if(refreshResults) {
        if(!searchTerm && !this.isSidebarEnabled) {
          // search is cleared -> sidebar is hidden, display it
          this.send('toggleSidebar', true);
        } else if (searchTerm && this.isSidebarEnabled) {
          // on search and sidebar is visible, hide it
          this.send('toggleSidebar', false);
        }
        this.fetchUsers(1);
      }
    },

    // common license change handler for allocate and deallocate license
    onLicenseChange(selected) {
      set(this.userModel, 'selectedLicense', selected);
    },

    refreshFilter(filter, resetParams = false){
      let queryParams = this.frameQueryParams(filter);
      set(this, 'filter', filter);

      // reset search on applying filter
      this.setProperties({
        searchTerm: '',
        resetSearch: true
      });
      queryParams.search_term = null;

      if ( resetParams ) {
        queryParams.view_name = ALL;
      }
      queryParams.page = 1;
      get(this, 'routeToUserWithParams')(queryParams);
    },

    cellClick(column, row) {
      switch (column.sortKey) {
        case 'license':
          openUrl('contracts', row.content.licenseId, true);
          return;
        case 'name':
          openUrl('users', row.content.userId, true);
          return;
        case 'department':
          openUrl('departments', row.content.departmentId, true);
          return;
        default:
          return;
      }
    },

    nextPageClick() {
      this.send('setPageNav', this.page + 1);
    },

    prevPageClick() {
      this.send('setPageNav', this.page - 1);
    },

    setPageNav(page) {
      set(this,'page',page);
      this.get('table.selectedRows').setEach('selected', false);
      this.fetchUsers(page, this.meta.sort, this.meta.sortBy);
    },

    refreshUserTable() {
      this.bulkActionCallback();
	  },

    onColumnClick(column) {
      if (this.userList.length === 0) {
        // Disabling sort when there are no records
        return false;
      } else if (column.sorted) {
        let sort = column.ascending ? 'asc' : 'desc';
        let sortBy = column.get('sortKey');

        this.setProperties({
          page        : 1,
          isAscending : column.ascending,
          sortDir: sort,
          sortBy
        });

				this.get('table.selectedRows').setEach('selected', false);

        this.fetchUsers(1, sort, sortBy);
      }
    }

  }
});
