import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';
import { equal } from 'macro-decorators';

import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { isPresent } from '@ember/utils';

import FieldState from 'freshservice/Class/field-state';

import { MODULE_PLANNING_FIELDS, MODULE_PLANNING_FIELD_KEY } from 'freshservice/constants/common/planning-fields';
import { CUSTOM_PLANNING_FIELD, DEFAULT_PLANNING_FIELDS } from 'freshservice/constants/changes/common';
import { isMkpSupported, MarketplaceConstants  } from 'freshservice/constants/marketplace-util';
import { LIFECYCLE_SUPPORTED_MODULES } from 'freshservice/constants/lifecycle-handler';
import { customFieldNamePrefix, BR_DEFAULT_FIELD_STATE } from 'freshservice/constants/business-rule-executor';

export default class TcprCommonPlanningFieldsListComponent extends Component {
	@service currentAccount;
	@service intl;
	@service store;
	@service moduleFields;
	@service propertyForm;
	@service marketplaceAdapter;

	@equal('moduleName', 'change') isChangeModule;
	@equal('moduleName', 'problem') isProblemModule;

	@tracked fields = this.parentModel[`${this.moduleName}PlanningFields`] || [];
	@tracked planningFields;

	moduleService = null;

	get moduleName() {
		return this.args.parentModule;
	}

	get parentModel() {
		return this.args.parentModel;
	}

	get isMkpSupportedModule() {
		return isMkpSupported(this.moduleName);
	}

	get hasStatefulPlanningFields() {
		// Modules whose planning fields have mutable UI state (editable/hidden, and sometimes required/invalid)
		// controlled by BR/CLC/Marketplace.
		return this.isChangeModule || (this.isProblemModule && this.moduleService?.hasBRSupport);
	}

	get hasCustomPlanningFields() {
		return this.isChangeModule;
	}

	get isLifeCycleSupportedModule() {
		return LIFECYCLE_SUPPORTED_MODULES.includes(this.moduleName);
	}

	get lifecycleHandler() {
		return this.isLifeCycleSupportedModule ? this.parentModel?.lifecycleHandler : null;
	}

	get isAnyFieldVisible() {
		if (!this.hasStatefulPlanningFields) return true;

		let planningFieldsRefs = Object.values(this.moduleService?.dynamicNFSFields?.fields)
			.filter(({ stateType }) => stateType === MODULE_PLANNING_FIELD_KEY[this.moduleName]);

		return !planningFieldsRefs?.every(({ fieldState }) => fieldState.hidden);
	}

