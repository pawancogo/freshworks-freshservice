import Component from '@glimmer/component';
import EmberObject, { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class AdvancedFilterComponent extends Component {

	@tracked fields;
	@tracked filteredKeyChoices;
	emptyOperators = ['is_empty', 'is_not_empty'];

	constructor() {
		super(...arguments);
		this.processAPIData();
		this.filteredKeyChoices = this.args.keyChoices;
	}

	get resetDisabled() {
		return !(this.fields.length && this.fields[0].fieldName);
	}

	processAPIData() {
		this.fields = this.args.fields.map(field => {
			return EmberObject.create(field);
		})
	}

	isValidFields() {
		let isError = false;
		const updateFields = this.fields.map(field => {
			const formattedVal = typeof field.fieldVal === "string" ? field.fieldVal.trim() : field.fieldVal;
			field = {
				...field,
				fieldVal: formattedVal,
				isIncompleteField: (typeof formattedVal !== 'boolean' && (
					!formattedVal ||
					(Array.isArray(formattedVal) && formattedVal.length < 1)
				))
			}

			//Check for Empty Opertors
			this.emptyOperators.includes(field.conditionName) && (field.isIncompleteField = false);
			isError = isError || field.isIncompleteField;
			return EmberObject.create(field);
		});

		this.fields = [...updateFields];

		return !isError;
	}

	@action
	onDeleteCondition(index) {
		this.fields.splice(index,1);
		this.fields = [...this.fields]
	}

	@action
	onAddCondition() {
		this.fields = [...this.fields, EmberObject.create()]
	}

	@action
	onFieldUpdate(field, index, type) {
		if (typeof this.args.onFieldUpdate === 'function') {
			this.args.onFieldUpdate(field, index, type);
		}
		this.fields[index] = EmberObject.create(field);
		this.fields = [...this.fields];
	}

	@action
	onTextNumFieldUpdate(index, val) {
		set(this.fields[index], 'fieldVal', val);
		this.args.validateTextNumFieldOnUpdate && set(this.fields[index], 'isIncompleteField', false);
	}

	@action
		onFilterApply() {
			if(this.isValidFields()) {
				this.args.onFilterApply(this.fields);
			}
		}

	@action
	onReset() {
		this.fields = [{}];
	}

	@action
	clearFilterFields() {
		this.fields = [];
	}

	@action
	updateFilteredKeyChoices() {
		this.filteredKeyChoices = this.args.keyChoices;
	}
}
