import TrackRenderTime from 'freshservice/components/track-render-time/component';
import { action, set } from '@ember/object';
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
} from 'freshservice/constants/clients/departments-table-config';
import { AUTO_COMPLETE_FIELDS } from 'freshservice/constants/clients/details';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { handleFormFailure } from 'freshservice/utils/clients/common';

export default class ClientDetailsDepartmentsComponent extends TrackRenderTime {
	@service intl;
	@service store;
	@service formservFormSchema;
	@service flashMessages;
	@service router;
	@service('clients') clientsService;
	@service('msp.department-form') departmentFormService;

	@tracked departments = [];
	@tracked searchTerm = '';
	@tracked showAddModal = false;
	@tracked departmentModel = {};
	@tracked page = this.routerQueryParams?.page || 1;
	@tracked sortBy = this.routerQueryParams?.order_by;
	@tracked dir = this.routerQueryParams?.order_type;
	perPage = this.clientsService.getValidPerPage(this.routerQueryParams?.per_page);
	@tracked totalRecords = 0;
	@tracked fieldValidations;
	@tracked showErrors;
	@tracked disableSubmit = true;
	@tracked formSchema;
	@tracked fromSearch = false;
	@tracked isInitDataLoading;
	@tracked isTableDataLoading = false;

	tableConfig = {
		clientModel: this.args.model,
		deleteCallback: () => {
			// Once department is deleted, we need to reload the departments list to not show empty page if last item is deleted in the page
			// or Show the first page if the current page is unavailable after deletion
			this.getDepartmentsForClient.perform();
		},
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
	};

	@reads('router.currentRoute.queryParams') routerQueryParams;
	@reads('router.currentRoute.params.client_id') clientId;

	get nameForTrackingRenderTime()  {
		return 'client_details_departments_tab';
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

	get columns() {
		this.tableHeaders.forEach((header, index) => {
			header.isSortable = this.searchTerm
				? false
				: TABLE_HEADERS[index]?.isSortable;
		});
		return tableHeadersBuilder({
			headers: this.tableHeaders,
			tableConfig: TABLE_CONFIG,
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		});
	}

	constructor() {
		super(...arguments);
		this.initialize();
	}

	async initialize() {
		/**
		 * The reason for reopening custom fields in department is to ensure that
		 * the custom fields are available in the store before the department model gets created.
		 */
		this.updateLoadingState(false, true);
		await this.departmentFormService.reopenCustomFieldsInDepartment();
		// if user tries to land on depart details page directly using url
		// there is no need to load all the departments until back button is pressed
		if (!this.args.selectedItem) {
			this.getDepartmentsForClient.perform();
		}
	}

	@task(function* (fromSearch = false) {
		this.updateLoadingState(fromSearch, true);
		let pageInvalid = false;
		try {
			set(this, 'fromSearch', fromSearch);
			const apiQueryParams = {
				workspace_id: this.clientId,
				...this.queryParams,
			};
			const response = yield this.store.query('department', apiQueryParams);
			if(response?.meta?.total_pages > 0 && this.page > response?.meta?.total_pages) {
				this.page = 1;
				this.setQueryParams();
				pageInvalid = true;
				this.getDepartmentsForClient.perform(fromSearch);
				return;
			}
			this.departments = response.toArray();
			this.totalRecords = response?.meta?.total_items || 0;
			const totalNoOfPages = Math.ceil(this.totalRecords / this.perPage);
			this.hasNext = this.page < totalNoOfPages;
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		} finally {
			!pageInvalid && this.updateLoadingState(fromSearch, false);
		}
	})
	getDepartmentsForClient;

	@task(function* () {
		this.formSchema = yield this.departmentFormService.fetchFormFields({
			onBeforeFieldMap: this.onBeforeFieldMap.bind(this),
		});

		// for msp we dont need to show head name and prime user name fields
		if (this.formSchema.fields?.length) {
			const nonMspFields = ['head_name', 'prime_user_name', 'domain_names'];
			this.formSchema.fields = this.formSchema.fields.filter((item) => !nonMspFields.includes(item.name));
		}

		this.departmentModel = this.store.createRecord('department');
		this.departmentFormService.buildValidationSchema(this.departmentModel, this.formSchema.fields);
	})
	generateFormSchema;

	updateLoadingState(fromSearch, isLoading) {
		if (fromSearch) {
			this.isTableDataLoading = isLoading;
		} else {
			this.isInitDataLoading = isLoading;
		}
	}

	onBeforeFieldMap(field, processArgs) {
		// In case of department head and prime user, set fieldType to default_requester, such that the field is rendered as a searchable dropdown
		if (AUTO_COMPLETE_FIELDS.includes(field.name)) {
			field.fieldType = 'default_requester';
			processArgs.fieldType = 'auto-complete';
			processArgs._options.fieldOptions = {
				multiple: false,
				creatable: false,
			};
		}
		// For department - dropdown custom fields, BE expects the `value` to be sent in the payload
		if (field.type === 'custom_dropdown' && (field.dom_type === 'dropdown_blank' || field.dom_type === 'dropdown') && field.choices.length) {
			processArgs._options.optionValuePath = 'value';
			processArgs._options.allowNull = false;
			processArgs._options.fieldOptions = {
				allowClear: true
			}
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
	onSearchAction() {
		this.page = 1;
		this.setQueryParams();
		this.getDepartmentsForClient.perform(true);
	}

	@action
	onSearchClear() {
		this.searchTerm = '';
		this.page = 1;
		this.setQueryParams();
		this.getDepartmentsForClient.perform(true);
	}

	@action
	setPageNav({ page }) {
		// page: updated page number
		this.page = page;
		this.setQueryParams();
		this.getDepartmentsForClient.perform(true);
	}

	@action
	sortFunction({ page, dir, sortBy }) {
		this.page = page;
		this.sortBy = sortBy;
		this.dir = dir;
		this.setQueryParams();
		this.getDepartmentsForClient.perform(true);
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
				this.selectDepartment(row.id);
				break;
		}
	}

	@action
	selectDepartment(departmentId) {
		this.router.transitionTo({
			queryParams: { ...this.routerQueryParams, selected_item: departmentId },
		});
	}

	@action
	onInvalidLength(searchTerm) {
		if(isEmpty(searchTerm)) {
			this.onSearchClear.call(this);
		}
	}

	@action
	showAddDepartmentModal() {
		this.generateFormSchema.perform();
		this.showAddModal = true;
		this.disableSubmit = true;
	}

	@action
	update(departmentModel, fieldName, value) {
		this.disableSubmit = false;
		// set on the model first
		departmentModel.set(fieldName, value);
	}

	@action
	onModelClose() {
		this.departmentModel?.rollbackAttributes?.();
		this.showAddModal = false;
		this.showErrors = false;
	}

	@action
	backToDepartments() {
		if (!this.departments?.length) {
			this.getDepartmentsForClient.perform();
		}
	}

	@action
	async saveDepartment() {
		try {
			this.showErrors = true;
			let { validations } = await this.departmentModel.validate();
			if (!validations.isValid) {
				return;
			}
			await this.departmentModel.save({
				adapterOptions: {
					clientId: this.clientId,
				},
			});
			this.departments.unshiftObject &&
			this.departments.unshiftObject(this.departmentModel);
			this.totalRecords++;
			this.selectDepartment(this.departmentModel.id);
			this.flashMessages.success(
				this.intl.t('fs.clients.flash_message.creation_success', {
					module: this.intl.t('fs.modules.department'),
					moduleName: 'department'
				})
			);
			this.onModelClose();
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		}
	}
}
