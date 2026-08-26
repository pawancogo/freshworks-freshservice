import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { reads } from 'macro-decorators';

import FieldState from 'freshservice/Class/field-state';

import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { PLANNING_FIELD_TYPES } from 'freshservice/constants/changes/module-config';

export default class ModuleChangesNewPlanningFieldsComponent extends Component {
	@service store;
	@service moduleFields;
	@service marketplaceAdapter;
	@service('changes') changesService;

	@reads('args.model') model;

	@tracked planningFields;
	@tracked focussedPlanningField;
	@tracked planningFieldModelsMap = {};

	constructor() {
		super(...arguments);

		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.interfaceValue, this, this.onInterfaceMethodEvent);
		this.preparePlanningFields();
	}

	// Used to hide the complete planning fields section when BR or MKP hides every field
	get isAnyFieldVisible() {
		const isAllHidden = this.changesService?.dynamicNFSFields
			?.getDynamicNFSFieldByStateType('change-planning-field')
			?.every(({ fieldState }) => fieldState.hidden);

		return !isAllHidden;
	}

	preparePlanningFields() {
		const changeFormFields = this.moduleFields.changeFormFields || [];
		const changePlanningFields = changeFormFields.filter(
			({ fieldType }) => PLANNING_FIELD_TYPES.includes(fieldType)
		);
		const buildField = (field) => {
			const { label, name, placeholder, helptext, defaultField } = field;
			const fieldPathInModel = defaultField ? name : `custom_fields.${name.replace('cf_', '')}`;

			return {
				label, name, placeholder, helptext, defaultField,
				stateType: 'change-planning-field',
				modelPropertyPath: `planningFields.${fieldPathInModel}.description`,
			}
		};
		const setInitRefs = (field, { editable, hidden }) => {
			field = Object.assign(field, { editable, hidden }); // initial state refs
		};
		const isEditable = this.getMkpAppState('editable') !== false;
		const isHidden = this.getMkpAppState('hidden') === true;

		this.planningFields = changePlanningFields.reduce((obj, field) => {
			const fieldObj = buildField(field);
			fieldObj.fieldState = new FieldState(); // field state change tracker

			fieldObj.fieldState.editable = isEditable;
			fieldObj.fieldState.hidden = isHidden;
			setInitRefs(fieldObj, { editable: isEditable, hidden: isHidden });

			obj[field.name] = fieldObj;
			return obj;
		}, {});

		this.createPlanningFieldRecords();
	}

	getMkpAppState(attr) {
		return this.marketplaceAdapter.interfaceFormProperties.newChange[`planningFields-${attr}`];
	}

	onInterfaceMethodEvent({ field }, state) {
		/* istanbul ignore next */
		if (field !== 'planningFields') return;

		const editable = this.getMkpAppState('editable');
		const hidden = this.getMkpAppState('hidden');
		const canUpdateEditable = ['disable', 'enable'].includes(state);
		const canUpdateHidden = ['hide', 'show'].includes(state);

		for (let key in this.planningFields) {
			let planningField = this.planningFields[key];

			canUpdateEditable && set(planningField.fieldState, 'editable', editable);

			// safe reset of error state during show of a previously hidden field
			(state === 'show' && planningField.fieldState.hidden === true) &&
					set(planningField.fieldState, 'inValid', false);

			canUpdateHidden && set(planningField.fieldState, 'hidden', hidden);

			this.saveFieldReference(planningField);
		}
	}

	createPlanningFieldRecords() {
		let name, planningField;

		for ([name, planningField] of Object.entries(this.planningFields)) {
			const planningFieldPath = this.getPropertyName(planningField);
			const oldValue = this.model.get(planningFieldPath);
			const planningFieldModel = oldValue || this.store.createRecord('change-planning-field');

			!oldValue && this.model.set(planningFieldPath, planningFieldModel);

			// Ex: name = cf_cfp_global_custom_planning_field_1
			set(this.planningFieldModelsMap, name, planningFieldModel);

			this.saveFieldReference(planningField);
		}
	}

	// Update each field reference on the service instance
	saveFieldReference(planningField) {
		this.changesService.dynamicNFSFields.setDynamicNFSFieldValue(planningField);
	}

	@action
	onToggleEditor(planningField, event) {
		if(['click', 'focus'].includes(event?.type)) this.focussedPlanningField = planningField;
	}

	@action
	getPropertyName(field) {
		return `planningFields.${field.defaultField ? field.name : `custom_fields.${field.name.replace('cf_', '')}`}`;
	}

	@action
	onUpdate(planningFormField, planningFieldModel, property, value) {
		if(value && isEmpty(value.toString())) value = undefined;

		let fieldName = `${this.getPropertyName(planningFormField)}.${property}`;
		this.model.set(fieldName, value);

		this.args?.onUpdate?.(planningFormField, value);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.interfaceValue, this, this.onInterfaceMethodEvent);
	}
}
