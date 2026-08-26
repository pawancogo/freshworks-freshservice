import Component from '@ember/component';
import { get } from '@ember/object';

export default Component.extend({
	classNames: 'ui-list',
	actions: {
		onPageChange(page) {
			if(get(this, 'onPageChange')) {
				get(this, 'onPageChange')(page);
			}
		}
	}
});
