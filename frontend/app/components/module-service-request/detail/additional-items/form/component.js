import { inject as service } from '@ember/service';
import { set, get, action } from '@ember/object';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import { sanitizeValue, isDateField, setFormservFieldNameHash, getFieldNameFromProperty, getFieldNameFromModel, getPlaceholderFieldName } from 'freshservice/utils/sr-form-util';
import { getFieldNameToHintComponentMap, setupFieldSchemaMap } from 'freshservice/utils/form-field-utils/common';
import AttachmentActions from 'freshservice/Class/AttachmentActions';
import { KEYWORDS } from 'freshservice/constants/service-requests/common';
export default class AdditionalItemsComponent extends AttachmentActions {
	@service store;
	@service currentAccount;
	@service srForm;
	@service lowPriorityFetch;

	item = this.args.item;
	childItems = this.args.childItems;
	serviceRequest = this.args.serviceRequest;
	formServFieldNameHash = {};
	attachments = A([]);
	cloudFiles = A([]);
	isChildAttaching = this.args.isChildAttaching;
	// Map for custom hint components
	fieldNameToHintComponentMap = {};
	// Map for dynamic form to look up dependencies by field name
	fieldIdSchemaMap = {};
	@tracked formSchema = {
		name: 'sr-form',
		formOptions: {
			class: 'ember-form',
			getFieldNameFromProperty 
		}
	}

	@tracked childModel;
	@tracked modelSchema;
	@tracked scehmaAvailable = true;

	get fieldActions() {
		return this.args.fieldActions;
	}

	get attachmentBrStates() {
		return this.args.serviceItemBRState?.attachment_ids;
	}


	get isChildItemAttachmentEnabled() {
		return this.currentAccount.hasTempFeature('itsm_sr_item_attachment');
	}

	get showErrors() {
		return this.args.showErrors;
	}

	constructor() {
		super(...arguments);
		this.prepareFormSchema.perform();
	}

	@(task(function*() {
		let item = this.item;
		let schemaData = yield this.srForm.getSchema(item, { serviceRequest : this.serviceRequest });

		if(schemaData){
			this.childModel = schemaData.model;
			this.setAttachmentProperties({model: this.childModel});
			this.modelSchema = schemaData.model.customField;
			this.applyBRonBundleForm();
			this.formServFieldNameHash = setFormservFieldNameHash(schemaData.fieldsSchema);
			
			// Build fieldIdSchemaMap for formula field dependency lookup
			this.fieldIdSchemaMap = setupFieldSchemaMap(schemaData.fieldsSchema);
			
			// Update formSchema with fields and formula field configuration
			this.formSchema = {
				name: 'sr-form',
				formOptions: {
					class: 'ember-form',
					formId: `sr-form-${this.item.id}`,  // Use prefixed item ID as formId (e.g., 'sr-form-item_1')
					fieldIdSchemaMap: this.fieldIdSchemaMap,
					fieldPrefix: KEYWORDS.PREFIX,
					otherEntitySources: {
						item: this.item
					},
					getFieldNameFromProperty,
					getFieldNameFromModel,
					getPlaceholderFieldName,
					customFieldPrefix: ''
				},
				fields: schemaData.fieldsSchema
			};
			this.fieldNameToHintComponentMap = getFieldNameToHintComponentMap(this.formSchema.fields);
		}
	}).drop()) prepareFormSchema;

	@action
	onFieldChange(model, property, value, object) {
		if (this.args.isFormVisible) {
			/*
				For the new iso-date field, the update function is not called when updating the content
					only onFieldChange is called for date picker fields. 
				Sanitizing value and initiating copy fields as done in the formFieldUpdate
			*/
			if (isDateField(this.formSchema.fields, property)) {
				value !== sanitizeValue(value) && set(model, property, sanitizeValue(value));
			}
		}
		if (!this.args.arePrepopulatedValuesCleared) {
			const formId = this.formSchema.formOptions.formId;
			this.args.handleSectionFieldPrepopulation?.(value, object, this.modelSchema, this.applyBRonBundleForm.bind(this), formId, true);
		}
	}

	@action
	deleteAttachment(targetFile) {
		super.deleteAttachment.apply(this, [...arguments]);
		this.childModel.attachments = this.childModel.attachments.filter(attachment => attachment.id !== targetFile.id);
	}

	@action
	updateAttachments() {
		super.updateAttachments.apply(this, [...arguments]);
		this.srForm.isChildAttaching = {
			...this.srForm.isChildAttaching,
			[this.item.formId]: this.isAttaching
		};
		set(this.attachmentBrStates, 'inValid', false);
	}

	@action
	onCloudFileSelected() {
		super.onCloudFileSelected.apply(this, [...arguments]);
		this.childModel.cloudAttachments = [...this.childModel.cloudAttachments];
		set(this.attachmentBrStates , 'inValid', this.hasAttachmentErrors);
	}

	@action
	onFileUpdate() {
		super.onFileUpdate.apply(this, [...arguments]);
		this.srForm.isChildAttaching = {
			...this.srForm.isChildAttaching,
			[this.item.formId]: this.isAttaching
		};
	}

	@action
	childItemUpdate(model, property, value) {
		if (!this.args.isFormVisible) return;

		const fieldName = getFieldNameFromProperty(property);
		const fieldConfig = this.fieldIdSchemaMap[fieldName];
		if (fieldConfig?.type === INPUT_TYPE_MAP['file']) {
			this.applyBRonBundleForm(property);
			return;
		}

		if (get(model, property) !== value) {
			value = sanitizeValue(value);
			set(model, property, value);
			this.srForm.updateCOLookupURL(model, this.item.formId, this.formServFieldNameHash);
			let updatedValues = this.srForm.clearDynamicChildValues({
				model,
				property,
				formId: this.item.formId,
				isChildItem: true
			});
			this.applyBRonBundleForm(property);
			updatedValues.forEach(updatedProp => this.applyBRonBundleForm(updatedProp));
		}
	}

	@action
	applyBRonBundleForm(trigger) {
		return this.args.applyBRonBundleForm(trigger);
	}
}
