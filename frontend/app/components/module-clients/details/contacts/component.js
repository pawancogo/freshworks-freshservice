import TrackRenderTime from 'freshservice/components/track-render-time/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
	tableHeadersBuilder,
	sortableColumnsArrayBuilder,
} from 'freshservice/utils/ember-table-utils';
import {
	TABLE_CONFIG,
	TABLE_HEADERS,
	SORT_KEY_MAP,
	CONTACT_FILTERS,
	FILTER_STATE,
	CONTACT_UPDATE_REASON,
} from 'freshservice/constants/clients/contacts-table-config';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { handleFormFailure } from 'freshservice/utils/clients/common';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

const URL_SORT_MAP = Object.entries(SORT_KEY_MAP).map(([key, value]) => [value, key]);

export default class ClientDetailsContactsComponent extends TrackRenderTime {
	@service intl;
	@service store;
	@service flashMessages;
	@service formservFormSchema;
	@service router;
	@service fetch;
	@service currentAccount;
	@service('clients') clientsService;

	@tracked contacts = [];
	@tracked selectedRowIds;
	@tracked searchTerm = '';
	@tracked page = this.routerQueryParams?.page || 1;
	@tracked sortBy = this.routerQueryParams?.order_by;
	@tracked dir = URL_SORT_MAP[this.routerQueryParams?.order_type];
	perPage = this.clientsService.getValidPerPage(this.routerQueryParams?.per_page);
	@tracked state = this.routerQueryParams?.state || FILTER_STATE.ALL;
	@tracked totalRecords = 0;
	@tracked showAddModal = false;
	@tracked contactModel;
	@tracked formSchema;
	@tracked tabCountHash;
	@tracked cachedRowSelectionArgs;
	@tracked showConfirmDeactivationModal = false;
	@tracked deactivationModalTitleSubject;
	@tracked isInitDataLoading;
	@tracked isTableDataLoading = false;
	@tracked filterTriggered = false;
	@tracked contactUpdateReason;
	@tracked isFilterDataLoading = false;

	tableConfig = {
		clientModel: this.args.model,
	};
	tableHeaders = translatePaths(
		deepCloneNestedObject(TABLE_HEADERS),
		this.intl
	);
	sortParams = this.tableHeaders.map((header) => {
		return { sortKey: header.id, label: header.label };
	});
	queryParams = {
		order_by: this.sortBy,
		order_type: this.dir,
		page: this.page,
		per_page: this.perPage,
		state: this.state
	};

	filters = CONTACT_FILTERS;

	get isClientInactive() {
		return this.args.model?.state == CLIENT_STATES.inactive;
	}

	get currentFilter() {
		return this.filters[this.state];
	}

	get nameForTrackingRenderTime() {
		return 'client_details_contacts_tab';
	}

	get bultActionsButtons() {
		return [
			{ 
				id: 'deactivate', 
				label: 'fs.common.deactivate', 
				action: this.openConfirmationDeactivationModal,
				show: [FILTER_STATE.ALL, FILTER_STATE.VERIFIED, FILTER_STATE.VIP_USER].includes(this.state),
			},
			{
				id: 'reactivate',
				label: 'fs.clients.contact.reactivate',
				action: (...args) => this.reactivateContacts.perform(...args),
				show: this.state === FILTER_STATE.DELETED,
			},
			{
				id: 'sendActivationEmail',
				label: 'fs.clients.email.send_activation_email',
				action: (...args) => this.inviteContacts.perform(...args),
				show: this.state === FILTER_STATE.UNVERIFIED,
			},
			{
				id: 'unblock',
				label: 'fs.clients.contact.unblock',
				action: (...args) => this.unblockContacts.perform(...args),
				show: this.state === FILTER_STATE.BLOCKED,
			},
		];
	}

	@reads('router.currentRoute.queryParams') routerQueryParams;
	@reads('router.currentRoute.params.client_id') clientId;

