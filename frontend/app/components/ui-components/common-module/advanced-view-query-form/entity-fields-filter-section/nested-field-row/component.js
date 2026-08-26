import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class UiComponentsCommonModuleAdvancedViewQueryFormEntityFieldsFilterSectionNestedFieldRows extends Component {
	@tracked ruleConditionInitiallyOpened = false;
	@tracked ruleFieldInitiallyOpened = false

	get isRowIncomplete() {
		return this.args.incompleteFieldIndices.includes(`${this.args.filterIndex}-${this.args.level}`)
	}

	constructor() {
		super(...arguments);
		if(this.args.nestedFilter && !this.args.nestedFilter.selectedConditionChoice) {
			this.ruleConditionInitiallyOpened = !this.args.fieldConfig.isEnhancedNestedField;
			this.ruleFieldInitiallyOpened = !!this.args.fieldConfig.isEnhancedNestedField;
		}
	}

	@action
	onNestedFieldChoiceUpdate(selectedFieldName) { // Added for enhanced nested field. Called after the key choice is updated
		this.args.onUpdateKeyChoice(this.args.filterIndex, this.args.nestedFilter.keyChoices, selectedFieldName);
		this.ruleConditionInitiallyOpened = true;
		this.ruleFieldInitiallyOpened = false;
	}

	@action
	onNestedConditionChoiceUpdate(selectedOperator) {
		this.args.onConditionChoiceUpdate(this.args.filterIndex, true, this.args.level, selectedOperator);
		this.ruleConditionInitiallyOpened = false;
		this.ruleFieldInitiallyOpened = false;
	}

	get conditionChoices() { // fieldConfig.operatorChoices has the same choices as parent. If operator choices are different, they can be passed via nestedFilter
		if (this.args.fieldConfig.isEnhancedNestedField) {
			return this.args.nestedFilter.operatorChoices;
		}
		return this.args.fieldConfig.operatorChoices;
	}

	get configForValueField() {
		if (this.args.fieldConfig.isEnhancedNestedField) {
			return this.args.fieldConfig.enhancedNestedFieldsConfig[`default_${this.args.nestedFilter.fieldName}`];
		}
		return this.args.fieldConfig;
	}

	get valueFieldType() {
		if (this.args.fieldConfig.isEnhancedNestedField) {
			return this.args.advFilterFieldTypeToOperatorMap[this.args.advFilterFieldTypeMap[`default_${this.args.nestedFilter.fieldName}`]].find(item => item.value === this.args.nestedFilter?.conditionName)?.valueFieldType;
		}
		return this.args.advFilterFieldTypeToOperatorMap['power-select-field'].find(item => item.value === this.args.nestedFilter?.conditionName)?.valueFieldType;
	}
}
