import Component from '@ember/component';
import {
	set,
	get,
	setProperties
} from '@ember/object';
import {inject as service} from '@ember/service';

export default Component.extend({
	intl:service(),
  
	actions: {
		editInput: function(field) {
			let val = Number(field.value);
			set(this, 'saveDisabled', false);
			if((val <= Number.MAX_SAFE_INTEGER) && (val >=  Number.MIN_SAFE_INTEGER) && (Number.isInteger(val))) {
				setProperties(field, {
					'errors': '',
					'value': val
				})
			} else {
				set(field, 'errors', get(this, 'intl').t('fs.business_objects.errors.invalid_number'))
			}
		},
		handleEnter(field, event) {
			if (event.key === 'Enter') {
				this.send('editInput', field);
				this.submitRecord(event);
			}
		}
	}
});
