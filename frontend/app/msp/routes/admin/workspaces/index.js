import Route from '@ember/routing/route';

export default class WsIndexRoute extends Route {

    // This route is not applicable for MSP
    beforeModel(transition) {
        transition.abort();
        this.transitionTo('clients.index');
        return;
    }
}
