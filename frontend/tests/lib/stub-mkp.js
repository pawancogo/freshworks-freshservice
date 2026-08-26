/* eslint-disable ember/avoid-leaking-state-in-ember-objects */

import Service from '@ember/service';

import { getContext } from '@ember/test-helpers';

const stubMarketPlaceAdapter = () => {
	const { owner } = getContext();

	owner.unregister('service:marketplace-adapter');
	owner.register('service:marketplace-adapter', Service.extend({
		events: {},
		interfaceFormProperties: {
			ticket: {}
		},
		initializeMarketplaceManager() {},
		on(type, context, callback) {
			this.events[type] = callback.bind(context);
		},
		off(type) {
			this.events[type] = null;
		},
		publishEvent(type, options) {
			this.events[type] && this.events[type](options);
		}
	}));
};

export { stubMarketPlaceAdapter };
