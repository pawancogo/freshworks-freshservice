import Component from '@glimmer/component';
import { computed, defineProperty } from '@ember/object';
import { reads, not, and } from '@ember/object/computed';
import { inject as service } from '@ember/service';

export default class InlineEditor extends Component {
	@service intl;

	@not('isValid') notValid;
	@and('notValid', 'args.validateList') isError;
	
	get assetModel() {
		return this.args.assetModel;
	}
	get valuePath() {
		return this.args.valuePath;
	}
	constructor() {
		super(...arguments);

		let column = this.valuePath;
		let validationsAttrs = this.assetModel.get('validations.attrs');
		let hasValidationPath = validationsAttrs.get(`${column}`);
		let isValid = hasValidationPath ? reads(`assetModel.validations.attrs.${column}.isValid`) : computed(function () { return true; });

		defineProperty(this, 'errorMessage', computed(`assetModel.validations.attrs.${column}.isValid`, 'assetModel.customValidationAttrs.[]', function() {
			let column = this.valuePath;
			let validateColumn = this.assetModel.validations.attrs.get(`${column}`);
			let message = (validateColumn && validateColumn.messages) || null;

			let customValidation = this.assetModel.customValidationAttrs;

			if(customValidation && customValidation.includes(column)) {
				message = this.intl.t('fs.purchase_orders.details.ati_tab.form.existing_value_msg');
			}

			return message;
		}));

		defineProperty(this, 'isValid', isValid);
	}
}