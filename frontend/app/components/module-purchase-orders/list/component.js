import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import Table from 'ember-light-table';
import {
	computed,
	get,
	set
} from '@ember/object';
import { reads } from '@ember/object/computed';
import translatePaths from 'freshservice/utils/translate-path-value';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { later } from '@ember/runloop';
import { getOwner } from '@ember/application';

//constants
import { PURCHASE_ORDER_TABLE_COLUMNS, PURCHASE_ORDERS_PER_PAGE, WORKSPACE_COLUMN, EMPTY_STATE_CONFIG } from 'freshservice/constants/purchase-orders/list';

const FEEDBACK_SUCCESS_SHOW_DURATION = 2000;

export default class ListComponent extends Component{
	@service intl;
	@service router;
	@service currentAccount;
	@service currentUser;
	@service fetch;
	@service flashMessages;
	@service('empty-state') emptyStateService;

	@tracked feedbackSubmitted = false;
	@tracked showFeedbackWidget;

	emptyStatesConfig = EMPTY_STATE_CONFIG;
	
	get breadcrumbs() {
		return [{
			title: this.intl.t("fs.purchase_orders.purchase_orders"),
			testId: "po-page-title"
		}]
	}

	get dir() {
		return this.args.dir;
	}

	get sort() {
		return this.args.sort;
	}

	get page() {
		return this.args.page || 1;
	}

	purchaseOrderTable = null;



	columns = PURCHASE_ORDER_TABLE_COLUMNS;
	perPage = PURCHASE_ORDERS_PER_PAGE;

	@reads('currentAccount.currencySymbol')
	currencySymbol;
	
	@computed('args.meta.count')
	get totalPages() {
		return Math.ceil(parseInt(this.args.meta.count) / this.perPage);
	}

	@computed('totalPages')
	get meta() {
        return Object.assign(this.args.meta, { totalPages : this.totalPages});
	}

	@computed('args.model')
	get purchaseOrders() {
		return this.args.model;
	}

    @computed('args.filter')
	get filter() {
		return this.args.filter;
	}
	
	@computed('purchaseOrders', 'args.model', 'filter', 'meta.count')
	get isShowTable() {
       return (this.meta.count || (this.filter && this.filter != "all" && this.filter != "null" && JSON.parse(this.filter).length > 0));
	}

	constructor() {
		super(...arguments);
        translatePaths(PURCHASE_ORDER_TABLE_COLUMNS, this.intl);
        if (this.currentAccount.isMultiWorkspaceMode) {
        	translatePaths(WORKSPACE_COLUMN, this.intl);
        	this.columns = [...this.columns, WORKSPACE_COLUMN]
        }
        this.updateTotalCostHeader();
	}

	@computed('purchaseOrders')
	get table() {
        let table = Table.create({ columns : this.columns, rows: this.purchaseOrders });
        let sortColumn = table.get('allColumns').findBy('sortKey', this.sort);

        if (sortColumn) {
            sortColumn.set('sorted', true);
            sortColumn.set('ascending', get(this, 'dir') === 'asc');
        }

        return table;
	}
	
	@computed('meta.count')
	get nextPageDisabled() {
		return (this.meta.totalPages === 0) || (this.meta.totalPages === this.page);
	}

	/**
		* Function: showEmptyStateOnLoad
		* Condition to show empty states module
		* If user has manage access for the module
		* If user is in trial period
		* If single workspace mode
		* If module has data loaded
	 */
	@computed('isShowTable', 'args.model', 'emptyStateService.shouldShowEmptyState')
	get showEmptyStateOnLoad() {
		return this.currentUser.hasAbility('create_and_edit_purchase_orders') &&
		this.emptyStateService.shouldShowEmptyState &&
		!this.isShowTable;
	}

    updateTotalCostHeader() {
        let cols = this.columns.map((item) => {
            if (item.sortKey === "total_cost") {
                //if currency is not already appended then append.
                item.label = item.label.indexOf('(') > -1 ? item.label : item.label + ' (' + this.currencySymbol + ')';
            }
            return item;
        })
        set(this, 'columns', cols)
	}

	@task(function* (feedbackMsg) {
        //"TODO: Remove after GA"
        let payload = {
            feedback: { feedback_msg: feedbackMsg }
        };

        let options = {
            method: 'POST',
            body: payload
        };
        let url = `purchase_orders/po_feedback`;
        let isPublicUrl = false;

        try {
            yield this.fetch.request(url, options, isPublicUrl);
			this.feedbackSubmitted  = true;
            later(() => {
                this.feedbackSubmitted  = false;
                this.showFeedbackWidget = false
            }, FEEDBACK_SUCCESS_SHOW_DURATION);
        }
        catch {
            let errorMsg = this.intl.t('fs.errors.something_went_wrong');
            this.flashMessages.danger(errorMsg);
        }
    }).drop()
	submitFeedback

	resetProps() {
		this.purchaseOrders.forEach(alert => alert.set('isSelected', false));
        this.args.setPage(1);
	}

	frameQueryParams(filter) {
		let queryParams = {
		  page: 1,
		  filter: filter,
		  dir: this.dir,
		  sort_by: this.sort,
		  search: this.search_term ? this.search_term : null
		};
		return queryParams;
	}

	@action
	toggleSidebar() {
		return this.args.toggleSidebar();
	}

	@action
	resetFilter(defaultFilter) {
		this.resetProps();
		let queryParams = this.frameQueryParams(defaultFilter);
		this.args.setFilter(defaultFilter);
		this.args.resetFilter(queryParams);
	}

	@action
	applyFilter(filterParams) {
		this.resetProps();
		this.args.setFilter(filterParams);
		this.args.applyFilter({ filter: filterParams });
	}

	@action
	onColumnClicked(column) {
		if (!this.purchaseOrders.length) { // Disabling sort when there are no records
			return;
		}

		if (column.sorted) {
			this.args.sortPaginate({
				page: 1,
				dir: column.ascending ? 'asc' : 'desc',
				sort_by: column.get('sortKey')
			});
		}
	}

	@action
	cellClick(column, row) {
		if (column.sortKey === 'id' || column.valuePath === 'name') {
			this.router.transitionTo('purchase_orders.show', row.content.id);
		}
	}

	@action
	setPageNav(page) {
		this.args.setPageNav({ page });
		window.scrollTo(0, 0);
	}

	@action
	onNextPageClicked() {
		this.args.setPageNav({page: this.page + 1});
	}

	@action
	onPrevPageClicked() {
		this.args.setPageNav({page: this.page - 1});
	}

	@action
	exportPurchaseOrders(event) {
		event.preventDefault();
		let errorMsg = '';
		let successMsg = '';
		let payload = {
			filter: this.args.filter
		};

		let options = {
			method: 'POST',
			body: payload
		};
		let url = `purchase_order_export/export_csv`;
		get(this, 'fetch').request(url, options)
			.then(() => {
				successMsg = JSON.parse(this.args.filter).length > 0
					? this.intl.t('fs.purchase_orders.filtered_export_success_msg')
					: this.intl.t('fs.purchase_orders.export_success_msg');
				this.flashMessages.success(successMsg);
			}).catch(() => {
				errorMsg = this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
			});
	}

	@action
	toggleFeedback(isOpen) {
		this.showFeedbackWidget = isOpen;
	}

	@action
	refresh() {
		getOwner(this).lookup("route:purchase_orders.index").refresh();
	}

	@action
	onSampleDataLoaded() {
		this.refresh();
	}
}
