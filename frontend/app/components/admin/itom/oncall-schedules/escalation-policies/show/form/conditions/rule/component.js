import Component from '@glimmer/component';
import { action, computed, set, setProperties } from '@ember/object';
import { inject as service } from '@ember/service';
import { guidFor } from '@ember/object/internals';
import { reads } from 'macro-decorators';

import fieldsBuilder from 'freshservice/utils/fields-builder';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

import {
	FORM_CALLBACKS,
	CONDITION_OPERATOR_OPTIONS,
	MODULE_NAMES,
	FIELD_TYPE_OPERATORS_MAP,
	PROPERTY_VALUE_FIELD_TYPE_MAP
} from 'freshservice/constants/admin/itom/escalation-policy-condition';

export default class AdminItomOnCallSchedulesEPConditionsComponent extends Component {

	conditionOperatorOptions = CONDITION_OPERATOR_OPTIONS(this.intl);

	@service intl;
	@service currentUser;
	@service currentAccount;
	@service('locations') locationsService;
	@service('work-calendar') workCalendarService;
	@service('agents-groups') agentsGroupsService;

	@reads('args.formScope.showErrorMessage') formShowErrorMessage;
	@reads('args.allowedFields') allowedFields;
	@reads('args.model.property') property;
	@reads('args.model.module') module;
	@reads('args.model.operator') operator;
	@reads('args.model.value') value;
	@reads('args.model.moduleField') moduleField;
	@reads('args.escalationPolicy.conditions') epConditions;

	get showErrorMessage() {
		return this.valueFieldType !== 'power-select-dependent-field' && this.formShowErrorMessage && this.args.model.validations.isInvalid;
	}

	get isOperatorExist() {
		return this.operator !== null && this.operator !== undefined;
	}

	get hasNoManageAbility() {
		return !this.currentUser.hasAbility('manage_schedules');
	}
	get isDependentField() {
		return this.valueFieldType === 'power-select-dependent-field';
	}

	get fieldValue() {
		if (!['multi-select-dropdown-field', 'auto-complete'].includes(this.valueFieldType)) {
			return this.value?.[0];
		}
		return this.value;
	}

	set fieldValue(value) {
		if (!['multi-select-dropdown-field', 'auto-complete'].includes(this.valueFieldType)
				&& (this.valueFieldType === 'checkbox-field' ? typeof value === 'boolean' : value)) {
			this.args.model.value = Array.isArray(value) ? value : [value];
		} else {
			this.args.model.value = value;
		}
	}

	get formCallback() {
		return FORM_CALLBACKS[this.module];
	}

	@computed('args.escalationPolicy.conditions.@each.property')
	get restAllowedFields() {
		return this.allowedFields[this.module].filter(({ name }) => {
			return !this.epConditions.find(condition => (condition !== this.args.model && condition.property === name));
		});
	}

	get propertyOptions() {
		return this.restAllowedFields.map(field => (
			{ id: field.id, label: this.getLabel(field.label), value: field.name, module: this.module }
		));
	}

	get operatorType() {
		return PROPERTY_VALUE_FIELD_TYPE_MAP[this.module][this.moduleField?.fieldType];
	}

	get propertyOperators() {
		return Object.keys(FIELD_TYPE_OPERATORS_MAP[this.operatorType]);
	}

	get operatorOptions() {
		return this.propertyOperators.map(operatorId => this.conditionOperatorOptions[operatorId]);
	}

	get valueFieldType() {
		return FIELD_TYPE_OPERATORS_MAP[this.operatorType]?.[this.operator];
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get workspaceId() {
		return this.isMultiWorkspaceMode && (this.currentAccount.currentWorkspaceId || GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	getLabel(name) {
		return name.startsWith('fs.') ? this.intl.t(name) : name;
	}

	get schema() {
		const inputType = this.valueFieldType;
		const fieldRawObj = this.moduleField.toJSON?.() || this.moduleField;
		const schema = fieldsBuilder(
			[{ ...fieldRawObj, inputType: inputType }],
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			this.formCallback.bind(this, {
				model: this.args.model,
				module: this.module,
				workspaceId: this.workspaceId
			})
		);
		return {
			name: `condition-value-fields-${guidFor({})}`,
			fields: schema.fields
		};
	}

	constructor() {
		super(...arguments);
		this.isDependentField && this.loadSubFields();
	}

	loadSubFields() {
		this.moduleField.nestedFields?.forEach(field => {
			const model = this.args.model.escalation_policy.conditions
				.find(cond => cond.property === field.name && cond.module === this.module);
			model && set(this.args.model, field.name, model.value);
		});
	}

	setSubField(model, fieldName, value) {
		let subFieldModel = model.escalation_policy.conditions.find(cond => cond.property === fieldName && cond.module === this.module);
		if (!subFieldModel) {
			value && model.escalation_policy.conditions.createFragment({
				module: this.module,
				property: fieldName,
				operator: this.operator,
				value: value ? (Array.isArray(value) ? value : [value]) : value
			});
		} else {
			setProperties(subFieldModel, { value: (Array.isArray(value) ? value : [value]), operator: this.operator });
		}
	}

	@action
	canInitiallyOpened() {
		const isOpened = this.args.model.initiallyOpened;
		this.args.model.initiallyOpened = false;
		return isOpened;
	}

	@action
	onUpdateProperty(model, fieldName, value) {
		if (model.property !== value) {
			setProperties(model, { value: null, operator: null, property: value, module: MODULE_NAMES[this.module] });
		}
	}

	@action
	onUpdateOperator(model, fieldName, value) {
		if (model.operator !== value) {
			setProperties(model, { value: null, operator: value });
		}
	}

	@action
	onUpdateValue(model, fieldName, value) {
		// strict comparison not possible as empty value can be null or undefined here
		if(model[fieldName] != value) {
			if (fieldName === 'value') {
				this.fieldValue = value;
			} else if (this.isDependentField && fieldName !== this.property) {
				set(model, fieldName, value);
				this.setSubField(model, fieldName, value);
			}
		}
	}

}
