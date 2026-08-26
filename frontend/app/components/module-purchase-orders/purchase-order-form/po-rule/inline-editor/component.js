import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { computed, defineProperty, action } from '@ember/object';
import { reads, not, or } from '@ember/object/computed';
import { tracked } from '@glimmer/tracking';

export default class InlineEditor extends Component {
	@service intl
	
	@tracked type = 'number';

    @or('error', 'args.extra.isValid') isError;
	@not('isError') notExtra;

	get column() {
		return this.args.column;
	}
	get row() {
		return this.args.row;
	}

	@computed('column.valuePath')
	get placeholder(){
		if (this.column.valuePath === 'description'){
			return this.intl.t('fs.common.placeholders.description_small');
		}
		else {
			return '0'; // The cost values should have a placeholder of 0
		}
	}

	constructor() {
		super(...arguments);
		let column = this.column.valuePath;
		let validationsAttrs = this.row.get('validations.attrs');
		let hasValidationPath = validationsAttrs.get(`${column}`);
		let error = hasValidationPath ? reads(`args.row.validations.attrs.${column}.isValid`) : computed(function () { return true; });
		if (column === 'description' ) {
			this.type = 'text';
		}
		defineProperty(this, 'errorMessage', reads(`args.row.validations.attrs.${column}.messages`));
		defineProperty(this, 'error', error);
	}

	@action
	changeEditable() {
		let columnValuePath = this.column.valuePath;
		let currentRow = this.row.get('content');
		currentRow.set(columnValuePath, this.args.value);
	}

	@action
	changeCostField(value) {
		let columnValuePath = this.column.valuePath;
		let currentRow = this.row.get('content');
		currentRow[columnValuePath] = value;
	}

}