	get nofilterResultMessage() {
		if(this.state !== FILTER_STATE.ALL) {
			let label = this.intl.t(CONTACT_FILTERS[this.state]?.label);
			if(this.state !== FILTER_STATE.VIP_USER) {
				label = label.toLowerCase();
			}
			return this.intl.t('fs.clients.messages.no_matching_filter', {
				filter: label
			});
		}
		return this.intl.t('fs.clients.messages.no_matching_all_contacts_filter');
	}

	get canDisableSelectBox() {
		return this.fromSearch ||
			([FILTER_STATE.ALL, FILTER_STATE.VERIFIED, FILTER_STATE.VIP_USER].includes(this.state) && !this.clientsService.canDeleteContact) ||
			([FILTER_STATE.DELETED, FILTER_STATE.UNVERIFIED, FILTER_STATE.BLOCKED].includes(this.state) && !this.canManageContacts);
	}

	get fromSearch() {
		return this.contactUpdateReason === CONTACT_UPDATE_REASON.SEARCH;
	}

	get fromFilter() {
		return this.contactUpdateReason === CONTACT_UPDATE_REASON.FILTER;
	}

	get initialContactLoad() {
		return this.contactUpdateReason === CONTACT_UPDATE_REASON.INIT;
	}

	get showNoContactsMessage() {
		return !this.totalRecords && this.totalAvailableContacts === 0 && this.initialContactLoad;
	}

	get sortableColumns() {
		if (isEmpty(this.tableHeaders)) {
			return {};
		}

		let sortableHeaders = sortableColumnsArrayBuilder({
			headers: this.tableHeaders,
			tableConfig: TABLE_CONFIG,
		});

		return sortableHeaders;
	}

	get retainNavigation() {
		return this.contactUpdateReason !== CONTACT_UPDATE_REASON.INIT;
	}

	get columns() {
		// if search term is present, disable sorting
		this.tableHeaders.forEach((header, index) => {
			header.isSortable = this.searchTerm
				? false
				: TABLE_HEADERS[index]?.isSortable;
		});
		return tableHeadersBuilder({
			headers: this.tableHeaders,
			tableConfig: TABLE_CONFIG,
			checkboxColumn: {...TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN, isSelectionDisabled: this.canDisableSelectBox || this.isClientInactive},
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		});
	}

	get totalAvailableContacts() {
		return Object.values(this.tabCountHash ?? {}).reduce((acc, count) => acc + count, 0);
	}

	updateLoadingState(updateReason, isLoading) {
		this.contactUpdateReason = updateReason;
		switch (updateReason) {
			case CONTACT_UPDATE_REASON.SEARCH:
			case CONTACT_UPDATE_REASON.SORT:
			case CONTACT_UPDATE_REASON.PAGINATION:
			case CONTACT_UPDATE_REASON.FILTER:
				this.isTableDataLoading = isLoading;
				break;
			case CONTACT_UPDATE_REASON.INIT:
				this.isInitDataLoading = isLoading;
				break;
		}
	}

	constructor() {
		super(...arguments);
		// if user tries to land on contact details page directly using url
		// there is no need to load all the contacts until back button is pressed
		if (!this.args.selectedItem) {
			this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
		}
	}

	@task(function* (updateReason) {
		this.updateLoadingState(updateReason, true);
		let pageInvalid = false;
		try {
			this.getTabCount.perform();
			this.selectedRowIds = [];
			const apiQueryParams = {
				workspace_id: this.clientId,
				...this.queryParams,
			};
			const response = yield this.store.query('requester', apiQueryParams);
			if(response?.meta?.total_pages > 0 && this.page > response?.meta?.total_pages) {
				pageInvalid = true;
				this.page = 1;
				this.setQueryParams();
				this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
				return;
			}
			this.contacts = response.toArray();
			this.totalRecords = response?.meta?.total_items || 0;
			let fromSearch = updateReason === CONTACT_UPDATE_REASON.SEARCH;
			this.state = fromSearch ? FILTER_STATE.ALL : this.state;//If result from search reset the filter dropdown
			this.page = response?.meta?.current_page;
			const totalNoOfPages = response?.meta?.total_pages;
			this.hasNext = this.page < totalNoOfPages;
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		} finally {
			!pageInvalid && this.updateLoadingState(updateReason, false);
		}
	})
	getContactsForClient;

