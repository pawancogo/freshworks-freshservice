import Component from '@glimmer/component';
import { task, all } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { set, get, action, computed } from '@ember/object';
import { addValidations, replaceKeywordsInBR, setFormservFieldNameHash , getFieldNameFromProperty, getFieldNameFromModel, getPlaceholderFieldName } from 'freshservice/utils/sr-form-util';
import { getFieldNameToHintComponentMap, setupFieldSchemaMap } from 'freshservice/utils/form-field-utils/common';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import { BUSINESS_RULES_URL, nonFormSchemaFields } from 'freshservice/constants/business-rule-executor';
import { MIN_RECORDS_FOR_FULLPAGE_LOAD, KEYWORDS } from 'freshservice/constants/service-requests/common';
import { run } from '@ember/runloop';
import { A } from '@ember/array';
import { handleSIFieldValidationsError, hasInlineFieldValidationErrorsApplied } from 'freshservice/utils/expression-validation-util';

export default class RequestedItemEditComponent extends Component {
	@service store;
	@service srForm;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service lowPriorityFetch;
	@service flashMessages;
	@service intl;
	@service moment;
	@service('locations') locationsService;
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);
	@tracked cloudAttachments = A([]);
	@tracked latestAttachments = A([]);

	@tracked formSchema;
	@tracked item = null;
	@tracked isFormSchemaUILoaded = false;
	@tracked brFieldStates = deepCloneNestedObject(nonFormSchemaFields);
	@tracked customAttachmentsInProgress = {};

	brExecutor;

	fieldActions = {};
	formServFieldNameHash = {};
	fieldNameToHintComponentMap = {};

	// Map for formula field to look up dependencies by field name
	fieldIdSchemaMap = {};

	reqItem     = this.args.reqItem;
	reqItemData = null;

	get noFieldsAvailable() {
		let fieldCounts = this.formSchema && this.formSchema.fields.length;
		let allowAttachments = this.item?.allowAttachments;
		let hasFields = this.isChildItemAttachmentEnabled ? (fieldCounts || allowAttachments) : fieldCounts;
		return (!hasFields) && this.item && !this.item.isLoaner && !this.item.allowQuantity;
	}

	get showAttachments() {
		return this.isChildItemAttachmentEnabled && !this.isAttachmentHiddenViaBR;
	}

	get isChildItemAttachmentEnabled() {
		return this.currentAccount.hasTempFeature('itsm_sr_item_attachment');
	}

	//eslint-disable-next-line
	@computed('brFieldStates.attachment_ids.hidden', 'args.serviceRequest.brFieldStates.attachment_ids.hidden')
	get isAttachmentHiddenViaBR() {
		return this.args.serviceRequest.bROnShowORHideAttachment ? this.args.serviceRequest.brFieldStates.attachment_ids.hidden : this.brFieldStates.attachment_ids.hidden;
	}

	get isCustomAttachUploading() {
		return Object.values(this.customAttachmentsInProgress).some(isUploading => isUploading === true);
	}
	
	get disableUpdate() {
		return this.reqItem.isSaving || this.attachments?.isAny('taskInstance.isRunning') || this.isCustomAttachUploading;
	}

	constructor() {
		super(...arguments);

		this.loadPreRequisites.perform();
		this.srForm.setRenderedMode(true);
	}

	get hasAttachmentErrors() {
		return this.reqItem?.validations?.attrs.attachments?.errors.length > 0;
	}

	@(task(function* () {
		yield all([
			this.loadServiceItem.perform(),
			this.loadReqItemFields.perform(),
			import('froala-editor')
		]);
		this.prepareSchema();
	}).drop()) loadPreRequisites;

	@(task(function* () {
		this.item = yield this.store.findRecord('service-item', this.reqItem.item.display_id, { adapterOptions: { requestedItemId: this.reqItem.id}});
	}).drop()) loadServiceItem;

	@(task(function* () {
		let data = yield this.reqItem.edit();
		// eslint-disable-next-line no-unused-vars
		for(let field in data.requested_item.custom_fields) {
			data.requested_item.custom_fields[KEYWORDS.PREFIX + field] = data.requested_item.custom_fields[field];
		}
		this.reqItemData = data.requested_item;

		//attachment handling, attach file component required attachments in model value
		this.store.pushPayload({attachments : this.reqItemData.attachments})
		let attachmentIds = this.reqItemData.attachments?.map(attachment => attachment.id);
		this.attachments = this.store.peekAll('attachment').filter(({id}) => attachmentIds.includes(parseInt(id)));
		this.latestAttachments = this.attachments;

		//cloud attachment handling
		this.store.pushPayload({cloudFiles : this.reqItemData.cloud_files})
		let cloudFileIds = this.reqItemData.cloud_files?.map(file => file.id);
		this.cloudFiles = this.store.peekAll('cloud-file').filter(({id}) => cloudFileIds.includes(parseInt(id)));
	}).drop()) loadReqItemFields;

	@(task(function* (schema) {
		if(!this.locationsService.isFinished) {
			yield this.locationsService.taskInstance;
		}
		set(this.brFieldStates.attachment_ids, 'hidden', !this.item.allowAttachments);
		set(this.brFieldStates.attachment_ids, 'required', this.item.attachmentMandatory);

		// Resetting the the dirty attributes in the model and setting proper location value
		run.next(() => {
			this.reqItem.customFields.send('pushedData');
			this.isFormSchemaUILoaded = true;
		});

		if (this.item.isLoaner) {
			let loanerFields = schema.fieldsSchema.find(field => field.name === 'slotAvailability');
			loanerFields.fields[0].fieldOptions.minDate = this.moment.moment(this.reqItem.fromDate).hour(0).minute(0);
			loanerFields.fields[1].fieldOptions.minDate = this.moment.moment(this.reqItem.fromDate).hour(0).minute(0);
			this.reqItem.set('locationId', this.reqItem.location);
		}

		// Build fieldIdSchemaMap for formula field dependency lookup
		this.fieldIdSchemaMap = setupFieldSchemaMap(schema.fieldsSchema);

		this.formSchema = {
			name: 'sr-form',
			formOptions: {
				class: 'ember-form',
				formId: `sr-form-${this.reqItem.id}`,  // Use prefixed reqItem ID as formId (e.g., 'sr-form-12345')
				fieldIdSchemaMap: this.fieldIdSchemaMap,
				fieldPrefix: KEYWORDS.PREFIX,
				otherEntitySources: {
					item: this.item
				},
				// Extract field name from property path (e.g., 'customField.sr_text_field_1' -> 'sr_text_field_1')
				getFieldNameFromProperty,
				getFieldNameFromModel,
				getPlaceholderFieldName
			},
			fields: schema.fieldsSchema
		};

		this.fieldNameToHintComponentMap = getFieldNameToHintComponentMap(this.formSchema.fields);

		this.formServFieldNameHash = setFormservFieldNameHash(schema.fieldsSchema);
		this.srForm.updateCOLookupURL(this.reqItem.customFields, this.item.formId, this.formServFieldNameHash);

		if (this.currentAccount.hasFeature('business_rules')) {
			this.initBusinessRules(); // apply onload
		}
	}).drop()) setFormFields;

	async prepareSchema() {
		let schema = await this.srForm.getSchema(this.item, {
			isParentItem   : true,
			serviceRequest : this.reqItem,
			forEdit        : true,
			editData       : this.reqItemData.custom_fields,
			updateCustomAttachProgress: this.updateCustomAttachProgress
		});
		
		this.setFormFields.perform(schema);
	}

	@action
	updateCustomAttachProgress(fieldName, status) {
		this.customAttachmentsInProgress = {
		  ...this.customAttachmentsInProgress,
		  [fieldName]: Boolean(status)
		};
	}

	@action
	formFieldUpdate(model, property, value) {

		if (!this.isFormSchemaUILoaded) {
			return;
		}

		// For attachment fields, model is already updated by common.js
		const fieldConfig = this.fieldIdSchemaMap[getFieldNameFromProperty(property)];
		if (fieldConfig?.type === INPUT_TYPE_MAP['file']) {
			this.executeBusinessRules(property);
			this.srForm.setHasCustomAttachmentFieldUpdatedInSr(true);
			return;
		}

		if (this.item.isLoaner && property === 'fromDate') {
			// Set toDate's min value as same as fromDate's selected value
			set(this.formSchema.fields.findBy('name', 'slotAvailability').fields[1], 'fieldOptions.minDate', this.moment.moment(value).hour(0).minute(0));
		}

		let currValue = get(model, property);

		// Check for preventing addon to reset the section fields, since that is carried out by clearDynamicChildValues fn
		if (value === undefined && (currValue === null || currValue === undefined)) {
			return;
		}

		// Allowing value is undefined for reseting the Nested Child Fields by the Add-on
		if(currValue !== value || value === undefined) {
			value = (value === "" || value === undefined) ? null : value;
			set(model, property, value);

			this.srForm.updateCOLookupURL(model.customField, this.item.formId, this.formServFieldNameHash);
			let updatedValues = this.srForm.clearDynamicChildValues({
				model, 
				property, 
				formId: this.item.formId, 
				isChildItem: false, 
				isEdit: true
			});
			this.executeBusinessRules(property);
			updatedValues.forEach(updatedProp => this.executeBusinessRules(updatedProp));
		}
	}

	@action
	updateAttachments(fileIds) {
		let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
		this.latestAttachments = files;
	}

	@action
	onFileSelected(selectedFiles) {
		selectedFiles.map((file) => {
			A(this.attachments).pushObject(file);
			A(this.latestAttachments).pushObject(file);
		});
		set(this.brFieldStates?.attachment_ids, 'inValid', false);
	}

	setModelAttachments() {
		if(this.item.allowAttachments) {
			if (this.cloudAttachments) {
				this.reqItem.cloudAttachments = this.cloudAttachments.map(file => file.serialize());
			}
			if (this.latestAttachments) {
				const validAttachments = this.latestAttachments.filter((file) => !file.limitError && file.id);
				this.reqItem.attachments = validAttachments;
			}
		}
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
		this.latestAttachments = A(this.latestAttachments.filter((attachment) => (attachment.id && attachment.id !== targetFile.id)));
	}

	@action
	deleteCloudFile(targetFile){
		this.cloudFiles.removeObject(targetFile);
		this.cloudAttachments.removeObject(targetFile);
		targetFile.unloadRecord();
	}

	@action
	onCloudFileSelected(cloudFile) {
		this.cloudFiles.pushObject(cloudFile);
		this.cloudAttachments.pushObject(cloudFile);
		set(this.brFieldStates.attachment_ids, 'inValid', false);
	}

	initBusinessRules(){
		const prefix = { formSchema: 'customField.' },
			url = BUSINESS_RULES_URL({
				moduleType: 'service_request',
				cfNamePrefix: prefix.formSchema,
				formType: 'edit_form',
				itemId: this.item.formId,
				reqId: this.args.serviceRequest.requesterId,
				reqForId: this.args.serviceRequest.requestedForId
			});

		this.fetch.request(url).then((res) => {			
			if (!res.business_rules.length) return;

			let currentEntity = deepCloneNestedObject(this.reqItem);
			// In the BR config, a prefix "sr_" is added to customFields keys. For proper execution of BR, reassign customFields with the prefixed keys.
			currentEntity.customFields = Object.fromEntries(Object.entries(currentEntity.customFields).map(([key, value]) => [ KEYWORDS.PREFIX + key, value ]));
			currentEntity.customField = currentEntity.customFields;

			let fields = this.item.updatedCustomFields;

			this.item.updatedCustomFields.forEach(field => {
				field.fields?.length && (fields = fields.concat(field.fields));
			});

			const services = {
					currentUserData: res?.user || {},
					flashMessages: this.flashMessages,
					moduleFields: fields,
					customFieldStore: this.store.peekAll('customField'),
					attachmentMandatory: this.item.attachmentMandatory,
					currentAccount: this.currentAccount,
				  currentEntity: currentEntity,
					currentTicket: {
						'email': res?.requester || this.args.serviceRequest.requester,
						'requestedFor': res?.requested_for || this.args.serviceRequest.requestedFor
					},
					locationsService: this.locationsService,
					currentUser: this.currentUser
				},
				moduleConfig = {
					module: 'service_request',
					isBrEditForm: true,
					prefix,
					allowAttachments: this.item.allowAttachments
				};
			
			let main_item_rules = [];
			res.business_rules.forEach(obj => {
				obj = replaceKeywordsInBR(obj);
				if(obj.item_id == this.item.formId)
					main_item_rules.push(obj);
			});

			const brConfig = { business_rules: main_item_rules, services };

			this.reqItem.deliveryTime = this.item.deliveryTime;

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
			this.brFieldStates = this.brExecutor.nonFormSchemaFields;
			this.bundleBRStates = this.brExecutor.bundleStates;
			this.brExecutor.setFieldActions(this.formSchema, this.fieldActions, 'customField.');
			this.reqItem.brExecutor = this.brExecutor; // used for quantity conditions
			this.executeBusinessRules();
		});
	}

	executeBusinessRules(trigger){
		if(!this.brExecutor) return;
		this.brExecutor.execute(this.formSchema, this.reqItem, trigger);
	}

	_errorHandling(errClass) {
		const errorDetail = errClass.errors[0]?.detail;
		const isFieldValidationErrorsApplied = hasInlineFieldValidationErrorsApplied(errClass, (inlineErrors) => {
			handleSIFieldValidationsError({ 
			    inlineFieldErrors: inlineErrors, 
			    model: this.reqItem
			})
		});	
		// stop other validation error if inline field validations are handled
		if(isFieldValidationErrorsApplied) {
			return;
		}

		if(errClass.errors?.find(er => er.detail.field === 'avail_asset')) {
			this.flashMessages.danger(this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slot_for_requested_time`, {'service_item': this.item.name}));
		} 
		else if(errorDetail?.field === 'business_rules'){ // to display BR system errors
			this.flashMessages.danger(errorDetail.message, { timeout: 10000 });
		}
		else if (errorDetail.field) {
			let errMessage = errorDetail.field === 'base' ? errorDetail.message : `${errorDetail.field} : ${errorDetail.message}`;
			this.flashMessages.danger(errMessage);
		}
		else {
			/* eslint-disable no-console */
			console.error(...arguments);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@(task(function* () {
		this.setModelAttachments();
		addValidations({
			model: this.reqItem,
			fields: this.formSchema.fields,
			isLoanerItemRequest: this.item.isLoaner,
			forEdit: true,
			shouldValidateAttachment: this.isChildItemAttachmentEnabled && !this.brFieldStates.attachment_ids.hidden && this.brFieldStates.attachment_ids.required,
		});
		this.reqItem.validate();

		set(this.brFieldStates.attachment_ids, 'inValid', this.hasAttachmentErrors);
		if(this.reqItem.validations.isValid) {
			if (!this.reqItem.hasDirtyAttributes) {
				this.args.toggleEditItemModal();
				return;
			}
			if (this.brExecutor?.executeValidationRules(this.reqItem)) { // has BR Exceptions
				return false;
			}

			// set BR field states
			this.brExecutor?.setFieldStates(this.reqItem, this.item.formId);
			
			yield this.reqItem.save()
				.then((updatedInfo) => {
					this.args.onUpdate(updatedInfo);
				})
				.catch((errClass) => this._errorHandling(errClass));
		}
	}).drop()) updateItem;

	@action
	onModalClose() {
		this.reqItem.rollbackAttributes();
		if(this.srForm.hasCustomAttachmentFieldUpdatedInSr) {
			this.args.afterCustomFieldAttachmentDeleted();
			this.srForm.setHasCustomAttachmentFieldUpdatedInSr(false);
		}
	}

	willDestroy() {
		/**
		 * If the number of records is more than the threshold limit, the process of unloading the records from the ember-data is
		 * taking too long blocking the JS thread and render thread killing the browser instance eventually
		 * So, reloading the page instead and letting the browser take care of destroying the data
		 */
		if ((this.store.peekAll('choice').length + this.store.peekAll('custom-field').length) > MIN_RECORDS_FOR_FULLPAGE_LOAD) {
			window.location.reload();
			return;
		}

		this.store.unloadAll(this.reqItem.itemId);
		this.store.unloadAll('choice');
		this.store.unloadAll('custom-field');
		this.item?.unloadRecord();
		this.srForm.setAvailableSlots(null);
	}
}
