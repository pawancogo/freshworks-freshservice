import Route from '@ember/routing/route';

export default class GchatSettingsRoute extends Route {
  /** Backend sends ?setup=true post install, we update the this.setup with the same */
  queryParams = { setup: { replace: true } };

  model() {
    /* eslint-disable ember/no-controller-access-in-routes */
    const parentController = this.controllerFor('admin.gchat');
    return parentController.model;
  }
}

