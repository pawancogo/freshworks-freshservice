import Component from '@ember/component';
import { setProperties } from '@ember/object';

export default Component.extend({
	
	actions: {
		changeLocation: function(field, selected) {
			// Select a location value
			setProperties(field, {
				'value': selected,
				'selectedChoice': selected,
				'errors': ''
			})
		}
	}
});
