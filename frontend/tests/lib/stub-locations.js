import Service from '@ember/service';

import { A } from '@ember/array';
import { getContext } from '@ember/test-helpers';
import LOCATIONS from 'freshservice/mirage/fixtures/locations';

const stubLocations = () => {
	const { owner } = getContext();

	owner.unregister('service:locations');
	owner.register("service:locations", Service.extend({
		get choices() {
			return A(LOCATIONS);
  },

  fetch() {
  	// fetch & return locations
  	return [];
  },

  get isFinished() {
  	return true;
  }
	}));
};

export { stubLocations };
