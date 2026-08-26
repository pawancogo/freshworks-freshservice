
// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import {set} from '@ember/object';

export default Component.extend({
	tagName: '',
	showIframeLoader: true,
	actions: {
		closeProductUpdates() {
			set(this, 'iframeSource', null);
			set(this, 'showIframeLoader', true);
			document.querySelector(".--product-updates .modal__footer .btn").click();
		},

		loadedProductUpdates() {
			set(this, 'showIframeLoader', false);
		}
	}
});
