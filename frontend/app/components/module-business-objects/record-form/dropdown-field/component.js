import Component from '@ember/component';
import { setProperties } from '@ember/object';

export default Component.extend({
	
	actions: {
		changeValue: function(field, selected) {
			setProperties(field, {
				'value': (selected && selected.value),
				'selectedChoice': selected,
				'errors': ''
			})
		}
	}
});
