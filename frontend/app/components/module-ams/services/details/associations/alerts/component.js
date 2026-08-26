import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { LIST_ITEMS_PER_PAGE } from 'freshservice/constants/services/common';
import { jsonStringify, getFilterObject } from 'freshservice/utils/common';
import { MODULES } from 'freshservice/constants/ams/common';

export default class AmsServicesDetailsAssociationsAlertComponent extends Component {

	perPageRecords = LIST_ITEMS_PER_PAGE;

  @service store;
	@service flashMessages;
	@service intl;
	@service router;
	@service currentAccount;

	@tracked associatedAlertsList = [];
	@tracked alertTotalCount = 0;
	@tracked page = 1;
	@tracked hidePagination = this.args.hidePagination;

	get viewAllFilterParams() {
		return getFilterObject( 'asset_id', 'is_in',  [{id: this.args.model.id, value: this.args.model.name}]);
	}

	get dataFilterParams() {
		const filterArr = [
			this.timeLimitQueryTwoMonths
		]
		if(this.args.onlyUnresolved) {
			filterArr.push(this.unresolvedAlertsQuery)
		}
		return jsonStringify(filterArr)
	}

	get unresolvedAlertsQuery() {
		return {
			'value': ['open', 'reopen'],
      'condition': 'status',
      'operator': 'is_in'
		}
	}

	get timeLimitQueryTwoMonths() {
		return {
			'value': 'two_months',
			'condition': 'updated_at',
			'operator': 'is_greater_than'
		}
	}

	getParams(page) {
		return {
			page: page,
			per_page: this.args.perPage || this.perPageRecords,
			order_by: this.args.orderBy || 'updated_at',
			order_type: this.args.orderType || 'desc'
		};
	}

	get viewAllLink() {
		const urlPrefix = '/a/alerts/view/all_alerts';
		const filterParamName = 'query_hash';
		const orderDirName = 'order_type';
		const orderByName = 'order_by';
		const orderBy = 'desc' || this.args.orderType;
		const orderType = 'updated_at' || this.args.orderBy;
		return `${urlPrefix}?${filterParamName}=${encodeURIComponent(this.viewAllFilterParams)}&${orderDirName}=${orderBy}&${orderByName}=${orderType}`;
	}

  @task(function* (params) {
		const queryParam = {
			filter: this.args.onlyUnresolved ? this.dataFilterParams : jsonStringify([this.timeLimitQueryTwoMonths]),
			module_name: MODULES.SERVICES,
			entity_id: this.args.model.id,
			...params
		};
		yield this.store.query('alert', queryParam)
			.then((response) => {
				this.associatedAlertsList = response;
				this.alertTotalCount = response.meta.total_count;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"))
			})
	}).drop() fetchAlertList;

	@action
  setAlertPageNav(page) {
    this.page = page;
    this.fetchAlertList.perform(this.getParams(page));
    run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
  }

	@action
	didInsert() {
		this.fetchAlertList.perform(this.getParams(1));
	}
}
