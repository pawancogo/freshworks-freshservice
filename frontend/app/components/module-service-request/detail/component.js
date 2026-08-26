import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set, get, action } from '@ember/object';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { run } from '@ember/runloop';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';

// SR Utils
import AttachmentActions from 'freshservice/Class/AttachmentActions';
import { hasInlineFieldValidationErrorsApplied, handleSIFieldValidationsError } from 'freshservice/utils/expression-validation-util';
import { addValidations, sanitizeValue, replaceKeywordsInBR, setFormservFieldNameHash, getFlatFields, getFieldNameFromProperty, triggerFormulasForFields, getFieldNameFromModel, getPlaceholderFieldName } from 'freshservice/utils/sr-form-util';
import { focusOnErrorField, parseFieldsRecursive, getFieldNameToHintComponentMap, dispatchFormulaTrigger, dispatchClearFieldServerError, setupFieldSchemaMap } from 'freshservice/utils/form-field-utils/common';
import { deepCloneNestedObject, resolvePlaceholders } from 'freshservice/utils/common';

// Constants
import {
	ITEM_TYPE_MAPPING_KEY_BY_VALUE,
	TRIGGER_FIELDS_FOR_SLOT,
	MIN_RECORDS_FOR_FULLPAGE_LOAD,
	REQ_LOOKUP_URL, REQ_ID_ATTRS,
	USER_FIELDS_INFO_URL,
	KEYWORDS
} from 'freshservice/constants/service-requests/common';
import { EMAIL_REGEX } from 'freshservice/constants/app-constants';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';

// Business Rules
import {
	BUSINESS_RULES_URL,
	BUSINESS_RULES_USER_URL,
	nonFormSchemaFields
} from 'freshservice/constants/business-rule-executor';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';

