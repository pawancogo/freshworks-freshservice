import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import { getFlatFields } from 'freshservice/utils/sr-form-util';
import { set } from '@ember/object';

export default class AdditionalItemCardComponent extends Component {
	@service store;
	@service currentAccount;
	@service srForm;

	serviceRequest = this.args.serviceRequest;
	child = this.args.child;
	brExecutor;
	fieldActions = {};
	schema;
	copyFieldsLength = 0;
	areChildFieldsPrePopulated = false;
	
	@tracked isMandatory = this.child.mandatory;
	@tracked isDisabled = this.isMandatory;
	@tracked isHidden = false;

	@tracked childItemModel;
	@tracked isItemAdded = this.isMandatory || this.args.isSelected;
	@tracked showPanel = this.isMandatory;

	get showErrors() {
		return this.args.showErrorMessage && this.isItemAdded;
	}

	get serviceItemBRState() {
		return this.args.bundleBRStates?.[this.child.formId]
	}

	constructor() {
		super(...arguments);
		this.applyBRStates();
	}

	@action
	showOnError() {
		if(!this.showPanel && this.args.showErrorMessage && this.isItemAdded)
			this.showPanel = true;
	}

	async getChildSchema() {
		if (this.schema)
			return this.schema;

		let childItem = this.store.peekAll('service-item').findBy('id', this.child.id);
		let childItemScema = await this.srForm.getSchema(childItem, { serviceRequest: this.serviceRequest,  updateCustomAttachProgress: this.args.updateCustomAttachProgress});
		this.schema = childItemScema;

		return { ...this.schema};
	}

	@action
	async toggleItem(ev, state) {
		let targetElem = ev.target || ev.currentTarget;
		this.isItemAdded = targetElem.checked && !this.isHidden;
		if(this.isItemAdded) {
			let schemaModel = await this.getChildSchema();
			this.childItemModel = schemaModel.model;

		// avoid adding already selected items, when triggered via Business Rules
			if(this.serviceRequest.childItems.findBy('service_item_id', this.childItemModel.service_item_id)){
				return;
			}
			this.serviceRequest.childItems.addObject(this.childItemModel);
			
			this.srForm.copyAllParentFields(this.serviceRequest, this.child.id, schemaModel.fieldsSchema, this.args.triggerFormulaEvaluations);
			
			this.prePopulateChildFieldValues();
			this.applyBRonBundleForm();
			this.showOnError();
			if(state){
				this.showPanel = state;
			}
		}
		else {
			this.childItemModel = this.store.peekAll('fragments/service-request/child-item').findBy('service_item_id', this.child.id);
			this.serviceRequest.childItems.removeObject(this.childItemModel);
			if(this.serviceItemBRState.attachment_ids) {
				set(this.serviceItemBRState.attachment_ids, 'inValid', false)
			}
		}
		// To update the same item in the "Selected Items" / "Search Results" list
		document.querySelectorAll(`.request-item-detail input.chk-child-item[value="${targetElem.value}"]`).forEach((elem => {
			if(elem !== ev.currentTarget) {
				elem.checked = ev.currentTarget.checked;
			}
		}))
	}

	@action
	toggleShow() {
		this.showPanel = !this.showPanel;
		if(this.showPanel) {
			this.prePopulateChildFieldValues();
		}
	}

	@action
	applyBRStates(){
		if(this.args.bundleBRStates && this.args.bundleBRStates[this.child.formId]){
			const itemState = this.args.bundleBRStates[this.child.formId];
			// Determine if the item is mandatory based on the state:
			// 1. It's required, or 
			// 2. It's not hidden and has a mandate before flag overridden by disable/hidden action.
			this.isMandatory = itemState.required || (!itemState.hidden && itemState.isMandateBefore);
			this.isDisabled = this.isMandatory || !itemState.editable;
			this.isHidden = itemState.hidden;

			// If the item is added but is not selected by parent, and the item is neither editable nor mandatory, reset the item addition flag to false.
			if (this.isItemAdded && !this.args.isSelected && !itemState.editable && !this.isMandatory) this.isItemAdded = false;
			this.toggleItem({ 'currentTarget': { 'checked': this.isMandatory || this.isItemAdded }}, this.showPanel);
		}
	}

	@action
	brExecutioncallback(action) {
		set(this.serviceItemBRState, 'attachment_ids', action.nonFormSchemaFields.attachment_ids)
	}

	@action
	async applyBRonBundleForm(trigger) {
		let schema = await this.getChildSchema();
		let childModel = schema.model;
		let copiedFieldsArr = childModel.copiedFields;
		if(copiedFieldsArr?.length > this.copyFieldsLength) {
			this.copyFieldsLength = copiedFieldsArr.length;
			trigger = copiedFieldsArr.pop();
		}

		if(this.currentAccount.hasFeature('business_rules') && this.serviceRequest.childItemBR) {
			let formSchema = { fields: schema.fieldsSchema };
			let fields = getFlatFields(this.child.updatedCustomFields);
			
			if(this.brExecutor) {
				this.brExecutor.execute(formSchema, childModel, trigger);
			}
			else {
				const brContext = this.serviceRequest.childItemBR,
				//filtering rules to executing business rules for the item configured to that item alone
				brConfig = {
					business_rules: brContext.rules.filter(rule => rule.item_id == this.child.formId),
					services: { ...brContext.services, moduleFields: fields }
				};
				//allowAttachments is passed in order to prevent business rules execution if there are not attachments when ther is no custom fields
				brContext.moduleConfig = {
					...brContext.moduleConfig,
					allowAttachments: this.child.allowAttachments
				}
				set(childModel, 'cost', this.child.cost);
				set(childModel, 'deliveryTime', this.child.deliveryTime);
				this.brExecutor = new BusinessRuleExecutor(brContext.moduleConfig, brConfig);
				set(this.brExecutor.nonFormSchemaFields.attachment_ids, 'required', this.serviceItemBRState.attachment_ids?.required);
				set(this.brExecutor.nonFormSchemaFields.attachment_ids, 'hidden', this.serviceItemBRState.attachment_ids?.hidden);
				this.brExecutor.setFieldActions(formSchema, this.fieldActions);
				this.brExecutor.execute(formSchema, childModel, null, null, this.brExecutioncallback);
				set(childModel, 'brExecutor', this.brExecutor);
			}
		}
	}


	async prePopulateChildFieldValues() {
		if (!this.args.arePrepopulatedValuesCleared && !this.areChildFieldsPrePopulated) {
			const schemaModel = await this.getChildSchema();
			this.childItemModel = schemaModel.model;

			if (!schemaModel || !this.childItemModel?.customField) {
				return;
			}

			this.args.populateFieldsWithPlaceholders?.(
				schemaModel.fieldsSchema, 
				this.childItemModel.customField,
				this.child.id  // Pass itemId for proper selector
			);
		
			this.areChildFieldsPrePopulated = true;
		}
	}

	@action
	handleEmailFieldUpdate() {
		this.applyBRonBundleForm();
	}
}
