import Component from '@ember/component';
import { computed } from '@ember/object';
import Table from 'ember-light-table';
import { softwareContractTypeId } from 'freshservice/constants/sam/sam-constants';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default Component.extend({
  classNames: ['licenses'],

  currentUser: service(),

  page      : 1,
  sortBy    : 'created_at',
  sortDir   : 'desc',
  perPage   : 20,
  refreshLicense : false,
  softwareContractTypeId,

  manageContractsPremission: computed(function() {
    return this.currentUser.hasAbility('manage_contracts');
  }),

  licenseColumns: computed(function() {
    return [{
      label: this.get('intl').t('fs.applications.detail.license.contract_name'),
      valuePath: 'name',
      sortKey: 'name',
      sortable: true,
      cellComponent: 'module-sam/light-table-components/link'
    },
    {
      label: this.get('intl').t('fs.applications.detail.license.license_type'),
      valuePath: 'license_type',
      sortable: true,
      sortKey: 'license_type',
      cellComponent: 'module-sam/light-table-components/license-type'
    },
    {
      label: this.get('intl').t('fs.applications.detail.license.no_of_licenses'),
      valuePath: 'license_count',
      sortable: true,
      sortKey: 'license_count',
      cellComponent: 'module-sam/light-table-components/formated-cell'

    },
    {
      label: this.get('intl').t('fs.applications.list.status'),
      valuePath: 'status_id',
      sortable: true,
      sortKey: 'status',
      cellComponent: 'module-sam/light-table-components/license-status'
    },
    {
      label: this.get('intl').t('fs.applications.detail.license.created_date'),
      valuePath: 'created_at',
      sortable: true,
      sortKey: 'created_at',
      cellComponent: 'module-sam/light-table-components/date-field'
    },
    {
      label: this.get('intl').t('fs.applications.detail.license.expiry_date'),
      valuePath: 'expiry_date',
      sortable: true,
      sortKey: 'expiry_date',
      cellComponent: 'module-sam/light-table-components/date-field'
    }];
  }),

  table: computed('sam', 'licensesData', function() {
    let table = Table.create({columns: this.get('licenseColumns'), rows: this.get('licensesData.licenses'), enableSync: false });
    let sortColumn = table.get('allColumns').findBy('sortKey', this.get('sortBy'));

    if (sortColumn) {
      sortColumn.set('sorted', true);
      sortColumn.set('ascending', this.get('isAscending'));
    }

    return table;
  }),

  nextPageDisabled: computed('licensesData.meta.count', function() {
    let isDisabled;
    let totalPages = Math.ceil(parseInt(this.get('licensesData.meta.count')) / this.perPage);

    if (!this.get('licensesData.meta')) {
      return true;
    }
    // eslint-disable-next-line ember/no-side-effects
    this.set('licensesData.meta.totalPages',totalPages);

    isDisabled = this.licensesData.meta && this.licensesData.meta.totalPages === 0
      ? true
      : this.page === this.licensesData.meta.totalPages;

    return isDisabled;
  }),

  init() {
    this.licensesData = this.licensesData || {};
    
    if (this.model.sam) {
      let vendorId = this.model.sam.manufacturer ? `&vendor_id=${this.model.sam.manufacturer.id}` : '';
      let appId = `&app_id=${this.model.sam.id}`;
      this.set('createContractUrl', `/cmdb/contracts/new?contract_type_id=${softwareContractTypeId + vendorId + appId}`);

      this.get('model.sam').getAllLicenses({
        'per_page'    : this.perPage,
        'page'        : 1,
        'order_type'  : 'desc',
        'order_by'    : 'created_at'
      }).then((data) => {
        this.set('licensesData', data);
        let totalPages = Math.ceil(parseInt(this.get('licensesData.meta.count')) / this.perPage);
        this.set('licensesData.meta.totalPages', totalPages);
      });
    }

    this._super(...arguments);
  },

  actions: {
    cellClick(column, row) {
      if (column.sortKey === 'name') {
        openUrl('contracts', row.content.id, true);
      }
    },

    nextPageClick() {
      this.send('setPageNav', this.page + 1);
    },

    prevPageClick() {
      this.send('setPageNav', this.page - 1);
    },

    setPageNav(page) {
      this.set('page',page);
      this.get('model.sam').getAllLicenses({
        page,
        'per_page'    : this.perPage,
        'order_type'  : this.sortDir,
        'order_by'    : this.sortBy
      }).then((data) => {
        this.set('licensesData', data);
        let totalPages = Math.ceil(parseInt(this.get('licensesData.meta.count')) / this.perPage);
        this.set('licensesData.meta.totalPages', totalPages);
      });
    },

    onColumnClick(column) {
      if (this.licensesData.licenses.length === 0) {
        // Disabling sort when there are no records
        return false;
      } else if (column.sorted) {
        let sort = this.isAscending ? 'asc' : 'desc';
        let sortBy = column.get('sortKey');

        this.setProperties({
          sortBy,
          page        : 1,
          isAscending : column.ascending,
          sortDir     : sort
        });

        this.get('model.sam').getAllLicenses({
          'per_page'    : this.perPage,
          'page'        : 1,
          'order_type'  : sort,
          'order_by'    : sortBy
        }).then((data) => {
          this.set('licensesData', data);
          let totalPages = Math.ceil(parseInt(this.get('licensesData.meta.count')) / this.perPage);
          this.set('licensesData.meta.totalPages', totalPages);
        });
      }
    }
  }
});
