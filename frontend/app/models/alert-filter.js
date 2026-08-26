import { attr } from '@ember-data/model';

import ModuleViewModel from 'freshservice/models/module-view';

export default class AlertFilterModel extends ModuleViewModel {

	// Override the ModuleViewModel attr orderBy. Alerts required updated_at as default value.
	@attr('string', {
		defaultValue() {
			return 'updated_at';
		},
	})
	orderBy;

}

