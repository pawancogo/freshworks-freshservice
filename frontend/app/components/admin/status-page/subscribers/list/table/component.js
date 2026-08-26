import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_CONFIG, TABLE_HEADERS, SUBSCRIBERS_MODULE_CONFIG } from 'freshservice/constants/admin/status-page/subscriber';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
export default class StatusPageSubscribersListTable extends Component {
	tableHeaders = TABLE_HEADERS;
	perPage = TABLE_CONFIG.PER_PAGE;
	config = TABLE_CONFIG;
	moduleConfig = SUBSCRIBERS_MODULE_CONFIG;
	module = SUBSCRIBERS_MODULE_CONFIG.module;

	@service intl;
	@service store;
	@service flashMessages;
	@service fetch;
	@service router;

	@reads('args.subscribers') subscribers;
	@reads('args.meta') meta;
	@reads('args.statusPageId') statusPageId;
	@reads('args.toggleSubscriberImportModal') toggleSubscriberImportModal;
	@reads('args.showSubscribersLimitReachedInfo') showSubscribersLimitReachedInfo
	@reads('router.currentRoute.name') currentRouteName;

	@tracked showBulkDeleteConfirm = false;

	get columns() {
		// Sets Ember table column by passing the configurations.
		let tableConfig = {
			...TABLE_CONFIG,
			PRESERVE_VALUE_PATH: true
		};
		SUBSCRIBERS_MODULE_CONFIG.refreshList = () => {
			return this.args.loadSubscribers.perform();
		}
		return tableHeadersBuilder({
			headers: this.headers,
			tableConfig: tableConfig,
			checkboxColumn: tableConfig.DEFAULT_CHECKBOX_COLUMN,
			fixedColsDragHandleColumn: tableConfig.FIXED_COLS_DRAG_HANDLE_COLUMN
		});
	}

	get newSubscriberRoute() {
		return STATUS_PAGES_ROUTES.SUBSCRIBERS_NEW;
	}

	get isDataLoading() {
		return this.args.loadSubscribers.isRunning;
	}

	get isEmptyState() {
		return !this.isDataLoading && !this.args.subscribers.length;
	}

	get sortBy() {
		return this.args.orderBy || TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	}

	get dir() {
		return this.args.orderType || TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;
	}

	get page() {
		return this.meta?.current || 1;
	}

	get headers() {
		const headers = this.tableHeaders.map(header => {
			return {
				...header,
				label: this.intl.t(header.label)
			};
		});
		const columns = headers.reduce((prev, curr) => {
			if (curr.selected) prev[curr.name] = curr.position;
			return prev;
		}, {});
		const headersModel = updateHeaderModel(this.store, this.module, headers, {...columns}, []);
		return headersModel;
	}

	/**
	 * 
	 * @param {number} page
	 * Gets called when moves to next/previous page in ember table. Loading the subscribers of the 
	 * given page.
	 */
	@action
	setPageNav(page) {
		this.args.onPageChange(page);
	}

	/**
	 * 
	 * @param {number} page
	 * @param {string} dir - asc/desc
	 * @param {string} sortBy - email/verified
	 * Do sort with the given key and in the specified order.
	 */
	@action
	sortPaginate(sortObject) {
		this.args.onSort(sortObject)
	}
	@action
	async onDeleteForever(selectedRows, resetSelectionCallback) {
		resetSelectionCallback?.();
		this.showBulkDeleteConfirm = false;
		const deleteIds = selectedRows?.map((subscriber) => +subscriber.id) || [];
		if(deleteIds.length){
			this.fetch.request(`status/pages/${this.statusPageId}/subscribers/bulk-delete?ids=${deleteIds}`, {
				method: 'DELETE',
			}).then((response) => {
				this.args.loadSubscribers.perform();
				if(response.success==='partial'){
					this.flashMessages.danger(this.intl.t('fs.status_page.subscribers.delete.partially_deleted'));
				}
				else{
					this.flashMessages.success(this.intl.t('fs.status_page.subscribers.delete.subscribers_deleted_successfully',{count:selectedRows.length}));
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.status_page.subscribers.delete.couldnot_delete_subscribers'));
			});
		}
	}

	@action
	addClickEventToImportBtn() {
		// In empty state for the subscriber model, will have the bulk import button inside empty state, 
		// since it is rendered from the translation file,
		// we are adding action on import button, here
		const importButton = document.getElementsByClassName('subscriber-import-btn')[0];
		if(importButton){
			importButton.addEventListener('click', this.toggleSubscriberImportModal);
			if(this.showSubscribersLimitReachedInfo) {
				importButton.classList.add('disabled');
				importButton.disabled = true;
			}
		}
	}

}