import Service from '@ember/service';

import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';

/* 
	A temporary service consumed by details page association components.
	When we perform a search operation, the search API returns data which are already associated.
	Ideally, this should be prevented from the API level itself. This service is created to tackle that issue at the UI level.
	This service is updated with data that are consumed by association components from multiple places.
*/

export default class EntityAssociationsService extends Service {
	// TODO: Will be removed in the future, once the API search does not return already associated entities
	// Kindly do not add any new tracked properties here
	
	@tracked ticketAssociatedList = {};
	@tracked problemAssociatedList = {};
	@tracked changeAssociatedList = {};
	@tracked releaseAssociatedList = {};

	reset(moduleName) {
		let list = this[`${moduleName}AssociatedList`];
		let keys = Object.keys(list);
		keys.forEach(key => {
			list[key] = A([]);
		});
	}
}
