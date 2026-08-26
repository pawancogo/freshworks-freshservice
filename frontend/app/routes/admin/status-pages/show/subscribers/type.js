import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

import { createSelectAllRecord } from 'freshservice/utils/modules/status-page/common';
import {
	ALLOWED_SUBSCRIBER_TYPES,
	GROUP_TYPES,
} from 'freshservice/constants/admin/status-page/subscriber';

/**
 * Parent for typed subscriber forms (`/:type/new`, `/:type/:id/edit`).
 * Shared guards and store setup for both child routes.
 */
export default class StatusPagesShowSubscribersTypeRoute extends Route {
	@service store;
	@service router;
	@service currentAccount;

	_resolveType(transition) {
		return (
			this.paramsFor('admin.status-pages.show.subscribers.type').type ??
			transition?.to?.params?.type ??
			transition?.to?.parent?.params?.type
		);
	}

	beforeModel(transition) {
		const statusPageId = this.modelFor('admin.status-pages.show')?.id;
		const type = this._resolveType(transition);
		if (!this.currentAccount.hasTempFeature('itom_sp_asm') || !ALLOWED_SUBSCRIBER_TYPES.includes(type)) {
			this.router.transitionTo('admin.status-pages.show.subscribers', statusPageId);
			return;
		}

		createSelectAllRecord(this.store);
	}

	model(_params, transition) {
		const type = this._resolveType(transition);
		return {
			type,
			subscriberRecordModelName: GROUP_TYPES.includes(type) ? 'subscriber-group' : 'subscriber',
		};
	}
}
