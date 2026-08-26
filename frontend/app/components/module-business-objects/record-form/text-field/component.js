import Component from '@ember/component';
import { set } from '@ember/object';

export default Component.extend({
	
	actions: {
		editInput: function(field) {
			set(field, 'errors', '');
		}
	}
});
