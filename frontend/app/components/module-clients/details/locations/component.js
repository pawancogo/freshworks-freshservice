import TrackRenderTime from 'freshservice/components/track-render-time/component';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import {
	tableHeadersBuilder,
	sortableColumnsArrayBuilder,
} from 'freshservice/utils/ember-table-utils';
import {
	TABLE_CONFIG,
	TABLE_HEADERS,
} from 'freshservice/constants/clients/locations-table-config';
import {
	LOCATION_FORM,
	LOCATION_FORM_VALIDATION,
} from 'freshservice/constants/clients/forms';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { handleFormFailure } from 'freshservice/utils/clients/common';

export default class ClientDetailsLocationsComponent extends TrackRenderTime {
	@service intl;
	@service store;
	@service router;
	@service('clients') clientsService;
	@service flashMessages;

	@tracked locations = [];
	@tracked searchTerm = '';
	@tracked locationModel = {};
	@tracked showAddModal = false;
	@tracked showErrors = false;
	@tracked page = this.routerQueryParams?.page || 1;
	@tracked sortBy = this.routerQueryParams?.order_by;
	@tracked dir = this.routerQueryParams?.order_type;
	perPage = this.clientsService.getValidPerPage(this.routerQueryParams?.per_page);
	@tracked totalRecords = 0;
	tableConfig = {
		clientModel: this.args.model,
		deleteCallback: () => {
			// Once location is deleted, we need to reload the locations list to not show empty page if last item is deleted in the page
			// or Show the first page if the current page is unavailable after deletion
			this.getLocationsForClient.perform();
		},
		canDelete: this.clientsService.canManageLocations,
		hideEdit: !this.clientsService.canManageLocations
	};
	@tracked disableSubmit = true;
	@tracked fromSearch = false;
	@tracked isInitDataLoading;
	@tracked isTableDataLoading = false;

	@reads('router.currentRoute.queryParams') routerQueryParams;
	@reads('router.currentRoute.params.client_id') clientId;
	exportConfig = {
		module: 'location',
	}

	get nameForTrackingRenderTime()  {
		return 'client_details_locations_tab';
	}

	get columns() {
		this.tableHeaders.forEach((header, index)=>{
			header.isSortable = this.searchTerm ? false : TABLE_HEADERS[index]?.isSortable;
		})
		const columns = tableHeadersBuilder({
			headers: this.tableHeaders,
			tableConfig: TABLE_CONFIG,
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		});

		return columns;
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

	tableHeaders;
	placeholderText = 'location';
	sortParams;

	formSchema = translatePaths(LOCATION_FORM, this.intl);
	queryParams = {
		order_by: this.sortBy,
		order_type: this.dir,
		page: this.page,
		per_page: this.perPage,
	};

	@task(function* (fromSearch = false) {
		this.updateLoadingState(fromSearch, true);
		let pageInvalid = false;
		try {
			set(this, 'fromSearch', fromSearch);
			const apiQueryParams = { workspace_id: this.clientId, ...this.queryParams };
			const response = yield this.store.query('location', apiQueryParams);
			if(response?.meta?.total_pages > 0 && this.page > response?.meta?.total_pages) {
				pageInvalid = true;
				this.page = 1;
				this.setQueryParams();
				this.getLocationsForClient.perform(fromSearch);
				return;
			}
			this.locations = response.toArray();
			this.totalRecords = response?.meta?.total_items || 0;
			const totalNoOfPages = Math.ceil(this.totalRecords / this.perPage);
			this.hasNext = this.page < totalNoOfPages;
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		} finally {
			!pageInvalid && this.updateLoadingState(fromSearch, false);
		}
	})
	getLocationsForClient;

	updateLoadingState(fromSearch, isLoading) {
		if (fromSearch) {
			this.isTableDataLoading = isLoading;
		} else {
			this.isInitDataLoading = isLoading;
		}
	}

	constructor() {
		super(...arguments);
		// if user tries to land on location details page directly using url
		// there is no need to load all the locations until back button is pressed
		this.tableHeaders = translatePaths(deepCloneNestedObject(TABLE_HEADERS), this.intl);
		this.sortParams = this.tableHeaders.map((header) => {
			return { sortKey: header.id, label: header.label };
		});
		if (!this.args.selectedItem) {
			this.getLocationsForClient.perform();
		}
	}

	@action
	setQueryParams() {
		this.queryParams = {
			...this.queryParams,
			order_by: this.sortBy,
			order_type: this.dir,
			page: this.page,
			q: this.searchTerm,
		};
		this.router.transitionTo({ queryParams: this.queryParams });
	}

	@action
	importButtonAction() {}

	@action
	onSearchAction() {
		this.page = 1;
		this.setQueryParams();
		this.getLocationsForClient.perform(true);
	}

	@action
	onSearchClear() {
		this.searchTerm = '';
		this.page = 1;
		this.setQueryParams();
		this.getLocationsForClient.perform(true);
	}

	@action
	setPageNav({ page }) {
		// page: updated page number
		this.page = page;
		this.setQueryParams();
		this.getLocationsForClient.perform(true);
	}

	@action
	sortFunction({ page, dir, sortBy }) {
		this.page = page;
		this.sortBy = sortBy;
		this.dir = dir;
		this.setQueryParams();
		this.getLocationsForClient.perform(true);
	}

	@action
	showAddLocationModal() {
		this.disableSubmit = true;
		this.locationModel = this.store.createRecord('location');
		this.locationModel.reopen(LOCATION_FORM_VALIDATION);
		this.showAddModal = true;
	}

	@action
	onInvalidLength(searchTerm) {
		if(isEmpty(searchTerm)) {
			this.onSearchClear.call(this);
		}
	}

	@action
	onModelClose() {
		this.showAddModal = false;
		this.showErrors = false;
	}

	@action
	selectLocation(locationId) {
		this.router.transitionTo({
			queryParams: { ...this.routerQueryParams, selected_item: locationId },
		});
	}

	@action
	backToLocations() {
		if(!this.locations?.length) {
			this.getLocationsForClient.perform();
		}
	}

	@action
	async saveLocation() {
		try {
			this.showErrors = true;
			let { validations } = await this.locationModel.validate();
			if (!validations.isValid) {
				return;
			}
			await this.locationModel.save({
				adapterOptions: {
					clientId: this.clientId,
				},
			});
			this.locations.unshiftObject &&
				this.locations.unshiftObject(this.locationModel);
			this.selectLocation(this.locationModel.id);
			this.flashMessages.success(
				this.intl.t('fs.clients.flash_message.creation_success', {
					module: this.intl.t('fs.modules.location'),
					moduleName: 'location'
				})
			);
			this.onModelClose();
			this.totalRecords++;
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		}
	}

	@action
	update(locationModel, fieldName, value) {
		this.disableSubmit = false;
		// set on the model first
		locationModel.set(fieldName, value);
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
				this.selectLocation(row.id);
				break;
		}
	}
}
