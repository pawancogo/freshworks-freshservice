import { inject as service } from '@ember/service';
import BaseClientsRoute from './base';
import { MODULE_CONFIG } from 'freshservice/constants/clients/module-config';
export default class ClientsDetailsRoute extends BaseClientsRoute {
  @service store;
  @service flashMessages;
	@service router;

  queryParams = {
    current_tab: { refreshModel: false },
  };

  async model(params) {
    return this.store
      .findRecord('workspace', params.client_id, {reload: true})
      .catch(() => {
        this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
        this.router.transitionTo(
          MODULE_CONFIG.viewRoute,
          MODULE_CONFIG.defaultView
        );
      });
  }

  resetParamsAndData(controller) {
    // when exiting client details route resetting queryParams and clearing store for client related entities
    // to avoid stale data in the store
    controller.setProperties({
      current_tab: null,
      selected_item: null,
      per_page: null,
      page: null,
      order_by: null,
      order_type: null,
      state: null,
    });
    this.store.unloadAll('requester');
    this.store.unloadAll('location');
    this.store.unloadAll('department');
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      this.resetParamsAndData(controller);
    }
  }
}