	constructor(){
		super(...arguments);

		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.moduleName)}`);

		this.isMkpSupportedModule &&
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.interfaceValue, this, this.onInterfaceMethodEvent);

		this.preparePlanningFields();
	}

	preparePlanningFields() {
		if(!this.hasStatefulPlanningFields) {
			let planningFields = MODULE_PLANNING_FIELDS[this.moduleName];
			this.planningFields = planningFields.map((field) => {
				field.fieldState = new FieldState(); // set default stat
				return field;
			});
			return;
		}

		// Construct for Change module or BR-supported Problem module
		let formFields = this.hasCustomPlanningFields ? this.moduleFields[`${this.moduleName}FormFields`] : MODULE_PLANNING_FIELDS[this.moduleName];

		if (formFields) {
			let planningFields = this.hasCustomPlanningFields
				? formFields.filter(({ fieldType }) => DEFAULT_PLANNING_FIELDS.includes(fieldType.replace('default_', '')) || fieldType === 'planning_field')
				: formFields;

			const setInitRefs = (field, { editable, hidden }) => {
				field = Object.assign(field, { editable, hidden }); // initial state refs
			};

			const mkpEditableState = this.getMkpAppState('editable');
			const mkpHiddenState = this.getMkpAppState('hidden');

			// Attaches `fieldState` as additional sub object on each planning-field config
			// to track ui states, to be controlled via mkp/br externally
			const buildField = (field) => {
				let fieldObj = this.hasCustomPlanningFields ? CUSTOM_PLANNING_FIELD(field, this.intl) : {
					...field,
					name: field.fieldName,
					stateType: MODULE_PLANNING_FIELD_KEY[this.moduleName],
					modelPropertyPath: field.fieldName
				};

				if(this.isLifeCycleSupportedModule) {
					let prefix = customFieldNamePrefix[this.moduleName]?.formSchema;
					fieldObj['fieldNameForCLC'] = fieldObj.defaultField ? fieldObj.fieldName : `${prefix}${fieldObj.fieldName}`;
				}
				
				fieldObj.fieldState = new FieldState(); // field state change tracker

				// Check for editable & hidden states from mkp, as approved by CLC
				let { editable: isEditable, hidden: isHidden } = BR_DEFAULT_FIELD_STATE;

				// Do conflict check for possible values
				let action = isPresent(mkpEditableState) ? (mkpEditableState ? 'enable' : 'disable') : 'enable';
				if(this.hasConflictWithLifeCycle(fieldObj, action)){
					isEditable = (action === 'enable') ? false : true;
				}

				// Do conflict check for all values
				action = isPresent(mkpHiddenState) ? (mkpHiddenState ? 'hide' : 'show') : 'hide';
				if(this.hasConflictWithLifeCycle(fieldObj, action)) {
					isHidden = (action === 'hide') ? false : true;
				}

				fieldObj.fieldState.editable = isEditable;
				fieldObj.fieldState.hidden = isHidden;

				setInitRefs(fieldObj, { editable: isEditable, hidden: isHidden });
				this.saveFieldReference(fieldObj);

				return fieldObj;
			};

			this.planningFields = planningFields.map(buildField);

			if (this.isLifeCycleSupportedModule) {
				this.moduleService['planningFieldsList'] = this.planningFields;
			}
		}
	}

	/**
	 * @name getMkpAppState
	 * @param (string) attr - 'editable' | 'hidden'
	 */
	getMkpAppState(attr) {
		if (this.isMkpSupportedModule) {
			return this.marketplaceAdapter.interfaceFormProperties[`${this.moduleName}`]?.[`planningFields-${attr}`];
		}
		return false;
	}

	checkLifeCycleConflictState(field, action) {
		if (!this.isLifeCycleSupportedModule) return {};

		if (!this.lifecycleHandler) return {};

		const fieldName = field.defaultField ? field.fieldName : `customFields.${field.fieldName}`;
		const { allowAction, clcActions } = this.lifecycleHandler.checkLifeCycleConflict(fieldName, action);

		return { allowAction, clcActions };
	}

	hasConflictWithLifeCycle(field, action) {
		const { allowAction } = this.checkLifeCycleConflictState(field, action);
		return isPresent(allowAction) ? !allowAction : false;
	}

	onInterfaceMethodEvent({ field }, state) {
		const ALLOWED_MKP_PF_STATES = ['hide', 'show', 'enable', 'disable'];

		/* istanbul ignore next */
		if (field !== 'planningFields' || !ALLOWED_MKP_PF_STATES.includes(state)) return;

		const editable = this.getMkpAppState('editable');
		const hidden = this.getMkpAppState('hidden');
		const canUpdateEditable = ['disable', 'enable'].includes(state);
		const canUpdateHidden = ['hide', 'show'].includes(state);

		this.planningFields.forEach((planningField) => {

			// In case of conflict with lifecycle(if supported), skip MKP action as lifecycle has precedence
			if (this.hasConflictWithLifeCycle(planningField, state)) return;

			canUpdateEditable && set(planningField.fieldState, 'editable', editable);

			// safe reset of error state during show of a previously hidden field
			// (state === 'show' && planningField.fieldState.hidden === true) && set(planningField.fieldState, 'inValid', false);

			canUpdateHidden && set(planningField.fieldState, 'hidden', hidden);
		});
	}

	saveFieldReference(planningField) {
		this.moduleService?.dynamicNFSFields?.setDynamicNFSFieldValue(planningField);
	}

	@action
	getModel({ fieldName }) {
		return this.fields.find(field => field.name === fieldName);
	}

	@action
	onSaveCallback(savedPlanningField) {
		if(this.hasStatefulPlanningFields && savedPlanningField.fieldState) {

			// Reset previous inValid state after successful save action
			if(savedPlanningField.fieldState.inValid) {
				set(savedPlanningField.fieldState, 'inValid', false);
			}
			this.propertyForm?.triggerBrExecution?.();
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if(this.isMkpSupportedModule) {
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.interfaceValue, this, this.onInterfaceMethodEvent);
		}
	}
}
