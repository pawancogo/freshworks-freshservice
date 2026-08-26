import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set} from '@ember/object';
import {
	CONDITION_OPERATORS, HIDDEN_FIELDS, getConfigByOperator, getConfigByFieldName, getCheckboxOptions, getDomType
} from 'freshservice/constants/ui-components/condition-filter';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import {
	SET_DATE_FIELDS,
} from 'freshservice/constants/common/export_module_fields';
import { helpdeskDateFormats, getMaxDate, getMinDate } from 'freshservice/constants/date-time';

export default class ConditionFilterComponent extends Component {
	@service intl;
	@service currentAccount;
	@service moment;

	conditionOperators = CONDITION_OPERATORS(this.intl);
	workspaceURL = workspaceUrlPrefix();
	dateFields = SET_DATE_FIELDS;
	dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];

	dateFieldOption = {
		allowClear: false,
		translations: {
			cancel: this.intl.t('fs.common.cancel'),
			update: this.intl.t('fs.common.update'),
			clear: this.intl.t('fs.common.clear'),
			month: this.intl.t('fs.common.month'),
			year: this.intl.t('fs.common.year'),
		},
		defaultValue: {
			from: this.moment.moment().startOf('day').locale('en').toISOString(),
			to: this.moment.moment().startOf('day').locale('en').toISOString(),
		},
		minDate: getMinDate(2011),
		maxDate: getMaxDate(5),
		dateFormat: this.dateFormat,
	};

	get filteredChoices() {
		return this.args.field?.selectedParentField?.choices?.filter(choice => !HIDDEN_FIELDS.includes(choice.dom_type)).map(choice => ({ ...choice, value: choice.column_name || choice.name, text: choice.label })) || [];
	}

	get parentFieldChoices() {
		return this.args.choices.map(choice => ({ ...choice, value: choice.name, text: choice.label }));
	}

	get ruleParentFieldInitiallyOpened() {
		return !this.args.field?.selectedParentField && !this.args.field.errorMessage;
	}

	get ruleNameInitiallyOpened() {
		return this.args.field?.selectedParentField && !this.args.field.fieldName;
	}

	get ruleConditionInitiallyOpened() {
		return this.args.field?.fieldName && !this.args.field.conditionName && !this.args.field.errorMessage;
	}

	get conditionChoices() {
		const domType = getDomType(this.args.field);
		return this.conditionOperators[domType];
	}

	get fieldChoices() {
		const choices = this.args.field?.selectedFieldChoice[0]?.choices || {};
		return this.args.field.domType === 'checkbox' ? getCheckboxOptions(this.intl) : Object.keys(choices).map(key => ({value: choices[key], id: key }));
	}

	@action
	onParentFieldUpdate(parentField) {
		this.args.onFieldUpdate({ selectedParentField: parentField }, this.args.index);
	}

	@action
	onUpdateKeyChoice(fieldName) {
		const updatedField = getConfigByFieldName(this.args.field, this.filteredChoices, fieldName);
		this.args.onFieldUpdate(updatedField, this.args.index);
	}

	@action
	onConditionChoiceUpdate(condition) {
		const updatedField = getConfigByOperator(this.args.field, condition, this.args.module ,this.intl, this.currentAccount.currentWorkspaceId);
		this.args.onFieldUpdate(updatedField, this.args.index);
	}

	@action
	updateFieldValue(obj, property, val) {
		set(obj, property, val);
		set(obj, 'isIncompleteField', false);
	}
}
