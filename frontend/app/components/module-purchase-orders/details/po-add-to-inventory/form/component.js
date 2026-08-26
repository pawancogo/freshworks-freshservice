import Component from '@glimmer/component';
import DS from 'ember-data';

import moment from 'moment';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { set, get, computed, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { buildValidations } from 'ember-cp-validations';

import constructNestedFieldService from 'freshservice/utils/construct-nested-field-choices';
import populateValidations from 'freshservice/utils/populate-validations';
import modifyNestedFieldValidation from 'freshservice/utils/validate-nested-field';
import { isCustomLookupField } from 'freshservice/constants/assets/asset-filter-view';

import {
	DATA_TYPE,
	FIELD_TYPE,
	AUTOCOMPLETE_LINK,
	DATE_FIELD_OPTIONS,
	AUTOCOMPLETE_FIELDS,
	DOMAIN_API_PAGE_LIMIT
} from 'freshservice/constants/purchase-orders/add-to-inventory';
import { WORKSPACE_FIELD_ADDITIONAL_CONFIG } from 'freshservice/constants/common/form-field-configs/default';

const nestedFieldOptions = (options, field) => {
	return {
		id: field.id,
		name: options.level1[0],
		label: field.label,
		editable: true,
		getChoices: options.level1[1],
		inputType: "power-select-dependent-field",
		renderInPlace: true,
		optionValuePath: "id",
		optionLabelPath: "value",
		placeholder: "Select",
		disableCamelize: true,
		custom: true,
		fields: [
			{
				name: options.level2[0],
				label: field.levels[0].label,
				editable: true,
				getChoices: options.level2[1],
				inputType: "power-select-dependent-field",
				renderInPlace: true,
				optionValuePath: "id",
				optionLabelPath: "value",
				placeholder: "Select",
				disableCamelize: true,
				custom: true,
				required: true,
				disabled:true,
				fields: [
					{
						name: options.level3[0],
						label: field.levels[1]?.label,
						editable: true,
						getChoices: options.level3[1],
						inputType: "power-select-dependent-field",
						renderInPlace: true,
						optionValuePath: "id",
						optionLabelPath: "value",
						placeholder: "Select",
						disableCamelize: true,
						custom: true,
						fields: [],
						required: true,
						disabled: true
					},
				]
			},
		],
	};
};

export default class Form extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;

	@tracked typeFieldAttrs = [];
	@tracked modelSchema = null;
	@tracked ancestorAssetId = null;
	@tracked showAssetList = false;
	@tracked addNew = true;
	@tracked showAddItemError = false;
	@tracked dependentId = null;
	@tracked groupId = null;
	@tracked isDepartmentAsDependent = false;
	@tracked isGroupAsDependent = false;
	@tracked assetRequiredField = {
		assetTag: false,
		serialNumber: false
	}
	@tracked addItems = 1;
	@tracked isConsumable = this.args.product.asset_type!="hardware";
	@tracked fields	= {
		'default': [],
		'type_fields': []
	};

	get submitText() {
		return (this.isConsumable) ? this.intl.t('fs.purchase_orders.details.add_to_inventory') : this.intl.t('fs.common.next');
	}

	get maxAssets() {
		return this.received - this.args.product.associated_assets_count;
	}

	get product() {
		return this.args.product;
	}

	get purchaseOrder() {
		return this.args.purchaseOrder;
	}

	get associatedCount() {
		return this.product.associated_assets_count ? this.product.associated_assets_count : 0;
	}

	get received() {
		return this.product.received ? this.product.received : 0;
	}

	@computed('fields', 'ancestorAssetId', 'dependentId', 'groupId')
	get formSchema() {
		let fields = [];

		let mergedField = [...this.fields.default, ...this.fields.type_fields];
		let assetTypeId = this.ancestorAssetId;

		let default_fields = [`acquisition_date_${assetTypeId}`, `asset_state_${assetTypeId}`, 'location_id'];
		let remove_fields = [`product_${assetTypeId}`, `vendor_${assetTypeId}`, 'asset_type_id', `cost_${assetTypeId}`];

		if(!this.isConsumable) {
			remove_fields.push('asset_tag', `serial_number_${assetTypeId}`);
		} else {
				remove_fields.push(`quantity_${assetTypeId}`)
		}

		mergedField.forEach(field => {
			if(!this.isConsumable && (field.name == 'asset_tag' || field.name == `serial_number_${assetTypeId}`)) {
				// Faces issue while assigning with equal to (this.assetRequiredField.assetTag = field.required).
				// Issue in console is - (You can mark the property as `@tracked`, or use `@ember/object#set` to do this.)
				// So using the set prop. NEED TO CHECK
				if(field.name == 'asset_tag') {
					// CHECK the above comments, before changing the set()
					set(this.assetRequiredField, 'assetTag', field.required);
				}

				if(field.name == `serial_number_${assetTypeId}`) {
					// CHECK the above comments, before changing the set()
					set(this.assetRequiredField, "serialNumber", field.required);
				}
			}

			if(default_fields.includes(field.name) || !remove_fields.includes(field.name) && field.required) {
				let defaultOptions = {
					id: field.id,
					name: field.name,
					label: field.label,
					required: field.required,
					placeholder: field.label,
					inputType: `${FIELD_TYPE[field.field_type]}`,
					custom: !field.default_field,
					editable: true,
					disableCamelize: true
				}

				if(field.name == `warranty_${assetTypeId}`) {
					defaultOptions['inputType'] = 'textarea-field';
					defaultOptions['fieldOptions'] = {
						customType: 'warranty-field'
					}
				}

				// For Hardware we won't use the display name, instead of we are using it as asset prefix name.
				if(!this.isConsumable && field.name == "name") {
					defaultOptions.label = this.intl.t('fs.purchase_orders.details.ati_tab.form.asset_name_prefix');
					defaultOptions.placeholder = this.intl.t('fs.purchase_orders.details.ati_tab.form.asset_name_prefix');
				}

				let dropdownOptions = {};
				let autoCompleteOptions = {};

				if(isCustomLookupField(field)) {
					dropdownOptions = {
						renderInPlace: true
					}

					autoCompleteOptions = {
						searchEnabled: true,
						inputType: "auto-complete",
						link: field.lookup_config.link,
						optionValuePath: null,
						optionLabelPath: "value",
						optionTargetPath: "results",
						minSearchCharLength: 2,
						searchPlaceholder:  this.intl.t("fs.applications.select2.input_too_short", {
							minCharacter: "2"
						})
					}
				}

				if(field.field_type == 'dropdown') {
					dropdownOptions = {
						renderInPlace: true,
						optionValuePath: 'value',
						optionLabelPath: 'label',
						getChoices: field.choices ? field.choices : []
					}


					if(AUTOCOMPLETE_FIELDS.includes(field.name)) {
						autoCompleteOptions = {
							searchEnabled: true,
							inputType: "auto-complete",
							link: `${this.fetch.host}${AUTOCOMPLETE_LINK[field.name]}`,
							optionTargetPath:
								field.name == "location_id" ? "locations" : "results",
							optionValuePath: null, //(field.name == 'agent_id') ? 'user_id': 'id',
							optionLabelPath: field.name == "location_id" ? "name" : "value",
							minSearchCharLength: 2,
							searchPlaceholder:  this.intl.t("fs.applications.select2.input_too_short", {
								minCharacter: "2"
							})
						}

						if(field.name == 'user_id' && this.dependentId) {
							autoCompleteOptions.link = `${this.fetch.host}${AUTOCOMPLETE_LINK[field.name]}?dept_id=${this.dependentId}`;
						} else if (field.name == 'agent_id' && this.groupId) {
							autoCompleteOptions.link = `${this.fetch.host}${AUTOCOMPLETE_LINK[field.name]}?group_id=${this.groupId}`;
						}
					}

					if(field.name === "group_id") {
						autoCompleteOptions.optionTargetPath = "groups"
					}
				}
				
				if(field.field_type == "nested_field") {
					let level1 = [], level2 = [], level3 = [], list = {};

					list = constructNestedFieldService.constructNestedFieldChoices(field.choices, {level1, level2, level3});

					let options = {
						'level1': [field.name, list.level1],
						'level2': [field.levels[0]?.name, list.level2],
						'level3': [field.levels[1]?.name, list.level3]
					}

					defaultOptions = Object.assign({}, defaultOptions, nestedFieldOptions(options, field));
					defaultOptions.isNestedField = true;
					defaultOptions.levels = [
						field.name,
						field.levels[0]?.name,
						field.levels[1]?.name
					];
				}

				let dropdownExtra = {};

				if (field.name == `domain_${assetTypeId}`) {
					dropdownExtra = {
						optionTargetPath: "domains",
						link: `${this.fetch.host}domains?per_page=${DOMAIN_API_PAGE_LIMIT}&page=1`,
						getChoices: [],
						optionValuePath: 'id',
						optionLabelPath: 'name'
					}
				}

				if(field.field_type == "date") {
					DATE_FIELD_OPTIONS.dateFormat = this.currentAccount.accountDateFormat;
					dropdownOptions['fieldOptions'] = DATE_FIELD_OPTIONS;
				}

				//Added for End of Life Field
				if (field.field_type == "date_only") {
                    DATE_FIELD_OPTIONS.dateFormat = this.currentAccount.accountDateFormat;
                     DATE_FIELD_OPTIONS.maxDate = moment().add(300, 'y');
                    dropdownOptions['fieldOptions'] = DATE_FIELD_OPTIONS;
                }

                let fieldOptions = Object.assign(
					{},
					defaultOptions,
					dropdownOptions,
					autoCompleteOptions,
					dropdownExtra
				);

				if (fieldOptions.name.includes('workspace')) {
					if (fieldOptions.name !== 'workspaceId') {
 						fieldOptions.name = 'workspaceId';
 					}
					const workspaces = this.currentUser.getPrivilegedWorkspaces('view_ci', false, false);
					set(fieldOptions, 'getChoices', workspaces);
					Object.keys(WORKSPACE_FIELD_ADDITIONAL_CONFIG).forEach(key => {
						set(fieldOptions, key, WORKSPACE_FIELD_ADDITIONAL_CONFIG[key]);
					});
					set(this, 'modelSchema.workspaceId', this.purchaseOrder.workspaceId);
					if (workspaces.length === 1) {
						set(fieldOptions, 'editable', false);
					}
					set(fieldOptions, 'hidden', !this.currentAccount.isMultiWorkspaceMode);
				}

				fields.push(fieldOptions);
			}
		})
		return {
			formOptions: {
				name : 'add-to-inventory-form',
				class: 'ember-form'
			},
			fields: fields
		}
	}

	buildModelFields(fields, modal, fieldType) {
		let fieldObj = {};
		let assetTypeId = this.ancestorAssetId;
		// Default fields should be send in the request date either it is a non reqiuired fields.
		let default_fields = [`acquisition_date_${assetTypeId}`, `asset_state_${assetTypeId}`, `cost_${assetTypeId}`, `vendor_${assetTypeId}`, 'location_id'];
		let remove_fields = [];

		if(!this.isConsumable) {
			remove_fields.push('asset_tag', `serial_number_${assetTypeId}`);
		} else {
			remove_fields.push(`quantity_${assetTypeId}`);
		}

		fields.forEach((field) => {
			if(default_fields.includes(field.name) || !remove_fields.includes(field.name) && field.required) {
				field.default_field = (fieldType == 'default') ? true : false;

				this.defineFields(field, fieldObj);
			}
		});

		modal.reopen(fieldObj);
	}

	defineFields(field, fieldObj) {
		let dataType = field.data_type ? field.data_type : "string";

		fieldObj[field.name] = DS.attr(DATA_TYPE[dataType]);

		this.typeFieldAttrs.push(field.name);

		if(field.field_type == "nested_field" && field.levels.length > 0) {
			field.levels[0] && this.defineFields(field.levels[0], fieldObj); // Define fields for level 2
			field.levels[1] && this.defineFields(field.levels[1], fieldObj); // Defing fields for level 3
		}
	}

	setValidations() {
		let validationsJson = populateValidations(get(this, "formSchema.fields"));
		let Validations = buildValidations(validationsJson);
		get(this, "modelSchema").reopen(Validations);
	}

	setModelDefaults() {
		let { id, asset_type_id, cost } = this.product;

		this.modelSchema.customField.set(`product_${this.ancestorAssetId}`, id);
		this.modelSchema.customField.set(`vendor_${this.ancestorAssetId}`, this.purchaseOrder.vendorId);
		this.modelSchema.set('asset_type_id', asset_type_id);

		// HACK: To get the customField attributes while serializing data.
		this.modelSchema.set('typeFieldAttrs', this.typeFieldAttrs)

		// Pre-select values.
		if(!this.isConsumable) {
			this.modelSchema.customField.set(`asset_state_${this.ancestorAssetId}`, "4"); // Set the default as 'IN Stock -> 4'
			this.modelSchema.customField.set(`acquisition_date_${this.ancestorAssetId}`, new Date());
			this.modelSchema.customField.set(`cost_${this.ancestorAssetId}`, cost);
		}
	}

	handleConsumablesSubmit() {
		let data = this.modelSchema.serialize();

		data.asset.type_fields[`quantity_${this.ancestorAssetId}`] = this.addItems;
		delete data.asset.assets;

		this.purchaseOrder.addConsumableAssets(data).then( data => {
			this.args.closeModal();
			this.showAddItemError = false;
			let po = this.store.peekRecord('purchase-order',this.purchaseOrder.id);
			po.allowedActions = data.meta.actions;

			let successText = this.intl.t('fs.purchase_orders.details.flash_success_message');
			this.flashMessages.success(successText);
		}).catch((error) => {
			error.errors
			if (error.errors.length && error.errors[0].detail.code == "invalid_value") {
				let message = [];

				error.errors.filter((err) => {
					return (typeof err.detail == "object") ? true : false;
				}).forEach((data) => {
					let name_arr = data.detail.field.split('-');

					let msg = this.intl.t('fs.applications.errors.duplicate_field', {name: name_arr[2]})

					message.push(msg);
				});

				this.flashMessages.danger(message.join());
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}); // throw error in ui, skip callback
	}

	checkFordependentFields(parentField, childField) {
		let isParentHasRequired = false;
		let isChildHasRequired = false;

		this.fields.default.forEach((item) => {
			if(item.name == parentField && item.required == true) {
				isParentHasRequired = true;
			} else if (item.name == childField && item.required == true) {
				isChildHasRequired = true;
			}
		});

		return isParentHasRequired && isChildHasRequired;
	}

	async willDestroy() {
		if(this.modelSchema) {
			this.modelSchema.deleteRecord();
		}

		this.modelSchema = null;
		this.ancestorAssetId = null;
		this.showAssetList = false;

		super.willDestroy(...arguments);
	}

	constructor() {
		super(...arguments);

		let assetTypeId = this.product.asset_type_id;
		// Moce this to the Computed prop.
		this.fetch.request(`asset_types/${assetTypeId}/fields`).then((data) => {
			let ancestorAssetTypeId =  null;
			let data_fields = null;

			data.asset_type_fields.forEach((data) => {
				if(data.field_header == "General" || data.field_header == "Assignment") {
					if (data.fields.name == "end_of_life" && !(data.fields.required == "true")) return;
					this.fields.default.push(...data.fields);
				} else {
					data_fields = data.fields[0];
						//Finding ancestorAssetTypeId for hardware/consumables
          if (data_fields && (!ancestorAssetTypeId || ancestorAssetTypeId > data_fields['asset_type_id'])) {
							ancestorAssetTypeId = data_fields['asset_type_id'];
					}
					this.fields.type_fields.push(...data.fields);
				}
			});

		this.isDepartmentAsDependent = this.checkFordependentFields('department_id', 'user_id');
		this.isGroupAsDependent = this.checkFordependentFields('group_id', 'agent_id');

			this.ancestorAssetId = ancestorAssetTypeId;

			this.modelSchema = this.store.createRecord('add-asset');

			this.buildModelFields(this.fields.type_fields, this.modelSchema.customField, 'custom');
			this.setValidations();
			this.setModelDefaults();
		});
	}

	@action
	setAddNew(bool){
		this.addNew = bool;
	}

	@action
	backToAssetForm() {
		this.showAssetList = false;
	}

	@action
	updateNoOfItems(ev) {
		this.addItems = parseInt(ev.target.value);

		if(this.showAddItemError && (this.addItems <= this.maxAssets)) {
			this.showAddItemError = false;
		}
	}

	@action
	async updateExistingAsset(asset) {
		let quantity = asset.type_fields[`quantity_${this.ancestorAssetId}`] + this.addItems;
		let options = {
			method: 'PATCH',
			body: {
				asset_id: asset.display_id,
				asset: {
					type_fields: {
						[`quantity_${this.ancestorAssetId}`]: quantity
					}
				}
			}
		};

		this.showAddItemError = (this.addItems > this.maxAssets) ? true : false;

		if(!this.showAddItemError) {
			let data = await this.fetch.request(`purchase_orders/${this.purchaseOrder.id}/update_asset`, options);
			this.args.resetProperties();

			let po = this.store.peekRecord('purchase-order',this.purchaseOrder.id);
			po.allowedActions = data.meta.actions;

			let success_message =  this.intl.t('fs.purchase_orders.details.ati_tab.flash_message.consumable_update')
			this.flashMessages.success(success_message);
		}
	}

	@action
	updateCallback(model, property, value) {
		set(model, property, value);
		// Here the department and group will act as dependent fields.
		if(property == 'department_id' && this.isDepartmentAsDependent) {
			this.dependentId = value.id;
			set(model, 'user_id', null);
		} else if(property == 'group_id' && this.isGroupAsDependent) {
			this.groupId = value.id;
			set(model, "agent_id", null);
		} else if(property.indexOf("customField") > -1 && value) {
			modifyNestedFieldValidation(model, property, value, this.formSchema);
		}
	}

	@(task(function* () {
		let { validations } = yield this.modelSchema.validate();

		this.showAddItemError = (this.addItems > this.maxAssets) ? true : false;

		if(validations.isValid && !this.showAddItemError) {
			if(this.isConsumable) {

				this.handleConsumablesSubmit();
			} else {
				this.showAssetList = true;
			}
		}
	}).drop()) openAssetList;
}
