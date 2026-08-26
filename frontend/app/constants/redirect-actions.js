import { run } from '@ember/runloop';
import { pluralize } from 'ember-inflector';

import { openUrl, MODULE_URLS, EMBER_MODULE_URLS, getTPCRFeatureNameBasedOnModule } from 'freshservice/utils/common';

export default {
	unwatch: async ({ data, intl, fetch, currentUser, flashMessages, currentAccount }) => {
		function redirect({ data, currentAccount }) {
			if(currentAccount.hasTempFeature(getTPCRFeatureNameBasedOnModule(data.module))) {
				return openUrl(`${EMBER_MODULE_URLS[pluralize(data.module)]}/${data.id}`);
			} else {
				return openUrl(`${MODULE_URLS[pluralize(data.module)]}/${data.id}`);
			}
		}

		// user has no view access for the module
		if (!currentUser.hasAbility(`view_${pluralize(data.module)}`)) {
			flashMessages.danger(intl.t('fs.errors.generic_error'));
			run.later(() => openUrl(`${EMBER_MODULE_URLS['dashboard']}`), 500);
		} else {
			const url = `${pluralize(data.module)}/${data.id}/unwatch?user_id=${currentUser.userId}`;
			await fetch.request(url, { method: 'DELETE' }).then(() => {
				flashMessages.success(intl.t(`fs.common.modules.quick_actions.watchers.${data.module}_remove_entity`, {
					entity: intl.moduleName(data.module).toLowerCase()
				}));
				run.later(() => redirect({ data, currentAccount }), 500);
			}).catch(() => {
				return redirect({ data, currentAccount });
			});
		}
	}
}