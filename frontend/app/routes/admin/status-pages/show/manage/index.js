import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class StatusPagesShowManage extends Route {
    @service flashMessages;

    beforeModel(transition) {
        transition.abort();
        this.transitionTo('admin.status-pages.show.manage.services');
    }
}
