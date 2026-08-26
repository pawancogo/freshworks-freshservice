import Component from '@ember/component';
import { get } from '@ember/object';

export default Component.extend({
	tagName: '',
	actions: {
		closeModel() {
			get(this, 'closeModel')();
		}
	}
});
