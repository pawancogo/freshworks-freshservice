import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set } from '@ember/object';
import { run } from '@ember/runloop';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';
import FieldUtils from 'freshservice/utils/field-utils';

import {
	CLIENT_EXPORT_OPTIONS,
	EXPORT_CONTACT_FILTER_TYPE,
} from 'freshservice/constants/common/export_module_fields';
import { generateExportFormFields } from 'freshservice/utils/clients/export';
import translatePaths from 'freshservice/utils/translate-path-value';

const ROW_HEIGHT = 24;
const EXPORT_FORMAT = 'csv';

/**
 * The existing component `export-module-fields` works with the form fields response of a particular module,
 * but for client modules, we need to make an API call and display the export fields based on the dynamic response.
 * Hence, we are creating a new component to handle this export logic.
 */
export default class ExportComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service store;

	@tracked model = {};
	@tracked filterModel = { contact_type: 'all' };
	@tracked totalFieldsCount = 0;
	@tracked selectedFieldsCount = 0;
	@tracked selectedWorkspace = [];
	@tracked isExportFieldsLoading = false;
	@tracked hasIndeterminateSelection = false;
	@tracked isAllFieldsSelected = false;
	@tracked selectedStatusOption = CLIENT_EXPORT_OPTIONS?.all?.id;
	@tracked selectedStatusLabel = this.intl.t(CLIENT_EXPORT_OPTIONS?.all?.label);

	statusOptions = CLIENT_EXPORT_OPTIONS;
	contactExportOptions = translatePaths(EXPORT_CONTACT_FILTER_TYPE, this.intl);

	constructor() {
		super(...arguments);
		this.filterModel = EmberObject.extend(this.filterModel).create(
			getOwner(this).ownerInjection()
		);
		this.fetchExportFields.perform();
		if(this.args.exportSpecificClients) {
			this.selectedStatusOption = CLIENT_EXPORT_OPTIONS?.specific?.id;
			this.selectedStatusLabel = this.intl.t(
				CLIENT_EXPORT_OPTIONS?.specific?.label)
			this.selectedWorkspace = this.args.exportClientIds;
		}
	}

	@action
	setSelectedOption(option, dropdown) {
		this.selectedStatusOption = option.id;
		this.selectedStatusLabel = this.intl.t(`${option.label}`);

		dropdown?.actions?.close();
	}

	get moduleName() {
		return this.args.moduleName;
	}

	get moduleNamePlural() {
		return pluralize(this.moduleName);
	}

	get isWorkspaceExport() {
		return this.moduleName === 'workspace';
	}

	get isRequesterExport() {
		return this.moduleName === 'requester';
	}

	get modalTitle() {
		return this.intl.t(
			`fs.common.export_fields.client.${this.moduleName}_title`
		);
	}

	get importInlineMessage() {
		// if the module is requester , show it as contact
		let moduleName = this.isRequesterExport ? 'contact' : this.moduleName;
		return this.intl.t("fs.clients.list.export.step1_export_info", {
			modules: this.intl.t(`fs.modules.${pluralize(moduleName)}`),
			client: this.args.model.name,
		})
	}

	get hasUnsavedClientFilter() {
		return !!this.args.queryHash;
	}

	@(task(function* () {
		this.isExportFieldsLoading = true;
		this.formSchema = null;
		try {
			const response = yield this.fetch.request(
				`${this.moduleNamePlural}/configure_export`,
				{
					method: 'GET',
				}
			);
			this.formSchema = generateExportFormFields(response.export_fields);
			this.totalFieldsCount = this.formSchema.fields.length;
			this.updateAllFieldsWithState(true);
			this.updateModalHeight();
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		} finally {
			this.isExportFieldsLoading = false;
		}

		run.next(() => {
			this.updateModalHeight();
		});
	}).restartable())
	fetchExportFields;

	get clientExportAdditionalParams() {
		return {
			filter: this.args.modelView?.id,
			data_hash: this.hasUnsavedClientFilter
				? FieldUtils.handlePrefixPostProcessing((this.args.modelView?.queryHash ?? []), false)
				: [],
		};
	}

	get selectedViewName() {
		if (this.args.modelView.default) {
			return this.intl.t(
				`fs.common.module_views.workspace.${this.args.modelView.name}`
			);
		}

		return this.args.modelView.name;
	}

	updateAllFieldsWithState(checked) {
		this.model = this.formSchema.fields.reduce((acc, field) => {
			acc[field.name] = checked;
			return acc;
		}, {});

		this.selectedFieldsCount = checked ? this.totalFieldsCount : 0;
		this.hasIndeterminateSelection = false;
		this.isAllFieldsSelected = checked;
	}

	updateModalHeight() {
		const dom = document.querySelector(
			'.export-fields-modal .fieldset-wrapper'
		);
		dom && (dom.style.height = this.totalFieldsCount * ROW_HEIGHT + 'px');
	}

	@action
	toggleSelectAll(event) {
		const checked = event.target.checked;
		this.updateAllFieldsWithState(checked);
	}

	@action
	checkboxClick(model, fieldName, isSelected) {
		set(model, fieldName, isSelected);

		this.selectedFieldsCount = isSelected
			? this.selectedFieldsCount + 1
			: this.selectedFieldsCount - 1;
		this.hasIndeterminateSelection =
			this.selectedFieldsCount !== 0 &&
			this.selectedFieldsCount < this.totalFieldsCount;
		this.isAllFieldsSelected =
			this.selectedFieldsCount === this.totalFieldsCount;
	}

	@action
	onWorkspaceChange(model, property, value) {
		this.selectedWorkspace = value;
	}

	get workspaceSearchUrl() {
		return '/search/autocomplete/workspaces';
	}

	get disableExportAction() {
		if (this.selectedStatusOption === 'specific') {
			return (
				this.selectedFieldsCount.length < 1 || this.selectedWorkspace.length < 1
			);
		}
		return this.selectedFieldsCount < 1;
	}

	getFormData() {
		let selectedDefaultFields = {};
		let selectedCustomFields = {};

		this.formSchema.fields.forEach((field) => {
			if (field.name in this.model && this.model[field.name]) {
				if (field.isDefaultField) {
					// field label for constant fields
					selectedDefaultFields[field.name] = field.label;
				} else {
					selectedCustomFields[field.name] = field.label;
				}
			}
		});

		return {
			default_fields: selectedDefaultFields,
			custom_fields: selectedCustomFields,
		};
	}

	getDataHash() {
		let dataHash = [];
		switch (this.selectedStatusOption) {
			case 'active':
				dataHash.push({
					condition: 'workspace_state',
					operator: 'is',
					value: 1,
					type: 'default',
				});
				break;
			case 'specific':
				dataHash.push({
					condition: 'workspace_ids',
					operator: 'in',
					value: this.selectedWorkspace.map((workspace) => workspace.id),
					type: 'default',
				});
				break;
		}

		return dataHash;
	}

	@(task(function* () {
		let selectedFields = this.getFormData();

		if (this.selectedFieldsCount >= 1) {
			let paramsBody = {
				format: EXPORT_FORMAT,
				model: this.args.module,
				export_fields: selectedFields.default_fields,
				custom_fields: selectedFields.custom_fields,
				data_hash: this.getDataHash(),
			};

			if (this.isRequesterExport) {
				paramsBody.all_contacts = this.filterModel.contact_type === 'all';
			}

			if (this.isWorkspaceExport) {
				paramsBody = {
					...paramsBody,
					...this.clientExportAdditionalParams,
				};
			}

			yield this.fetch
				.request(`${this.moduleNamePlural}/export`, {
					method: 'POST',
					body: paramsBody,
				})
				.then(() => {
					this.flashMessages.info(
						this.intl.t('fs.common.export_fields.client.success_msg')
					);
					this.args.onModalClose?.();
				})
				.catch((error) => {
					let errmsg = this.intl.t(
						'fs.common.export_fields.export_limit_exceed_msg'
					);
					if (error?.message === errmsg) {
						this.flashMessages.danger(errmsg);
					} else if (error?.code === 'access_denied') {
						this.flashMessages.danger(this.intl.t('fs.errors.access_denied'));
					} else {
						this.flashMessages.danger(
							this.intl.t('fs.errors.something_went_wrong')
						);
					}
				});
		}
	}).drop())
	exportFields;
}
