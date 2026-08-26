import { inject as service } from '@ember/service';

import CatalogRequestItemsShowRoute from 'freshservice/routes/catalog/request-items/show';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPCatalogRequestItemsShowRoute extends CatalogRequestItemsShowRoute {
	@service flashMessages;
	@service intl;
	@service router;

	afterModel(model, transition) {
		super.afterModel(...arguments);
		// If applicableToWorkspaceIds is empty, deny access
		if (model.applicableToWorkspaceIds?.length === 0) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
			return;
		}
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('preview', null);
			controller.set('workspace_id', null);
			controller.set('selectedWorkspaceId', null);
		}
	}
}

