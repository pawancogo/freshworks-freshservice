import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

@classic
export default class ReceivedItemsCountValidator extends BaseValidator {
	@service intl;

	validate(value, options, model) {
		let isValid = true;
		let currentReceived = parseInt(model.get('currentReceived'));
		let errorMsg = null;
		// Validate only for Received items field

		let prevReceived = parseInt(model.get('received'));
		if(!isNaN(currentReceived)){
			errorMsg = currentReceived > 0 ? this.intl.t('fs.purchase_orders.errors.exceeded_error') : this.intl.t('fs.purchase_orders.errors.invalid_error');
			isValid = currentReceived >=0 && currentReceived +  prevReceived <= model.get('quantity');
		}

		return isValid || errorMsg;
	}
}
