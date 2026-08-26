import Component from '@glimmer/component';
import  { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
	FIELD_NAME_TO_PATH_MAP,
} from 'freshservice/constants/common/autocomplete_field_map';
import {
	SET_DATE_FIELDS,
} from 'freshservice/constants/common/export_module_fields';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { ADVANCED_FILTER_ROW_FIELDS } from '../../../../constants/ui-components/advanced-filter';
export default class AdvancedFilterRowComponent extends Component {
	@tracked fieldChoices;
	dateFields = SET_DATE_FIELDS;

	@service intl;
	@service fetch;
	@service currentAccount;

	constructor() {
		super(...arguments);
		if(this.args.field.selectedFieldChoice?.length) {
			const { domType } = this.args.field.selectedFieldChoice[0];
			this.setConditionChoices(domType);
		}
	}

	get ruleNameInitiallyOpened() {
		return Boolean(!this.args.field.fieldName);
	}

	get ruleConditionInitiallyOpened() {
		return Boolean(this.args.field.fieldName && !this.args.field.conditionName);
	}

	// to set the choices for operator based on dom type
	setConditionChoices(domType) {
		let conditionField = null;
		if (domType === 'dropdown' || domType === 'dropdown_blank') {
			conditionField = 'choicelist';
		} else {
			conditionField = domType;
		}
		const operators = this.args.field.selectedFieldChoice[0].operators || this.args.conditionChoices?.[conditionField] || [];
		this.fieldChoices = [...operators];
	}

	// to update the value when field is selected
	@action
	onNameChoiceUpdate(fieldName) {
		const choice = this.args.keyChoices.find(
			(choice) => choice.value === fieldName
		);
		const updatedField = {
			fieldName: choice.value,
			selectedFieldChoice: [{ ...choice}],
			conditionName: '',
			selectedConditionChoice: [],
			fieldVal: '',
			dateFieldConfig: choice.dateFieldConfig,
			link: choice.link
		};
		if(choice.optionLabelPath) {
			updatedField.optionLabelPath = choice.optionLabelPath;
		}
		this.args.onFieldUpdate(updatedField, this.args.index, ADVANCED_FILTER_ROW_FIELDS.lhs);
	}

	//to update the value when operator is selected
	@action
	onConditionChoiceUpdate(condition) {
		const operator = this.fieldChoices.find(
			(choice) => choice.value === condition
		);

		const updatedField = {
			...this.args.field,
			conditionName : operator.value,
			selectedConditionChoice: [{ ...operator }],
			fieldVal: undefined,
			conditionFieldType: operator.domType ? operator.domType : this.getDepField(
				operator.value,
				this.args.field.selectedFieldChoice[0].domType,
				this.args.field.fieldName,
				operator.fieldType
			)
		}

		if (updatedField.conditionFieldType === 'autocomplete') {

			if (updatedField.link) {
				updatedField.url = updatedField.link;
			} else {
				const workspaceURL = workspaceUrlPrefix();
				const path = `search/autocomplete/${FIELD_NAME_TO_PATH_MAP[updatedField.fieldName]}`
				updatedField.url = this.fetch.host + workspaceURL + path;
			}
		}
		this.args.onFieldUpdate(updatedField, this.args.index, ADVANCED_FILTER_ROW_FIELDS.operator);
	}

	// to update the field value
	@action
	updateFieldValue(obj, property, val) {
		const updatedField = {
			...this.args.field,
			[property]: val,
			isIncompleteField: false
		}
		this.args.onFieldUpdate(updatedField, this.args.index, ADVANCED_FILTER_ROW_FIELDS.rhs);
	}

	@action
	updateTextNumFieldValue(obj, property, val) {
		this.args.onTextNumFieldUpdate(this.args.index, val);
	}

	// to set the field type to render field component based on domType and operator.
	getDepField(operator, fieldDomType, fieldName, fieldType) {
		if (!['is_empty', 'is_not_empty'].includes(operator)) {
			switch (fieldDomType) {
				case 'text':
					return 'text';
				case 'dropdown':
				case 'dropdown_blank':
					if (
						fieldType === 'custom_lookup' ||
						fieldType === 'custom_multi_lookup' ||
						[...Object.keys(FIELD_NAME_TO_PATH_MAP)].includes(fieldName)
					) {
						return 'autocomplete';
					}
					if (['is', 'is_not'].includes(operator)) {
						return 'choicelist_single';
					}
					return 'choicelist';
				case 'date':
					return 'date';
			}
		}
	}

	isAutoCompleteMultiple(field) {
		return ['is_in', 'includes', 'does_not_include'].includes(field.conditionName);
	}
}