// Marketplace Apps
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class ServiceItemDetailComponent extends AttachmentActions {
	@service store;
	@service currentUser;
	@service router;
	@service srForm;
	@service currentAccount;
	@service flashMessages;
	@service marketplaceAdapter;
	@service intl;
	@service fetch;
	@service lowPriorityFetch;
	@service moment;
	@service('locations') locationsService;
	@service('eager-rts-details-nav') eagerRtsDetailsNavService;

	brExecutor;
	brData;
	brPrefix = { formSchema: 'customField.', fieldName: 'cf_' };
	item = this.args.item;
	preview = this.args.preview;
	isAddItemRequest = this.args.isAddItemRequest;
	isAddChildSRRequest	=	this.args.isAddChildSRRequest;
	isAddParentSRRequest = this.args.isAddParentSRRequest;
	isLoanerItem = this.item.itemType == ITEM_TYPE_MAPPING_KEY_BY_VALUE['LOANER'];
	attachments = A([]);
	cloudFiles = A([]);
	customFields = A([]);
	includeMkpForNewSRPage = this.args.includeMkpForNewSRPage;
	formSchemaHash = {}
	formServFieldNameHash = {};
	fieldIdSchemaMap = {};
	@tracked fieldNameToHintComponentMap = {};
	fieldActions = {
		email: {
			createNewOptionCallback: this.createNewRequesterEmail
		},
		requestedFor: {
			createNewOptionCallback: this.createNewReqForEmail
		}
	};

	formOptions = {
		class: 'ember-form',
		formId: 'frm-new-service-request',
		reApplyValidations: true,
		fieldPrefix: KEYWORDS.PREFIX,
		getFieldNameFromProperty,
		getFieldNameFromModel,
		getPlaceholderFieldName
	}

	@tracked serviceRequest;
	@tracked showErrors = false;
	@tracked isBundle = this.item.isBundle;
	@tracked formSchema = { formOptions: this.formOptions };
	@tracked bundleBRStates = {};
	@tracked isBundleBRUpdated = false;
	@tracked brFieldStates = deepCloneNestedObject(nonFormSchemaFields);
	@tracked currentUserDetails;
	@tracked arePrepopulatedValuesCleared = false;
	@tracked isFroalaEditorLoaded = false;
	@tracked customAttachmentsInProgress = {};

	get hasAttachmentErrors() {
		return this.serviceRequest?.validations?.attrs.attachments?.errors.length > 0;
	}

	// Common getter to allow adding more dependencies in the future
	get isDataLoaded() {
		return this.isFroalaEditorLoaded;
	}

	get canFetchSlotAvailability() {
		if(this.currentAccount.isD42Enabled && this.currentAccount.isHamEnabled) {
			return this.item.configs && (this.item.configs.device_type_id || this.item.configs.physicalsubtype_id || this.item.configs.hardware_model_id);
		}
		return this.item.ciTypeId && this.currentAccount.hasFeature('cmdb') && !this.preview;
	}

	get isChildItemAttachmentEnabled() {
		return this.currentAccount.hasTempFeature('itsm_sr_item_attachment');
	}

	get showAttachment() {
		return this.isChildItemAttachmentEnabled ? true : !this.isAddItemRequest;
	}

	@computed('srForm.isChildAttaching')
	get isChildAttaching() {
		return Object.values(this.srForm.isChildAttaching).some(isAttaching => isAttaching === true);
	}

	get isCustomAttachUploading() {
		return Object.values(this.customAttachmentsInProgress).some(isUploading => isUploading === true);
	}

	get shouldDisablePlaceRequest() {
		return this.preview || this.serviceRequest.isSaving || this.isAttaching || !this.serviceRequest.isNew || this.srForm.fetchSlotAvailability.isRunning || this.isChildAttaching || this.isCustomAttachUploading;
	}

	/*
		@submitText arg is currently used in cloud-take-action component and
		can be used if SR form Modal submit button text needs to be changed.
	*/
	get submitBtnText() {
		if(this.args.submitText)
			return this.args.submitText;
		else if(this.isAssociationFlow) {
			return "fs.common.submit";
		}
		return "fs.request_items.catalog_detail.place_request";
	}

	get isActiveFullPage() {
		return !this.isAddItemRequest && !this.preview;
	}

	get isAssociationFlow() {
		return this.isAddItemRequest || this.isAddChildSRRequest || this.isAddParentSRRequest;
	}

	constructor() {
		super(...arguments);

		this.preloadFroalaEditor();
		this.populateSRData();
	}

	preloadFroalaEditor() {
		import('froala-editor').then(() => {
			this.isFroalaEditorLoaded = true;
		});
	}
	
	@extendForMSP(EXTENSION_TYPE.PARENT)
	createSRRecord() {
		if(this.isAddItemRequest) {
			this.serviceRequest = this.store.createRecord('requested-item', {
				itemId: this.item.id
			});
		} else {
			this.serviceRequest = this.store.createRecord('service-request', {
				itemId: this.item.id,
				email: {
					details : `${this.currentUser.userName} <${this.currentUser.userEmail}>`,
					email   : this.currentUser.userEmail
				}
			});
		}
	}

	populateSRData() {
		this.srForm.setRenderedMode(this.isAssociationFlow);
		this.createSRRecord();
		//before there is no attach button in add item, so it was added only in new form
		//now we are introducing in add item also, it is necessary to come outside and show or hide attachment was handled based on flag
		//so need not to separate check here for that
		this.setAttachmentProperties({
			model: this.serviceRequest
		});
		this.prepareFormSchema();
		if(this.includeMkpForNewSRPage) {
			this.marketplaceAdapter.initializeMarketplaceManager({
				page: "newSR"
			});
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.interfaceValue, this, this.dynamicFormSchema);
		}
	}

	/*
	 interfaceFormProperties - Data from the marketplace app is set in mkpAdapter Service.
	 Once it is set, the hash is iterated to find the form field and the relevant operaation (visibility, accessibility) is performed.
	 We are using evented service and it is initialised in constructor
	*/
	dynamicFormSchema() {
		let data = this.marketplaceAdapter.interfaceFormProperties[this.args.page];
		let key;
		for (key in data) {
			let splitKey = key.split('-');
			let field = this.formSchemaHash[splitKey[0]] || this.formSchemaHash[MarketplaceConstants.namingConversion[this.args.page][splitKey[0]]];
			// For hide/show and enable/disable entry, property in MarketplaceConstants.interfaceActions would be 'hidden'/'editable' respectively
			let isVisibilityOrAccessibilityEntry = (splitKey[1] === "hidden" || splitKey[1] === "editable");
			if (field && isVisibilityOrAccessibilityEntry) {
				set(field, splitKey[1], data[key]);
				if (field.isNestedField) {
					let leveltwo = field.fields[0];
					let levelThree = leveltwo.fields[0];
					set(leveltwo, splitKey[1], data[key]);
					set(levelThree, splitKey[1], data[key]);
				}
			}
		}
	}

	/*
	interfaceFormProperties - Data from the marketplace app is set in mkpAdapter Service.
	Once it is set, the hash is iterated to find the form field and the set value opertation is performed.
	We are using evented service and it is initialised in constructor
	*/
	setMarketplaceValue(options) {
		if (this.isValidSRField(options.field)) {
			let lookupHash = this.formSchemaHash;
			let data = this.marketplaceAdapter.interfaceFormProperties[this.args.page];
			let key;
			for (key in data) {
				let splitKey = key.split('-');
				splitKey[0] = MarketplaceConstants.namingConversion.newSR[splitKey[0]] || splitKey[0];
				// For setVale entry, property in MarketplaceConstants.interfaceActions would be 'value'
				let isSetValueEntry = splitKey[1] === "value";
				if (this.isValidSRField(splitKey[0]) && isSetValueEntry) {
					if (splitKey[0] in this.serviceRequest) {
						let value = data[key];
						if (['email', 'requestedFor'].includes(splitKey[0])) {
							value = {
								details: data[key],
								email: data[key]
							}
						}
						this.formFieldUpdate(this.serviceRequest, splitKey[0], value);

					} else if (splitKey[0] in lookupHash) {
						this.formFieldUpdate(this.serviceRequest.customField, splitKey[0], data[key]);
					}
				}
			}
		}
	}

	isValidSRField(field) {
		return (MarketplaceConstants.ALLOWED_MKP_FIELDS["new_SR_form"].includes(field)) || (Object.keys(this.formSchemaHash)?.includes(field));
	}

	getSchemaLookupHash() {
		parseFieldsRecursive(this.formSchema.fields, (_field) => {
			this.formSchemaHash[_field.name] = _field;
		});
	}

	@action
	updateCustomAttachProgress(fieldName, status) {
		this.customAttachmentsInProgress = {
		  ...this.customAttachmentsInProgress,
		  [fieldName]: Boolean(status)
		};
	}

	@action
	async prepareFormSchema() {
		let schema = await this.srForm.getSchema(this.item, {
			isParentItem   		: true,
			serviceRequest		: this.serviceRequest,
			isAddItemRequest	: this.isAddItemRequest,
			shouldRenderClientField: this.shouldRenderClientField, // sets only in MSP account
			updateCustomAttachProgress: this.updateCustomAttachProgress
		});

		// Build fieldIdSchemaMap for formula field dependency lookup
		this.fieldIdSchemaMap = setupFieldSchemaMap(schema.fieldsSchema);
		

		this.formSchema = {
			name: 'sr-form',
			formOptions: {
				...this.formOptions,
				fieldIdSchemaMap: this.fieldIdSchemaMap,  // Pass through formOptions
				// Sources for other_entity_fields in formula expressions
				otherEntitySources: {
					item: this.item  // item.name, item.cost, etc.
					// Add more entities as needed: requester: this.requester
				},
			},
			fields: schema.fieldsSchema
		};
		// Configure custom hint components for fields that have help_text
		this.fieldNameToHintComponentMap = getFieldNameToHintComponentMap(this.formSchema.fields);
		this.formServFieldNameHash = setFormservFieldNameHash(schema.fieldsSchema);
		if (this.item.attachmentMandatory) { // to override the constant inside attachment component
			set(this.brFieldStates.attachment_ids, 'required', true);
		}

		await this.prePopulateConfiguredFields();

		if (this.currentAccount.hasFeature('business_rules') && !this.preview) {
			this.initBusinessRules(); // apply onload
		}
		if (this.args.setDefaultDataForCustomField) { // [{key: 'sr_field_name', value: ''}] data can be passed as arg to prefill data on form render
			this.args.setDefaultDataForCustomField.forEach(customData => {
				this.serviceRequest.customField[customData.key] = customData.value;
			});
		}
		if (this.includeMkpForNewSRPage) {
			this.getSchemaLookupHash();
		}

		// Eager-prepare RTS connection for ticket details for forward navigation (NEW TICKET (full page mode) --> TICKET DETAILS )
		this.isActiveFullPage && this.eagerRtsDetailsNavService.initialize('ticket');
	}

	async prePopulateConfiguredFields() {
		const userFieldsInfoUrl = this.intl.formatMessage(USER_FIELDS_INFO_URL, { userId: this.currentUser.userId });
		let userFieldsData = await this.fetch.request(userFieldsInfoUrl)
			.catch(error => {
				console.error('Error fetching user fields:', error);
			});

		if (userFieldsData) {
			this.currentUserDetails = {
				...userFieldsData.user,
				...userFieldsData.user?.custom_fields,
			};
			this.populateFieldsWithPlaceholders(this.formSchema.fields, this.serviceRequest.customField, this.formOptions.formId);
		}
	}
	
	@action
	populateFieldsWithPlaceholders(fields, modelSchema, formId, isChildItem = false) {
		const prepopulatedFields = [];
		fields.forEach(field => {
			if (field.fieldOptions.prepopulation_value) {
				const placeholderVal = resolvePlaceholders('requester', field.fieldOptions.prepopulation_value, this.currentUserDetails);
				if (placeholderVal) {
					modelSchema[field.name] = placeholderVal;
					prepopulatedFields.push({ fieldName: field.name, value: placeholderVal });
				}
			}
		});

		// Trigger formula evaluations for prepopulated fields (without triggering onChange handlers)
		if (prepopulatedFields.length > 0) {
			this.triggerFormulaEvaluations(prepopulatedFields, formId, isChildItem);
		}
	}

	/**
	 * Triggers formula field evaluations for a list of fields.
	 * Used for prepopulated fields, cleared fields, or after copyParentToChildField.
	 * Pass fieldComponent and previousValue when available (e.g. section prepopulation) so nested formulas run.
	 * Pass schema when fieldComponent is not available (e.g. copy path) so nested formulas can run using the field schema.
	 *
	 * @param {Array} fields - Array of { fieldName, value, [fieldComponent], [previousValue], [schema] }
	 * @param {String} formId - Form identifier for event namespacing
	 * @param {Boolean} isChildItem - Whether this is for a child item (affects property name format)
	 */
	@action
	triggerFormulaEvaluations(fields, formId, isChildItem = false) {
		fields.forEach(({ fieldName, value, previousValue, schema }) => {
			const propertyName = isChildItem ? fieldName : `customField.${fieldName}`;
			dispatchFormulaTrigger(formId, this.serviceRequest, propertyName, value, schema, previousValue);
		});
	}

	@action
	clearPrePopulatedValues(fields, modelSchema) {
		const clearedFields = [];
		
		const clearPrepopulatedValue = (field) => {
			if (field.fieldOptions.prepopulation_value) {
				modelSchema[field.name] = undefined;
				clearedFields.push({ fieldName: field.name, value: undefined });
			}
		};

		fields.forEach(field => {
			clearPrepopulatedValue(field);

			//clear section fields pre-populated values
			if (field?.fields?.length) {
				field.fields.forEach(subField => {
					clearPrepopulatedValue(subField);
				});
			}
		});
		
		return clearedFields;
	}

	@action
	clearAllChildItemsPrePopulatedValues() {
		if (!this.isBundle) return;

		const allChildItemFragments = this.store.peekAll('fragments/service-request/child-item');
		const allServiceItems = this.store.peekAll('service-item');
		const allCustomFields = this.store.peekAll('customField');

		allChildItemFragments.forEach(childItemFragment => {
			if (childItemFragment.customField) {
				const childServiceItem = allServiceItems.findBy('id', childItemFragment.service_item_id);

				if (childServiceItem) {
					const childFields = allCustomFields.filterBy('formId', childServiceItem.formId);
					const clearedFields = this.clearPrePopulatedValues(childFields, childItemFragment.customField);
					const childItemId = childServiceItem.id;
					const childFormId = `sr-form-${childItemId}`;

					// Clear server errors for the cleared pre-populated field in child item form
					dispatchClearFieldServerError({ fields: clearedFields, formId: childFormId, object: childItemFragment.customField, isChildItem: true });
					// Trigger formula evaluations for cleared fields in child items
					triggerFormulasForFields(clearedFields, this.triggerFormulaEvaluations.bind(this), childItemId, true);
				}
			}
		});
	}

	@action
	validateSR() {
		let isValid = true;
		if (this.isBundle) {
			this.serviceRequest.childItems.forEach(childItem => {
				if (childItem.customField !== null) {
					if (this.brExecutor) {
						addValidations({
							model: childItem.customField,
							fields: childItem.brExecutor.formFields,
							isParentItem: false
						});
					}
					childItem.customField.validate();
					isValid = isValid && childItem.customField.validations.isValid;
				}
				//before validation for mandatory fields for custom fields only handled
				//now we have to handle validation for mandatory attachment also
				if(this.isChildItemAttachmentEnabled) {
					addValidations({
						model: childItem,
						fields: [],
						shouldValidateAttachment: this.bundleBRStates[childItem.formId]?.attachment_ids?.required,
						isParentItem: false
					});
					childItem.validate();
					isValid = isValid && childItem.validations.isValid;
					if(this.bundleBRStates[childItem.formId]) {
						set(this.bundleBRStates[childItem.formId].attachment_ids, 'inValid', childItem?.validations?.attrs.attachments?.errors.length > 0);
					}
				}
			})
		}

		let brAttachmentState = this.brFieldStates.attachment_ids;
		addValidations({
			model: this.serviceRequest,
			fields: this.formSchema.fields,
			isParentItem: true,
			shouldValidateAttachment: this.showAttachment && !brAttachmentState.notAllowed && brAttachmentState.required,
			isLoanerItemRequest: this.isLoanerItem,
			isAddItemRequest: this.isAddItemRequest,
			currentAccount: this.currentAccount,
			shouldValidateWorkspace: this.shouldRenderClientField // sets only in MSP account
		});

		this.serviceRequest.validate();
		const areNonModelSchemaFieldsValid = (!this.brExecutor || this.brExecutor.areNonModelSchemaFieldsValid(this.serviceRequest));

		if (isValid && this.serviceRequest.validations.isValid && areNonModelSchemaFieldsValid) {
			if (this.brExecutor?.executeValidationRules(this.serviceRequest)) { // has BR Exceptions
				this.serviceRequest.hasErrors = true;
				return false;
			}

			// set BR field states
			this.brExecutor?.setFieldStates(this.serviceRequest, this.item.formId, this.item.childItems);

			this.serviceRequest.cloudAttachments?.length && this.serviceRequest.set('cloudAttachments', this.serviceRequest?.cloudAttachments.map(file => file.serialize()));
			this._toggleErrors(false);
			this.placeRequest.perform();
		} else {
			this._toggleErrors(true);
		}
	}

	_toggleErrors(hasErrors) {
		this.serviceRequest.hasErrors = hasErrors;
		this.showErrors = hasErrors;
		set(this.brFieldStates.attachment_ids, 'inValid', this.hasAttachmentErrors);
		hasErrors ? run.later(() => focusOnErrorField()) : this.flashMessages.clearMessages();
	}

	@(task(function* () {
		let adapterOptions = {};
		if(this.isAssociationFlow) {
			adapterOptions = {
				ticket_id: this.args.srId,
				isAddChildSRRequest: this.isAddChildSRRequest,
				isAddParentSRRequest: this.isAddParentSRRequest
			}
		}
		this.args.onBeforeSaveCallback?.();
		yield this.serviceRequest.save({adapterOptions: adapterOptions}).then((res) => {
			this.args.onModelSaveCallback?.(res);
		}).catch((errClass) => {
			this.handleErrorsFromPlaceRequest(errClass);
			this.args.onErrorCallback?.();
		});
	}).drop()) placeRequest;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	handleErrorsFromPlaceRequest(errClass) {
		const errorDetail = errClass.errors[0]?.detail;
		const isFieldValidationErrorsApplied = hasInlineFieldValidationErrorsApplied(errClass, (inlineErrors) => {
			handleSIFieldValidationsError({ 
			    inlineFieldErrors: inlineErrors, 
			    model: this.serviceRequest
			})
			if(this.isBundle) {
				this.showErrors = true; // to show the error message container in template for bundle level errors
			}
		});		

		if(isFieldValidationErrorsApplied) {
			return; // stop further error handling if inline field validation errors are handled
		}

		if (errorDetail?.field === 'child_items') {
			run.next(() => {
				document.getElementById('btn-child-items-more').focus();
				document.getElementById('btn-child-items-more').scrollIntoView();
			});
			this.flashMessages.warning(this.intl.t('fs.request_items.validation.child_items'), { timeout: 10000 });
		}
		else if (errClass.errors?.find(er => er.detail.field === 'avail_asset')) {
			this.flashMessages.danger(this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slot_for_requested_time`, { 'service_item': this.item.name }));
		}
		else if (errorDetail?.field === 'business_rules') { // to display BR system errors
			this.flashMessages.danger(errorDetail.message, { timeout: 10000 });
		}
		else if(errorDetail.field) {
			this.flashMessages.danger(`${errorDetail.field} : ${errorDetail.message}`);
		}
		else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/*
		Requester For Lookup feature:
			- Scenario 1 | API Config:
				If, API Config is there, the Req For will be searched from the external API via FS Proxy
				Once the results are collected, the results will be displayed as normal
				Once the option is selected from the displayed results, an API call will be made `api/_/ext_lookup_search/index?include_agents=true`
				with query constructed from the result came.
				If any requester info is received from the ext_lookup_search API, we will replace the requester for with the first result that came back
				If no result was available from the ext_lookup_search API, the requester for field will be cleared

			- Scenario 2 | Conditions on Requester For user search
				The lookup conditions is handled in the backend
	*/
	async handleRequestForLookup(model, value) {
		let property = 'requestedFor';
		if (!this.currentAccount.hasTempFeature('api_requested_for_lookup')) {
			this.fetchUserDataForBR.perform(value?.email || value?.details || value, property);
			return;
		}

		let reqForValue;	// Set to null by default, in any failure case or negative cases

		if(value !== undefined) {
			// fsAttrMap of legacy equivalent. Will have the mapping information
			if (this.item.requestedForMapAttr) {
				let query = this.item.requestedForMapAttr.id + ':';
				query += REQ_ID_ATTRS.includes(value.field_type) ?
					value.ext_map_attr : `'${value.ext_map_attr}'`;

				let resp = await this.fetch.request(REQ_LOOKUP_URL + query, {})
				if (resp.requesters) {
					let req = resp.requesters[0];		// Adding the first request
					if (req !== undefined) {
						// Mimicking the default response
						reqForValue = {
							details: `${req.name} <${req.primary_email}>`,
							email: req.primary_email,
							id: req.id
						}
					}
				}
			}
			else if (value.email && !value.details) {
				// Mimicing the default response
				reqForValue = { ...value, details: value.value };
			}
		}

		set(model, property, reqForValue);
		this.fetchUserDataForBR.perform(reqForValue?.email || reqForValue?.details || reqForValue, property);
	}

	createNewRequester(propertyName, callback) {
		let email = this.serviceRequest.get(propertyName);
		if (typeof email === 'string') {
			callback({
				details: email
			})
		}
	}

	@action
	createNewRequesterEmail(callback) {
		this.createNewRequester('email', callback);
	}

	@action
	createNewReqForEmail(callback) {
		this.createNewRequester('requestedFor', callback);
	}


	@action
	formFieldUpdate(model, property, value) {
		const fieldName = getFieldNameFromProperty(property);
		const fieldConfig = this.fieldIdSchemaMap[fieldName];
		// For attachment fields, model is already updated by common.js
		if (fieldConfig?.type === INPUT_TYPE_MAP['file']) {
			this.executeBusinessRules(property);
			return;
		}
		
		if (get(model, property) !== value) {

			value = sanitizeValue(value);

			set(model, property, value);

			if (property === 'fromDate') {
				// Set toDate's min value as same as fromDate's selected value
				set(this.formSchema.fields.findBy('name', 'slotAvailability').fields[1], 'fieldOptions.minDate', this.moment.moment(value).hour(0).minute(0));
			}
			if(TRIGGER_FIELDS_FOR_SLOT.includes(property) && this.canFetchSlotAvailability) {
				this.srForm.fetchSlotAvailability.perform(this.serviceRequest, this.item);
			}

			this.srForm.updateCOLookupURL(model.customField, this.item.formId, this.formServFieldNameHash);
			let updatedChildFieldValues = this.srForm.clearDynamicChildValues({
				model,
				property,
				formId: this.item.formId
			});
			
			// Copy parent field value to child items and trigger formula evaluations
			this.srForm.copyParentToChildField(model, property, value, undefined, undefined, this.triggerFormulaEvaluations.bind(this));

			if (property === 'requestedFor') {
				this.handleRequestForLookup(model, value);
				return;
			}

			if (property === 'email') {
				if (!this.arePrepopulatedValuesCleared) {
					const clearedFields = this.clearPrePopulatedValues(this.formSchema.fields, this.serviceRequest.customField);
					this.clearAllChildItemsPrePopulatedValues();
					this.arePrepopulatedValuesCleared = true;
					
					// Trigger formula evaluations for cleared fields in main form
					if (clearedFields.length > 0) {
						dispatchClearFieldServerError({fields: clearedFields, formId: this.formOptions.formId, object: this.serviceRequest});
						this.triggerFormulaEvaluations(clearedFields, this.formOptions.formId);
					}
					
					this.executeBusinessRules(); // to re-apply BRs after clearing pre-populated values
				}
				this.fetchUserDataForBR.perform(value?.email || value?.details || value, property);
			} else
				this.executeBusinessRules(property);
			updatedChildFieldValues.forEach(updatedProp => this.executeBusinessRules(updatedProp));
		}
	}

	/**
	 * This action is triggered when a field value changes in the service request form.
	 * When the pre-population feature is enabled, it will automatically populate section fields
	 * based on the selected value.
	 */
	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	onFieldChange(model, property, value, object) {
		if (!this.arePrepopulatedValuesCleared) {
			this.handleSectionFieldPrepopulation(value, object, this.serviceRequest.customField, this.executeBusinessRules.bind(this), this.formOptions.formId);
		}
	}

	@action
	handleSectionFieldPrepopulation(value, object, model, brCallback, formId, isChildItem = false) {
		if (value && object.schema) {
			if (!this.isAddItemRequest && this.serviceRequest?.email?.email !== this.currentUser.userEmail) return;

			const selectedChoice = object.schema.getChoices?.findBy?.('value', value);
			if (selectedChoice) {
				const fieldsToRender = selectedChoice.dependentIds?.field?.toArray?.() || selectedChoice.dependentIds?.field;
				const prepopulatedSectionFields = [];

				object.schema.fields?.toArray()?.forEach(subField => {
					if (subField.fieldOptions.prepopulation_value && fieldsToRender?.includes?.(subField.id)) {
						const placeholderVal = resolvePlaceholders('requester', subField.fieldOptions.prepopulation_value, this.currentUserDetails);
						if (placeholderVal) {
							model[subField.name] = placeholderVal;
							prepopulatedSectionFields.push({ fieldName: subField.name, value: placeholderVal });
						}
					}
				});

				brCallback?.(); // to re-apply BRs after clearing pre-populated values
				
				// Trigger formula evaluations for prepopulated section fields (without triggering onChange handlers)
				if (prepopulatedSectionFields.length > 0) {
					this.triggerFormulaEvaluations(prepopulatedSectionFields, formId, isChildItem);
				}
			}
		}
	}
	

	@action
	updateAttachments() {
		super.updateAttachments.apply(this, [...arguments]);
		set(this.brFieldStates.attachment_ids, 'inValid', this.hasAttachmentErrors);
	}

	// This is used to hide the Additional Item section
	// when the user does not have access to any of the child items
	@action
	updateBundleStatus(itemsCount) {
		this.isBundle = Boolean(itemsCount);

		// when we are getting the child items and business rules data, in that case business rules was
		// already executed. So we can process the business rules once again to reflect the new items.
		if (itemsCount > 0 && this.brData) {
			this.processBusinessRules();
		}
	}

	willDestroy() {
		let modelNames = [this.item.id.toString(), 'fragments/service-request/child-item'];
		if(this.serviceRequest.childItems) {
			modelNames = modelNames.concat(this.serviceRequest.childItems.map(item => item.service_item_id?.toString()));
		}

		/**
		 * If the number of records is more than the threshold limit, the process of unloading the records from the ember-data is
		 * taking too long blocking the JS thread and render thread killing the browser instance eventually
		 * So, reloading the page instead and letting the browser take care of destroying the data
		 *
		 * Reload will be / should be handled by the parent component
		 * The detail component will unload the choice and customfields record only when the maximum records is within the threshhold to avoid performance issues
		 */
		if (!((this.store.peekAll('choice').length + this.store.peekAll('custom-field').length) > MIN_RECORDS_FOR_FULLPAGE_LOAD)) {
			modelNames.push('choice');
			modelNames.push('customField');
		}

		modelNames.map(model => this.store.unloadAll(model));
		if(!this.isAddItemRequest) {
			this.store.unloadRecord(this.serviceRequest);
		}

		this.srForm.setAvailableSlots(null);

		if(this.includeMkpForNewSRPage) {
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.interfaceValue, this, this.dynamicFormSchema);
		}

		this.isActiveFullPage && this.eagerRtsDetailsNavService.routeBasedDestroy('ticket');
	}

	// ======= Business Rules Execution Logic =======
	initBusinessRules() {
		const url = BUSINESS_RULES_URL({
			moduleType: 'service_request',
			cfNamePrefix: this.brPrefix.formSchema,
			formType: 'new_form',
			itemId: this.item.formId,
			workspaceId: this.item.workspaceId
		});

		this.fetch.request(url).then((res) => {
			this.brData = res;
			this.processBusinessRules();
		});
	}

	processBusinessRules() {
			const res = this.brData;
			this.generateBundleStatesForBR();

			if (!res.business_rules.length) return;

			const services = {
					currentUserData: res?.user || {},
					flashMessages: this.flashMessages,
					customFieldStore: this.store.peekAll('customField'),
					currentAccount: this.currentAccount,
					currentUser: this.currentUser,
					currentTicket: {
						'email': {},
						'requestedFor': {}
					},
					locationsService: this.locationsService
				},
				moduleConfig = {
					module: 'service_request',
					bundleStates: this.bundleBRStates,
					prefix: this.brPrefix,
					allowAttachments: this.item.allowAttachments,
					onModelPropertyUpdate: this.onBRModelPropertyUpdate
				};

			let main_item_rules = [], child_item_rules = [];

			res.business_rules.forEach(obj => {
				obj = replaceKeywordsInBR(obj);

				if(obj.item_id == this.item.formId)
					main_item_rules.push(obj);
				else
					child_item_rules.push(obj);
			});

			let fields = getFlatFields(this.item.updatedCustomFields);

			const brConfig = {
				business_rules: main_item_rules,
				services: { ...services, moduleFields: fields }
			};

			this.serviceRequest.childItemBR = {
				rules: child_item_rules,
				services: { ...services },
				moduleConfig
			};
			this.serviceRequest.cost = this.item.cost;
			this.serviceRequest.deliveryTime = this.item.deliveryTime;

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
			this.brFieldStates = this.brExecutor.nonFormSchemaFields;
			set(this.brFieldStates.attachment_ids, 'notAllowed', !this.item.allowAttachments);
			set(this.brFieldStates.attachment_ids, 'required', this.item.attachmentMandatory);
			this.bundleBRStates = this.brExecutor.bundleStates;
			this.brExecutor.setFieldActions(this.formSchema, this.fieldActions, 'customField.');
			this.executeBusinessRules();
			this.serviceRequest.brExecutor = this.brExecutor; // used for quantity conditions
	}

	executeBusinessRules(trigger) {
		if (!this.brExecutor) return;
		this.brExecutor.execute(this.formSchema, this.serviceRequest, trigger);
		this.isBundleBRUpdated = this.bundleBRStates && Object.keys(this.bundleBRStates).length;
	}

	/**
	 * Callback when BR clears/modifies a field value programmatically.
	 * Triggers formula re-evaluation for any formulas that depend on the changed field.
	 */
	@action
	onBRModelPropertyUpdate(model, fieldName, oldValue, newValue) {
		const actualFieldName = getFieldNameFromProperty(fieldName);
		dispatchFormulaTrigger(this.formOptions.formId, this.serviceRequest, `customField.${actualFieldName}`, newValue);
	}

	generateBundleStatesForBR() {
		if (this.item.childItems.length) {
			this.item.childItems.forEach(childItem => {
				this.bundleBRStates[childItem.formId] = deepCloneNestedObject(nonFormSchemaFields['bundle_item']);
				this.bundleBRStates[childItem.formId].required = childItem.mandatory;
				this.bundleBRStates[childItem.formId].notAllowed = !childItem.mandatory;
				if(this.isChildItemAttachmentEnabled) {
					this.bundleBRStates[childItem.formId].attachment_ids = {
						required: childItem.attachmentMandatory,
						hidden: !childItem.allowAttachments
					}
					this.bundleBRStates = { ...this.bundleBRStates}
				}
			});
		}
	}

	initializeSensitiveBrConditions(evaluateOnMap) {
		if (typeof this.sensitiveBrConditions === 'undefined') {
			this.sensitiveBrConditions = { requester: new Set(), requested_for: new Set() };
			this.brData.business_rules.forEach(rule => {
				const conditions = rule.condition_data.all || rule.condition_data.any || [];
				Object.values(evaluateOnMap).forEach(evaluateOn => {
					if (conditions.some(condition => condition.evaluate_on === evaluateOn)) {
						this.sensitiveBrConditions[evaluateOn].add(rule.id);
					}
				});
			});
		}
	}

	@(task(function* (userEmail, fieldName) { // to handle requester, requestedFor conditions in BR
		if (this.preview || !this.brExecutor) return;

		const evaluateOnMap = { email: 'requester', requestedFor: 'requested_for' };
		const evaluateOn = evaluateOnMap[fieldName];
		let brFieldState = this.brExecutor.sensitiveBrConditionsState[evaluateOn];

		if (!userEmail || !EMAIL_REGEX.test(userEmail)) {
			brFieldState['current'] = null;
			this.executeBusinessRules(fieldName);
			return;
		}

		this.initializeSensitiveBrConditions(evaluateOnMap);

		if (!this.sensitiveBrConditions[evaluateOn].size) return;

		if (!brFieldState[userEmail]) {
			const params = {
				user_email: userEmail,
				br_ids: [...this.sensitiveBrConditions[evaluateOn]].join(','),
				evaluate_on: evaluateOn
			};
			const brUserData = yield this.fetch.request(BUSINESS_RULES_USER_URL, { method: 'POST', body: params }, true)
			.then(response => response.json())
			.catch(error => {
				console.error('Error fetching data:', error);
			});

			if (brUserData) {
				brFieldState[userEmail] = brUserData;
			}
		}
		brFieldState['current'] = userEmail;
		this.executeBusinessRules(fieldName);
	}).restartable()) fetchUserDataForBR;
}

