import Service from '@ember/service';
import moment from 'moment';
import { inject as service } from '@ember/service';
import { setProperties } from '@ember/object';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import { pluralize } from 'ember-inflector';

// For dynamic creation of model
import customFieldBase from 'freshservice/models/fragments/service-request/dynamic/custom-field-base';
import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import CustomFieldSerializer from 'freshservice/serializers/fragments/service-request/dynamic/custom-field-base';

// CONSTANTS
import REQ_FIELDS from 'freshservice/constants/service-requests/field-configs/requester-field-config';
import { LOANER_DATE_FIELDS_CONFIG, LOANER_LOCATION_FIELD_CONFIG} from 'freshservice/constants/service-requests/field-configs/loaner-item-field-config';
import { helpdeskDateFormats, helpdeskTimeFormats } from 'freshservice/constants/date-time';
import { unescapeHtml } from 'freshservice/utils/common';
import { INPUT_TYPE_MAP, RTE_FIELD_TYPE, FIELD_TYPE_MAP, FORMULA_EVALSERV_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import { KEYWORDS, FORMULA_EVALUATION_URL, FORMULA_EXPRESSION_META, FORMULA_EXPRESSION_DETAILS_META } from 'freshservice/constants/service-requests/common';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';

// UTILS
import { addValidations, getUpdatedCustomFields, triggerFormulasForFields } from 'freshservice/utils/sr-form-util';
import { LOCATION_LOOKUP_API, setLocationConfigForAutoComplete } from 'freshservice/constants/common/form-field-configs/default';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import { getAttrObj, isSourceField, setAttachmentFieldProperties, dispatchClearFieldServerError } from 'freshservice/utils/form-field-utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { getFroalaCustomFieldOptions } from 'freshservice/constants/froala-editor/custom-field-editor';


import { ALL_D42_INVENTORY_DATA_SOURCES } from 'freshservice/constants/d42-constants';
import { buildD42Query } from 'freshservice/constants/d42';

const FIELDS_MODEL_NAME = 'custom-field';
const CHILD_ITEM_FRAGMENT_PATH = 'fragments/service-request/child-item';

export default class SRFormService extends Service {
	@service store;
	@service currentAccount;
	@service intl;
	@service fetch;
	@service currentUser;
	@service locations;
	@service moment;
	@service flashMessages;

	@tracked slotsResponse;
	@tracked areLoanerFieldsInValid = true;
	@tracked isChildAttaching = {};
	@tracked renderedMode;
	@tracked hasCustomAttachmentFieldUpdatedInSr = false;

	/*
        This param {skipLocationLookupLinkFromConfig} has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden service class inside the msp folder.
    */
	skipLocationLookupLinkFromConfig = false;
	locationChoices = [];
	locationsLoaded = false;
	isTwentyFourHrFormat = (this.currentUser.timeFormat === '24h');

	setAvailableSlots(resp) {
		this.slotsResponse = resp;
	}

	setRenderedMode(isSideModal = false) {
		this.renderedMode = isSideModal ? 'side-modal' : 'full-page';
	}

	get isChildItemAttachmentEnabled() {
		return this.currentAccount.hasTempFeature('itsm_sr_item_attachment');
	}

	setLoanerFieldsValidationStat(bool) {
		this.areLoanerFieldsInValid = bool;
	}

	setHasCustomAttachmentFieldUpdatedInSr(status) {
		this.hasCustomAttachmentFieldUpdatedInSr = status;
	}

	@(task(function*(serviceRequest, item) {
		if(serviceRequest.fromDate && serviceRequest.toDate) { //mandatory fields
			let { validations } = yield serviceRequest.validate();

			if(!(validations.errors.find(er => er.attribute === 'toDate') || validations.errors.find(er => er.attribute === 'fromDate'))) { // validating the mandatory fields before api call
				this.setLoanerFieldsValidationStat(false);

				let slotCheckParams = {
					from_date: serviceRequest.fromDate,
					to_date: serviceRequest.toDate
				}

				if(serviceRequest.locationId && (serviceRequest.locationId !== -1)) {//optional field
					slotCheckParams['location_id'] = serviceRequest.locationId.id
				}

				let response = yield item.checkSlotAvailability(slotCheckParams);
				if(response.availability && response.temp_asset_id) {
					serviceRequest.availAsset = response.temp_asset_id;
				} else {
					serviceRequest.availAsset = null;//resetting previously availed asset
				}
				this.setAvailableSlots(response);

			} else {
				this.setLoanerFieldsValidationStat(true);
				serviceRequest.availAsset = null;
			}
		}

	}).restartable()) fetchSlotAvailability

	createChildItemRecord(id, formId) {
		var childItemModel = this.store.peekAll('fragments/service-request/child-item').findBy('service_item_id', id);
		if (childItemModel) { return childItemModel }
		return this.store.createFragment(CHILD_ITEM_FRAGMENT_PATH, {
			formId: formId,
			service_item_id: id,
			customField: {
				'$service_item_id': id,
				'copiedFields': []
			}
		});
	}

	// Note: Similar to function from `util/define-custom-model.js`
	/**
	 * @description
	 * Creates a dynamic model - which will be the polymorphoic extention of `models/fragments/service-request/dynamic/custom-field-base`
	 * The model will be created with the item's id as the name
	 * New model for every item is to differentiate custom fields configuration for different items
	 * 	- in case of rendering bundle item (multiple items' forms displayed at the same time) or the user navigates to the other item without full page reload
	 * Application serializer is extended to the created model to catch only the dirty attributes unlike Fragment's serializer which will serialize all the values
	 */
	defineCustomFieldsModel({ item, formId, isChildItem = false, forEdit, data = {} }) {
		let fields = this.store.peekAll(FIELDS_MODEL_NAME, {}).filterBy('formId', formId);
		let fragmentModel;

		return new Promise((resolve) => {
			let normalizedHasMany = {};
			let modelStruct;
			if (!this.store._hasModelFor(`${item.id}`)) {
				modelStruct = customFieldBase.extend(getAttrObj(fields));
				getOwner(this.store).register(`model:${item.id}`, modelStruct);
				getOwner(this.store).register(`serializer:${item.id}`, CustomFieldSerializer.extend());
			} else {
				modelStruct = this.store.modelFor(item.id);
			}
			if(isChildItem) {
				return resolve(this.createChildItemRecord(item.id, formId));
			}
			
			if(forEdit) {
				// normalizing the payload for hasMany relationship, for showing the already uploaded attachments in the attachment fields of edit service request form
				modelStruct.relationshipsByName.forEach((relationship, key) => {
					if (relationship.kind === 'hasMany') {
						const modelType = pluralize(relationship.type);
						const values = data[key];
						delete data[key];
						if(values && values.length) {
							this.store.pushPayload({ [modelType]: values });
							const valueIds = values.map(value => value.id);
							const valueModels = this.store.peekAll(relationship.type).filter(({ id }) => valueIds.includes(parseInt(id)));
							normalizedHasMany[key] = valueModels;
						}
					}
				});
				let normalized = this.store.normalize(`${item.id}`, data).data.attributes;
				normalized = {...normalizedHasMany, ...normalized};
				/*
					The null value is considered as a changed Attribute by fragment model and including that while serializing.
					To avoid that, we are setting the null values as undefined for frament data to undestand that those attributes should not be considered as changed attributes
					changed attributes can be verified using `model.changedAttributes()`
				*/
				/* eslint-disable no-unused-vars */
				for(let key in normalized) {
					if(normalized[key] === null || normalized[key] === false) {
						normalized[key] = undefined;
					}
				}
				fragmentModel = this.store.createFragment(`${item.id}`, normalized);
			}
			else {
				fragmentModel = this.store.createFragment(`${item.id}`, data)
			}

			return resolve(fragmentModel);
		});
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	createLookUpFieldLink(field, formId, serviceRequest = {}) {
		let linkQuery = {
			field_name: field.formservFieldName,
			module: 'service_catalog',
			item_id: formId,
			...(serviceRequest.id && { requested_item_id: serviceRequest.id })
		}
		return Object.entries(linkQuery)
			.map(([key, value]) => key + '=' + encodeURIComponent(value))
			.join('&');
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	setAutoCompleteConfigForLookupField(field, link /*, serviceRequest = {}*/) {
		// For Location Lookup Field Field
		if(field.isLocationField) {
			field.locationLookupApiLink = `${this.fetch.host}${LOCATION_LOOKUP_API}`;
			setLocationConfigForAutoComplete(field, field, true, this.skipLocationLookupLinkFromConfig);
		}
		else {
			field.set('link', link);
			field.set('optionTargetPath', 'results');
			field.set('customLookup', true); // used for BR

			field.isAssetLookup && field.set('fieldOptions.optionsComponent', 'ui-components/dropdown/asset');
		}
	}

	async setLookUpProperties(field, formId, serviceRequest = {}) {

		let link = `${field.fieldOptions.link}?${this.createLookUpFieldLink(field, formId, serviceRequest)}`;
		this.setAutoCompleteConfigForLookupField(field, link, serviceRequest);

		if(field.fieldOptions.data_source?.includes('bo_')) { // custom object lookup
			let fieldOptions = field.fieldOptions;
			fieldOptions.hasDefaultChoices = true;
			field.set('fieldOptions', fieldOptions);
			field.set('baseURL', link);

			// apply lazy loading for custom lookup fields
			if(this.currentAccount.hasTempFeature('ticket_custom_lookup')) {
				fieldOptions.optionsComponent = "ui-components/dropdown/options-component/lazy-load";
				fieldOptions.lazyLoadOptions = true;
			}
		}

		if(ALL_D42_INVENTORY_DATA_SOURCES.includes(field.fieldOptions.data_source)) {
			let fieldOptions = {
				...field.fieldOptions,
				ignoreSearchUrlPath: true,
				searchUrlParam: 'advanced',
				optionQueryPath: 'advanced',
				modifySearchQuery: (_, url, term) => {
					url = field.fieldOptions.link;
	
					let conditions = JSON.parse(fieldOptions.conditions).agent;
					let d42Query = buildD42Query(term, field.fieldOptions.data_source, conditions);
	
					return {
						url: url,
						term: d42Query
					};
				}
			};
			field.set('fieldOptions', fieldOptions);
		}

		if(field.type === INPUT_TYPE_MAP.multi_lookup) {
			field.set('fieldOptions.multiple', true);
		}
	}

	async setFieldsProperties(item, isParentItem, serviceRequest, childItemModel, updateCustomAttachProgress) {
		let formId = item.formId;
		item.set('updatedCustomFields', getUpdatedCustomFields(item));
		
		if(isParentItem) {
			this.store.pushPayload({ 'custom-fields': item.updatedCustomFields });
		}
		// Setting necessary fieldOptions && filtering child fields from the first level
		let fields = this.store.peekAll('customField').filterBy('formId', formId);

		let getFieldClasses = function(field) {
			let classNames = [];
			field.isNestedTopLevelParent && classNames.push('nested-parent-field') && field.set('isNested', true);
			field.isNestedChild && classNames.push('nested-child') && field.set('isNested', true);
			field.fieldOptions.isSection && classNames.push('section-parent-field');
			field.type === RTE_FIELD_TYPE && classNames.push('custom-rich-text-editor-field');

			return classNames.length && classNames.join(' ');
		}

		const formulaEvalservUrl = FORMULA_EVALUATION_URL.replace('{workspaceId}', this.currentAccount.currentWorkspaceId);

		for(let field of fields) {
			field.setProperties({
				'fieldOptions.allowClear'       : true,
				'fieldOptions.escapeOptionText' : true,
				label											      : (field.inputType !== "static-rich-text-field") ? unescapeHtml(field.label) : field.label,
				placeholder                     : unescapeHtml(field.placeholder)
			});
			field.type === INPUT_TYPE_MAP.static_rich_text && field.set('label', unescapeAndSanitize([field.label, SANITIZE_OPTIONS]));
			if(field.type === INPUT_TYPE_MAP.date) {
				field.set('fieldOptions.dateFormat', helpdeskDateFormats[this.currentAccount.dateFormat]);
				if (!field.fieldOptions.date_only) {
					// DateTime field : setting twentyFourHrFormat based on current user setting
					field.set('fieldOptions.twentyFourHrFormat', helpdeskTimeFormats[this.currentUser.timeFormat]);
				}
				
				// Set evalservType for ALL date fields (needed when used as formula operands)
				// Type 1007 represents both date and date-time, differentiated by date_only flag
				const isDateOnly = field.fieldOptions.date_only === 'true';
				field.evalservType = isDateOnly ? 'date' : 'date_time';
			}
			if(field.type === INPUT_TYPE_MAP.file) {
				let model = isParentItem ? serviceRequest : childItemModel;
				setAttachmentFieldProperties({store: this.store, intl: this.intl, field, model, customFieldPrefix: 'customField.', flashMessages: this.flashMessages, updateCustomAttachProgress: updateCustomAttachProgress});
			}

			// Configure formula fields for fs-form-serv
			if (field.fieldOptions?.formula === 'true') {
				let fieldType = FIELD_TYPE_MAP[field.type];
				let evalservType = field.evalservType; // Already set for date fields above
				
				// For date formula fields, adjust fieldType based on evalservType
				if (field.type === 1007) {
					fieldType = evalservType === 'date' ? 'date' : 'date_time_split';
				}
				
				setProperties(field, {
					editable: false,
					fieldType: fieldType,
					evalservType: evalservType
				});
				
				setProperties(field.fieldOptions, {
					evalservUrl: formulaEvalservUrl,
					expressionMeta: FORMULA_EXPRESSION_META,
					expressionDetailsMeta: FORMULA_EXPRESSION_DETAILS_META,
					evalservTypeMap: FORMULA_EVALSERV_TYPE_MAP
				});
			}
			
			if (field.type === RTE_FIELD_TYPE) {
				const renderedMode =
					this.renderedMode === 'side-modal'
						? (isParentItem ? 'side-modal' : 'accordion-side-modal')
						: 'full-page';
				const froalaOptions = getFroalaCustomFieldOptions(renderedMode).fieldOptions;
				// Create a shallow copy of fieldOptions and events to prevent mutation of shared objects
				// This fixes the issue where multiple froala editors in service requests share the same events object
				field.set('fieldOptions', {
					...field.fieldOptions,
					...froalaOptions,
					events: { ...(froalaOptions.events || {}) }, // Create a copy of events object for each editor
					placeholderText: field.placeholder,
					richText: true
				});
			}

			isSourceField(field) && await this.setLookUpProperties(field, formId, serviceRequest);
		}

		let customFields = fields.map(field => {
			field.setProperties({
				custom          : isParentItem,
				disableCamelize : true,
				hint            : field.type === INPUT_TYPE_MAP.file ? field.fieldOptions.hint : null,
				fieldClasses		: getFieldClasses(field),
				visible         : field.fieldOptions.visible_in_agent_portal !== 'false'
			});
			return field;
		}).filter(field => field.parent === null);

		return [...customFields];
	}


	getLoadedSchema(item) {
		let fieldsSchema = this.store.peekAll('customField')
																	.filterBy('formId', item.formId)
																	.filter(field => field.parent === null);

		let modelSchema = this.store.peekAll('fragments/service-request/child-item')
																	.findBy('service_item_id', item.id);

		return new Promise((resolve) => {
			return resolve({
				fieldsSchema : fieldsSchema,
				model        : modelSchema
			});
		})
	}

	async getChildSchema(item, serviceRequest, updateCustomAttachProgress) {
		// If the fields and model are already created
		let hasRecord = this.store.peekAll(`${item.id}`).length;
		if(hasRecord) {
			return this.getLoadedSchema(item);
		}

		// If the item does not have any fields to render
		if(!item.customFields.length) {
			let childModel = this.store.peekAll('fragments/service-request/child-item').findBy('service_item_id', item.id);
			if(!childModel) {
				childModel = this.store.createFragment('fragments/service-request/child-item', { service_item_id: item.id});
			}
			if(this.isChildItemAttachmentEnabled) {
				addValidations({
					model: childModel,
					fields: [], //since customFields is empty
					isParentItem: false,
					shouldValidateAttachment: item.allowAttachments && item.attachmentMandatory
				});
			}
			return new Promise((resolve) => resolve({model: childModel}));
		}

		//pushing the custom fields to store since defineCustomFieldsModel expecting the custom fields to be already present in the store
		let childCustomFields = this.store.peekAll(FIELDS_MODEL_NAME, {}).filterBy('formId', item.formId);
		if(!childCustomFields.length && item.customFields ) {
			this.store.pushPayload({ 'custom-fields': getUpdatedCustomFields(item) })
		}
		// Should create custom Frgament dynamically (Copy from a different fragment)
		let childItemModel = await this.defineCustomFieldsModel({
			item        : item,
			formId      : item.formId,
			isChildItem : true
		});

		let fieldsSchema = await this.setFieldsProperties(item, false, serviceRequest, childItemModel, updateCustomAttachProgress);

		// Unlike TCPR, we are creating the validations
		// before rendering the form itself to show error messages
		addValidations({
			model: childItemModel.customField,
			fields: fieldsSchema,
			isParentItem: false,
			shouldValidateAttachment: false
		});

		return new Promise((resolve) => {
			return resolve({
				fieldsSchema : fieldsSchema,
				model        : childItemModel
			});
		})
	}

	async getEditItemSchema(item) {
		let fieldsSchema = await this.setFieldsProperties(item, true);
		let defaultFields = [];

		if(item.isLoaner) {
			defaultFields = await this.concatLoanerFields(item, defaultFields);
		}

		fieldsSchema = [...defaultFields, ...fieldsSchema];

		return new Promise((resolve) => {
			return resolve({
				fieldsSchema : fieldsSchema
			});
		})
	}

	/**
	 * Returns the requester fields configuration for service request forms
	 *
	 * @param {ServiceItem} item - The service item
	 * @param {ServiceRequest} serviceRequest - The service request model (optional)
	 * @returns {Promise<Array>} Array of requester field configurations
	 *
	 * Note: This method is async to maintain consistency with the MSP child class override,
	 * which performs asynchronous operations like fetching workspace choices.
	 * Ensures any further changes are updated in the overridden method inside the msp folder.
	 */
	@extendForMSP(EXTENSION_TYPE.PARENT)
	async getRequesterFields(item, serviceRequest) {
		return REQ_FIELDS({
			intl: this.intl,
			canAddNewUser: !this.currentAccount.hasTempFeature('agent_cannot_add_requester'),
			reqForLookup: this.currentAccount.hasTempFeature('api_requested_for_lookup'),
			itemId: item.formId,
			currentAccount: this.currentAccount
		});
	}

	async getParentSchema({item, serviceRequest, isAddItemRequest, shouldRenderClientField, forEdit, availableSchema, editData, updateCustomAttachProgress}) {

		// If the fields and model are already created
		let hasRecord = this.store.peekAll(`${item.id}`).length;
		if(hasRecord) {
			return this.getLoadedSchema(item);
		}

		let fieldsSchema = availableSchema || await this.setFieldsProperties(item, true, serviceRequest, {}, updateCustomAttachProgress);
		let defaultFields = [];

		let customFieldModal = await this.defineCustomFieldsModel({ item, formId: item.formId, forEdit: forEdit, data: editData });
		serviceRequest.set('customField', customFieldModal);

		addValidations({
			model: serviceRequest,
			fields: fieldsSchema,
			isParentItem: true,
			forEdit: forEdit,
			shouldValidateAttachment: item.attachmentMandatory,
			isLoanerItemRequest: item.isLoaner,
			isAddItemRequest: isAddItemRequest,
			shouldValidateWorkspace: shouldRenderClientField
		});

		if(!forEdit && !isAddItemRequest) {
			const requesterFields = await this.getRequesterFields(item, serviceRequest, shouldRenderClientField);
			defaultFields = [...requesterFields];
		}

		if(item.isLoaner) {
			defaultFields = await this.concatLoanerFields(item, defaultFields);
		}

		fieldsSchema = [...defaultFields, ...fieldsSchema];

		return new Promise((resolve) => {
			return resolve({
				fieldsSchema : fieldsSchema,
				model        : serviceRequest
			});
		})
	}

	async getSchema(item, {
		isParentItem = false,
		serviceRequest,
		isAddItemRequest,
		shouldRenderClientField,
		forEdit = false,
		availableSchema,
		editData, updateCustomAttachProgress}) {
		if(isParentItem)
			return this.getParentSchema({item, serviceRequest, isAddItemRequest, shouldRenderClientField, forEdit, availableSchema, editData, updateCustomAttachProgress });
		else
			return this.getChildSchema(item, serviceRequest, updateCustomAttachProgress);
	}

	/*
		Cascading fields value (Copying field values) for the parent to child items
		Returns an array of copied fields for formula evaluation triggering
	*/
	copyParentToChildField(parentModel, property, value, targetChildItemId, parentServiceItem, triggerFormulaEvaluations) {
		if(this._isDefaultField(property))
			return [];

		property = this._getCustomFieldName(property);

		let customFields = this.store.peekAll('custom-field');
		if(!parentServiceItem) {
			parentServiceItem = this.store.peekRecord('service-item', parentModel.itemId);
		}

		let sourceField = customFields.find(field => {
			return (field.name === property
				&& field.formId === parentServiceItem.formId);
		});

		if(!sourceField) {
			return [];
		}

		let targetFields = customFields.filter(field => {
			return (field.label.trim() === sourceField.label.trim()
				&& field.formId !== parentServiceItem.formId
				&& field.type === sourceField.type);
		});

		let selectedChildItemsId = parentModel.childItems?.map(childItem => childItem.service_item_id);

		/* Copying for Mandaory items from Additional Items Search Results
			 where the items will not be added as child item in service item model */
		let childItems = A(parentServiceItem.childItems);
		if (targetChildItemId && !childItems.findBy('id', targetChildItemId)) {
			childItems.addObject(this.store.peekRecord('service-item', targetChildItemId));
		}

		const copiedFields = [];

		childItems?.forEach(item => {
			if(targetChildItemId && targetChildItemId !== item.id) return;
			else if(!targetChildItemId && !selectedChildItemsId.includes(item.id)) return;

			let childItemFormId = item.formId;
			let childItemModel = this.store.peekAll('fragments/service-request/child-item')
															.findBy('service_item_id', item.id);
			let childItemField = targetFields.findBy('formId', childItemFormId);

			if(childItemField && (sourceField.inputType == childItemField.inputType)) {
				if(this.canCopyField(sourceField, childItemField)) {
					// Capture previous value before clear/copy so formula trigger can use it
					const previousValue = childItemModel.get('customField.' + childItemField.name);
					this.clearDynamicChildValues({
						model: childItemModel.customField,
						property: childItemField.name,
						formId: childItemFormId,
						isChildItem: true
					});
					this.copyField(childItemModel, childItemField, value);

					// Track copied field for formula evaluation
					// Use service item id (e.g., 'item_1') not fragment id
					copiedFields.push({
						itemId: item.id,
						fieldName: childItemField.name,
						value: childItemModel.get('customField.' + childItemField.name),
						model: childItemModel.customField,
						previousValue,
						schema: childItemField
					});
				}
			}
		})
		// Clear server errors for all copied fields in child item
		if(copiedFields.length > 0) {
			dispatchClearFieldServerError({ fields: copiedFields, isChildItem:true });
		}
		// Trigger formula evaluations for each copied child field
		if (triggerFormulaEvaluations && copiedFields.length > 0) {
			copiedFields.forEach(({ itemId, fieldName, value, previousValue, schema }) => {
				triggerFormulasForFields(
					[{ fieldName, value, previousValue, schema }],
					triggerFormulaEvaluations,
					itemId,
					true
				);
			});
		}

		return copiedFields;
	}

	canCopyField(sourceField, targetField) {
		// Attachment fields are intentionally excluded from parent->child value propagation.
		if (sourceField?.type === INPUT_TYPE_MAP.file || targetField?.type === INPUT_TYPE_MAP.file) {
			return false;
		}

		if(isSourceField(sourceField) && sourceField.fieldOptions.data_source !== targetField.fieldOptions.data_source)
			return false;

		if(!targetField.editable || targetField.hidden || !targetField.visible)
			return false;

		return true;
	}

	copyAllParentFields(parentModel, childItemId, childCustomfields, triggerFormulaEvaluations) {
		let childCustomFieldNames = [],
			parentServiceItem = this.store.peekRecord('service-item', parentModel.itemId);

		//to get the correct order of child customfield to clear the values properly in copyParentToChildField method during dynamic section value changes
		childCustomfields?.forEach(field => {
			parentServiceItem.customFields?.forEach(parentCustomfield => {
				if(parentCustomfield.label === field.label) {
					childCustomFieldNames.push(parentCustomfield.name)
					parentCustomfield.fields?.forEach(secField => {
						childCustomFieldNames.push(secField.name);
						// Handle level 3 nested fields
						secField.fields?.forEach(thirdLevelField => childCustomFieldNames.push(thirdLevelField.name));
					});
				}
			})
		})

		const allCopiedFields = [];
		childCustomFieldNames.forEach(childCustomField => {
			const copiedFields = this.copyParentToChildField(parentModel, `customField.${KEYWORDS.PREFIX}` + childCustomField, parentModel.customField[KEYWORDS.PREFIX + childCustomField], childItemId, parentServiceItem, triggerFormulaEvaluations);
			if (copiedFields && copiedFields.length > 0) {
				allCopiedFields.push(...copiedFields);
			}
		})
		
		// Trigger formula evaluations for all copied fields in child item
		if (triggerFormulaEvaluations) {
			triggerFormulasForFields(allCopiedFields, triggerFormulaEvaluations, childItemId, true);
		}
		
		return allCopiedFields;
	}

	copyField(childModel, childField, parentValue) {
		if (parentValue === undefined || parentValue === null) {
			childModel.set('customField.' + childField.name, parentValue);
			return;
		}

		let isAutoComplete = parentValue.constructor === Object && parentValue.id !== null;
		let getChoices = () => childField.getChoices.toArray();

		// Single Select Fields
		if (childField.inputType.includes('power-select')) {
			let haveSameChoice = getChoices().map(ch => ch['value'])
														.includes(isAutoComplete ? parentValue.value : parentValue);

			if (parentValue === null || haveSameChoice) {
				childModel.set('customField.' + childField.name, parentValue);
			}
		}

		// Multi select Fields
		else if (childField.inputType.includes('multi-select')) {
			let arrStrValues = parentValue, isAutoComplete = parentValue.length && parentValue[0].constructor === Object;
			let choiceValKey = childField.optionLabelPath;

			if(isAutoComplete) {
				arrStrValues = parentValue.map(val => val[childField.optionLabelPath]);
			}

			let choices = getChoices().filter(ch => arrStrValues.includes(ch[choiceValKey]));

			if(!isAutoComplete) {
				choices = choices.map(ch => ch[choiceValKey]);
			}
			choices.length && childModel.set('customField.' + childField.name, choices);
		}

		// All other fields
		else {
			childModel.set('customField.' + childField.name, parentValue);
		}

		childModel.copiedFields.push('customField.' + childField.name);
	}

	/*
	* To append/not-append location field and fill up its dropdown configs
	*
	* If item doesnt have a ci_type_id -  We show all the locations in location field
	* If item has a ci_type
	*			1. item's API returns locations array - show the options [array of all the locations where the ci_type's asset is available]
	*			2. If item's API locations is nil/empty - then we won’t show locations field
	*/
	async concatLoanerFields(item, defaultFields) {
		let locations = [];
		let noLocationInAssets = false;
		if(item.ciTypeId) {
			if(item.locations?.length){
				locations = this.formatLocationsForDD(item.locations, 'name');
			} else {
				noLocationInAssets = true;
			}
		}

		let loanerFields = LOANER_DATE_FIELDS_CONFIG(this.currentAccount.accountDateFormat, this.isTwentyFourHrFormat, this.intl, moment);

		if(!noLocationInAssets) {
			let locationField = LOANER_LOCATION_FIELD_CONFIG(locations, this.intl);
			if(locationField.inputType === 'auto-complete') {
				locationField.locationLookupApiLink = `${this.fetch.host}${LOCATION_LOOKUP_API}`;
				setLocationConfigForAutoComplete(locationField, locationField, true, this.skipLocationLookupLinkFromConfig);
			}
			loanerFields = [locationField, ...loanerFields];
		}

		return [...defaultFields, ...loanerFields];
	}

	formatLocationsForDD(locations, nameKey) {
		return locations.map(loc => {
			let rObj = {};
			rObj['id'] = loc.id.toString();
			rObj['name'] = loc[nameKey];
			return rObj;
		});
	}

	updateCOLookupURL(customFields, formId, formServFieldNameHash){
		const coLookupFields = this.store.peekAll('customField').filter(_field => _field.formId === formId && _field.fieldOptions?.data_source?.includes('bo_'));
		if(coLookupFields.length){
			const customFieldModelData = customFields.serialize();
			let fieldsHash = {};
			let agentConditions;
			let conditionFields;
			let fieldsHashArray;

			Object.entries(customFieldModelData)
				.map(([key, value]) => fieldsHash[formServFieldNameHash[key] || formServFieldNameHash[KEYWORDS.PREFIX + key]] = ((value !== null) ? (value?.id || value) : ''));

			coLookupFields.forEach(field => {
				agentConditions = JSON.parse(field.fieldOptions.conditions).agent || [];
				// loading just the fields that are used in the conditions for the custom object lookup field to be passed in the fetch api url
				conditionFields = agentConditions.map((c) => c.value);
				// construct the name-value pair for each field used in the lookup field's condition to pass in API call
				fieldsHashArray =  conditionFields.reduce((arr,fieldName) => {
		            if (fieldName in fieldsHash) arr.push(`field_hash[${fieldName}]=${encodeURIComponent(fieldsHash[fieldName])}`);
		            return arr;
		        },[])
				// to do - use URLSearchParams for generating URL. Did not do now since it needs to be handled in backend and the corresponding frontend in other places such as support v1 and v2
				field.link = field.baseURL + '&' + fieldsHashArray.join('&');
			})
		}
	}

	clearDynamicChildValues({model, property, formId, isChildItem = false, isEdit = false}) {
		let updatedProperties = [];
		if(!isChildItem && this._isDefaultField(property))
			return updatedProperties;

		let propertyName = this._getCustomFieldName(property);
		let allFields = this.store.peekAll('customField');
		let sourceField = allFields.find(field => field.formId === formId && field.name === propertyName);
		let prefix = isChildItem ? '' : 'customField.';

		sourceField?.fields?.forEach(field => {
			if(model.get(prefix + field.name) !== (null || undefined)) {
				let defaultValue = field.type === INPUT_TYPE_MAP.file ? [] : (isEdit && field.isNestedChild) ? null : undefined;
				model.set(prefix + field.name, (isEdit && field.isNestedChild) ? null : defaultValue);
				updatedProperties.push(field.name);
			}
		});

		if(sourceField?.fields?.length && !sourceField.isNestedParent) {
			this.repositionFields({parentField: sourceField, allFields, model, prefix});
		}

		return updatedProperties;
	}

	/* Positioning the child fields as given in the section fields field options
		Edge Case: When configuring a service item, if a section field is cloned using "Shift + Drag" from one section to another,
		the field will not be copied to the new section. Rather, a mapping for the field will be added to the new section's choice.
		This original data of the field will hold the position value from the original section which will be invalid in the copied section,
		rendering in a bizzare order of fields in the Ember Page UI.

		Fix: Each section choice will have section_info inside field options which will hold all the child field's information in the order expected.
		updates the position of each child field by adding the child field's position as a decimal number added with the parent field's position relative to the total number of child fields.
		*/
	repositionFields({ parentField, allFields, model, prefix }) {
		let parentFieldSectionInfo = parentField.get('fieldOptions.section_info');
		if (parentFieldSectionInfo) {
			let sectionInfo = JSON.parse(parentFieldSectionInfo);

			for (let sec of sectionInfo) {
				if (sec.sectionChoices.includes(model.get(prefix + parentField.name))) {
					let count = 1, totalFieldsCount = sec.sectionFields.length;

					// Denominator for generating decimal number assuming the max no of possible child fields won't be more than 1000
					let constDenominator = totalFieldsCount > 10 ? 1000 : 10;

					sec.sectionFields.forEach(fieldId => {
						parentField.fields.findBy('id', fieldId).set('position', parentField.position + (count / constDenominator));
					});
					break;
				}
			}
		}
	}

	_isDefaultField(property) {
		return property.indexOf('customField') !== 0;
	}

	_getCustomFieldName(property) {
		return property.replace('customField.', '');
	}
}
