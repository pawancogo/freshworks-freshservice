import Component from '@ember/component';
import { computed, set, get } from '@ember/object';
import Table from 'ember-light-table';
import { openUrl } from 'freshservice/utils/common';
import { inject as service } from '@ember/service';

const DEVICE_LIST_URL = 'search/assets?asset_type_label=computer';

const {
  gt,
  reads,
	notEmpty
} = computed;

export default Component.extend({
  classNames: ['installations'],
  currentUser: service(),
  currentAccount: service(),
  fetch: service(),

  page    : 1,
  sortBy  : 'asset',
  sortDir : 'asc',
  perPage : 20,

	hasSelection: notEmpty('table.selectedRows'),

  isSelectAllEnabled: gt('installationsData.meta.count', 0),

  deviceList: reads('installationsData.installations'),

  manageAssetPermission: computed(function() {
    return get(this, 'currentUser').hasAbility('manage_ci', get(this, 'model.sam.workspaceId'));
  }),

  deviceListUrl: computed(function() {
    return get(this, 'fetch').host + DEVICE_LIST_URL;
  }),

  exportPayload: computed(function() {
    return {
      'export_type': 'application_installations',
      'application_id': get(this, 'model.sam.id')
    };
  }),

  viewAssetPermission: computed(function() {
    return this.currentUser.hasAbility('view_ci');
  }),

  showExport: computed('model.sam.workspaceId', function() {
    return this.currentUser.hasAbility('export_ci', this.model.sam.workspaceId);
	}),

  installationColumns: computed(function() {
    return [{
      label: '',
      ariaLabeledBy: "installation_machine",
      valuePath: 'isSelected',
      sortable: false,
      hidden: !this.currentUser.hasAbility('manage_ci', get(this, 'model.sam.workspaceId')),
      cellComponent: 'module-sam/light-table-components/checkbox-cell',
      width: '24px',
      cellClassNames: 'check-box-cell',
      classNames: 'check-box-header'
    },
    {
      label: this.get('intl').t('fs.applications.detail.installation.installed_machine'),
      valuePath: 'asset.name',
      sortKey: 'asset',
      sortable: true,
      cellComponent: 'module-sam/light-table-components/link',
      cellClassNames: 'installation-name-cell',
      classNames: 'installation-name-header'
    },
    {
      label: this.get('intl').t('fs.applications.detail.installation.version'),
      valuePath: 'version',
      sortable: true,
      sortKey: 'version',
      cellComponent: 'module-sam/light-table-components/formated-cell'
    },
    {
      label: this.get('intl').t('fs.applications.detail.installation.user'),
      valuePath: 'user.name',
      sortable: true,
      sortKey: 'user',
      cellComponent: 'module-sam/light-table-components/link'
    },
    {
      label: this.currentAccount.hasFeature('msp_plugin') ? this.intl.t('fs.applications.detail.installation.department_msp') :  this.intl.t('fs.applications.detail.installation.department'),
      valuePath: 'department.name',
      sortable: true,
      sortKey: 'department',
      cellComponent: 'module-sam/light-table-components/link'
    },
    {
      label: this.get('intl').t('fs.applications.detail.installation.installation_date'),
      valuePath: 'installed_date',
      sortable: true,
      sortKey: 'installed_date',
      dateFormatType: 'dateFormatWithoutOffset',
      dateFormat: 'YYYY-MM-DD',
      cellComponent: 'module-sam/light-table-components/date-field'
    }];
  }),

  table: computed('sam', 'installationsData', function() {
    let table = Table.create({columns : this.get('installationColumns'), rows: this.get('installationsData.installations'), enableSync: false});
    let sortColumn = table.get('allColumns').findBy('sortKey', this.get('sortBy'));

    if (sortColumn) {
      sortColumn.set('sorted', true);
      sortColumn.set('ascending', this.get('isAscending'));
    }

    return table;
  }),

  nextPageDisabled: computed('installationsData.meta.count', function() {
    let isDisabled;
    let totalPages = Math.ceil(parseInt(this.get('installationsData.meta.count')) / this.perPage);

    if (!this.get('installationsData.meta')) {
      return true;
    }

    // eslint-disable-next-line ember/no-side-effects
    this.set('installationsData.meta.totalPages',totalPages);

    isDisabled = this.installationsData.meta && this.installationsData.meta.totalPages === 0
      ? true
      : this.page === this.installationsData.meta.totalPages;

    return isDisabled;
  }),

  init() {
    this.installationsData = this.installationsData || {};
    this.deviceModel = this.deviceModel || {};
    
    this.fetchInstallations(1, 'asc', 'asset');
    this._super(...arguments);
  },

  fetchInstallations (page, sort, sortBy, refreshSummary) {
    if (this.model.sam) {
      this.get('model.sam').getAllInstallations({
        page,
        'per_page'    : this.perPage,
        'order_type'  : sort,
        'order_by'    : sortBy
      }).then((data) => {
        set(this, 'model.sam.installationCount', data.meta.count);

        if (refreshSummary) {
          this.refreshSummary();
        }

        this.set('installationsData', data);

        let totalPages = Math.ceil(parseInt(this.get('installationsData.meta.count')) / this.perPage);
        this.set('installationsData.meta.totalPages', totalPages);
      });
    }
  },

  actions: {

    // Device addition
    saveAction() {
      let errorMsg = '';

      this.get('model.sam').addInstallation({
        'installation_machine_id': this.deviceModel.deviceId
      }).then(() => {

        this.setProperties({
          createTrigger : false,
          deviceModel   : {}
        });
        get(this, 'flashMessages').success(this.get('intl').t('fs.applications.detail.installation.add_success'));
        this.fetchInstallations(this.page, this.sortDir, this.sortBy, true);

      }).catch((error) => {
        errorMsg = (error && error.errors[0] && error.errors[0].detail && error.errors[0].detail.code === 'application_installation_present')
          ? get(this, 'intl').t('fs.applications.detail.installation.installation_exist')
          : get(this, 'intl').t('fs.errors.something_went_wrong');
        get(this, 'flashMessages').danger(errorMsg);
      });
    },

    /*
        We are not using member action for this call because
        we cannot add query params for a 'delete' call using
        member actions
    */
    // device bulk delete action
    bulkDeleteSubmit() {
			let selectedRows = this.get('table.selectedRows');
      let ids = selectedRows.map((value) => value.get('asset.id'));

      let url = `applications/${get(this, 'model.sam.id')}/installations?device_ids=${ids.join(',')}`;

      let options = {
        method: 'delete'
      };

      this.fetch.request(url, options)
        .then(() => {
          set(this, 'bulkDeleteTrigger', false);

					const cardinality = ids.length === 1 ? "singular" : "plural";
					const deleteSuccessText = this.intl.t(`fs.pluralize.sam_installation_delete_success_${cardinality}`);
          this.flashMessages.success(deleteSuccessText);

          this.fetchInstallations(this.page, this.sortDir, this.sortBy, true);

					this.get('table.selectedRows').setEach('selected', false);
        }).catch(() => {
          this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    },

    // Callback on device modal close
    closeCallBack() {
      set(this.deviceModel, 'deviceId', null);
    },

    cellClick(column, row) {
      switch (column.sortKey) {
        case 'asset':
          openUrl('assets', row.content.asset.id, true);
          return;
        case 'user':
          openUrl('users', row.content.user.id, true);
          return;
        case 'department':
          openUrl('departments', row.content.department.id, true);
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
      set(this, 'page', page);
			this.get('table.selectedRows').setEach('selected', false);

      this.fetchInstallations(page, this.sortDir, this.sortBy);
    },

    onColumnClick(column) {
      if (this.installationsData.installations.length === 0) {
        // Disabling sort when there are no records
        return false;
      } else if (column.sorted) {
        let sort = this.isAscending ? 'asc' : 'desc';
        let sortBy = column.get('sortKey');

        this.setProperties({
          page        : 1,
          isAscending : column.ascending,
          sortDir     : sort,
          sortBy
        });

        this.fetchInstallations(1, sort, sortBy);
      }
    }
  }
});