	@task(function* () {
		yield this.fetch.request(`requesters/get_tab_count?workspace_id=${this.clientId}`, {
			method: 'GET',
		}).then((data) => {
			this.tabCountHash = data;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}) getTabCount;

	@task(function* (selectedRows, resetSelectionCallback) {
		let paramIds = selectedRows.map((row) => row.id).join();
		yield this.fetch.request(`requesters/delete_multiple?ids=${paramIds}`, {
			method: 'DELETE',
		}).then(() => {
			let successMsg = this.intl.t(`fs.clients.flash_message.${selectedRows.length > 1 ? 'contacts_deactivated' : 'contact_deactivated'}`, { count: selectedRows.length })
			this.flashMessages.success(`${successMsg} ${this.intl.t('fs.clients.flash_message.refresh_page')}`);
			this.selectedRowIds = [];
			resetSelectionCallback();
			this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}) deactivateContacts;

	@task(function* (selectedRows, resetSelectionCallback) {
		yield this.fetch.request(`requesters/restore_multiple`, {
			method: 'POST',
			headers: {
				'accept': '*/*',
				'content-type': 'application/json',
			},
			body:{ ids: selectedRows.map((row) => row.id).join() },
		}).then(() => {
			let successMsg = this.intl.t(`fs.clients.flash_message.${selectedRows.length > 1 ? 'contacts_activated' : 'contact_activated'}`, { count: selectedRows.length });
			this.flashMessages.success(`${successMsg} ${this.intl.t('fs.clients.flash_message.refresh_page')}`);
			this.selectedRowIds = [];
			resetSelectionCallback();
			this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}) reactivateContacts;

	@task(function* (selectedRows, resetSelectionCallback) {
		yield this.fetch.request(`requesters/invite_multiple`, {
			method: 'POST',
			body: {ids: selectedRows.map((row) => row.id).join()},
		}).then(() => {
			let successMsg = this.intl.t(`fs.clients.flash_message.activation_email_sent`, { count: selectedRows.length, entity: this.intl.t(`fs.modules.${selectedRows.length > 1 ? 'contacts' : 'contact'}`) });
			this.flashMessages.success(`${successMsg} ${this.intl.t('fs.clients.flash_message.refresh_page')}`);
			this.selectedRowIds = [];
			resetSelectionCallback();
			this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}) inviteContacts;

	@task(function* (selectedRows, resetSelectionCallback) {
		yield this.fetch.request(`requesters/unblock_multiple`, {
			method: 'POST',
			body: {ids: selectedRows.map((row) => row.id).join()},
		}).then((data) => {
			if(data.success.length > 0) {
				let successMsg = this.intl.t(`fs.clients.flash_message.contacts_unblocked`, { count: selectedRows.length, entity: this.intl.t(`fs.modules.${data.success.length > 1 ? 'contacts' : 'contact'}`) });
				this.flashMessages.success(`${successMsg} ${this.intl.t('fs.clients.flash_message.refresh_page')}`);
			}
			if (data.failure.length > 0) {
				this.flashMessages.danger(this.intl.t(`fs.clients.flash_message.contacts_unblocked_failed`, { count: data.failure.length, entity: this.intl.t(`fs.modules.${data.failure.length > 1 ? 'contacts' : 'contact'}`) }));
			}
			this.selectedRowIds = [];
			resetSelectionCallback();
			this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}) unblockContacts;

	@action
	rowSelectionCallback(selectedRows) {
		this.selectedRowIds = selectedRows.map((row) => row.id);
	}

	@action
	async updateFilter(state, dropdown, resetSelectionCallback) {
		resetSelectionCallback?.();
		this.state = state;
		this.page = 1;// reset pagination on filter change
		this.searchTerm = '';
		this.setQueryParams();
		this.isFilterDataLoading = true;
		await this.getContactsForClient.perform(CONTACT_UPDATE_REASON.FILTER);
		this.isFilterDataLoading = false;

		dropdown?.actions?.close();
	}

	@action
	setQueryParams() {
		this.queryParams = {
			...this.queryParams,
			state: this.state,
			order_by: SORT_KEY_MAP[this.sortBy],
			order_type: this.dir,
			page: this.page,
			q: this.searchTerm,
		};
		this.router.transitionTo({ queryParams: this.queryParams });
	}

	@action
	setPageNav({ page }) {
		// page: updated page number
		this.page = page;
		this.setQueryParams();
		const updateReason = this.contactUpdateReason === CONTACT_UPDATE_REASON.SEARCH ? CONTACT_UPDATE_REASON.SEARCH : CONTACT_UPDATE_REASON.PAGINATION;
		this.getContactsForClient.perform(updateReason);
	}

	@action
	sortFunction({ page, dir, sortBy }) {
		this.page = page;
		this.sortBy = sortBy;//SORT_KEY_MAP[sortBy];
		this.dir = dir;
		this.setQueryParams();
		this.getContactsForClient.perform(CONTACT_UPDATE_REASON.SORT);
	}

	/**
	 * `keyboardShortcutHandler` method used to do respective things input from the ember-table-wrapper component
	 *
	 * @param {*} row row which are selected or highlighted
	 * @param {*} rowAction based on the rowAction, respective function should be done. eg. prev, next etc..
	 */
	@action
	keyboardShortcutHandler(row, rowAction) {
		switch (rowAction?.action) {
			case 'prev':
				this.page > 1 && this.setPageNav({ page: this.page - 1 });
				break;

			case 'next':
				this.hasNext && this.setPageNav({ page: this.page + 1 });
				break;

			case 'enter':
				this.selectContact(row.id);
				break;
		}
	}

	@action
	selectContact(contactId) {
		this.router.transitionTo({
			queryParams: { ...this.routerQueryParams, selected_item: contactId },
		});
	}

	@action
	backToContacts() {
		this.getContactsForClient.perform(CONTACT_UPDATE_REASON.INIT);
	}

	@action
	showAddContactModal() {
		console.log(this.currentAccount);
		this.contactModel = this.store.createRecord('requester', { 
			belongsToWorkspaceIds: [Number(this.args.parentModel.id)],
			timeZone: this.currentAccount.timeZone,
			language: this.currentAccount.language,
			timeFormat: this.currentAccount.timeFormat
		});
		this.showAddModal = true;
	}

	@action
	onModelClose() {
		this.showAddModal = false;
	}

	@action
	saveSuccessCallback(model) {
		this.selectContact(model.id);
	}

	@action
	onSearchAction() {
		this.page = 1;
		this.setQueryParams();
		this.getContactsForClient.perform(CONTACT_UPDATE_REASON.SEARCH);
	}

	@action
	onSearchClear() {
		this.searchTerm = '';
		this.page = 1;
		this.setQueryParams();
		this.getContactsForClient.perform(CONTACT_UPDATE_REASON.PAGINATION);
	}

	@action
	openConfirmationDeactivationModal(...args) {
		// caching the arguments received from ember table wrapper on selection of rows
		// this arguments will be used once user clicks on confirm button in confirmation modal for deactivation
		this.cachedRowSelectionArgs = args;
		this.deactivationModalTitleSubject = `${args[0]?.length} ${this.intl.t(args[0]?.length > 1 ? 'fs.modules.contacts' : 'fs.modules.contact')}`;
		this.showConfirmDeactivationModal = true;
	}

	@action
	confirmDeactivation() {
		this.deactivateContacts.perform(...this.cachedRowSelectionArgs);
		this.showConfirmDeactivationModal = false;
		this.deactivationModalTitleSubject = '';
	}

	@action
	onConfirmModalClose() {
		this.showConfirmDeactivationModal = false;
		this.cachedRowSelectionArgs = [];
		this.deactivationModalTitleSubject = '';
	}

	@action
	onInvalidLength(searchTerm) {
		if(isEmpty(searchTerm)) {
			this.onSearchClear.call();
		}
	}

	get showTableLoadingSpinner() {
		return this.isTableDataLoading || this.filterTriggered;
	}

	get canManageContacts() {
		return this.clientsService.canManageContacts && CLIENT_STATES[this.args.parentModel?.state] === 'active';
	}
}
